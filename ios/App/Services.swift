import CoreLocation
import Foundation
import UserNotifications

/// Position : en continu pendant le guidage, même écran verrouillé. Rien ne quitte le téléphone.
@MainActor final class LocationService: NSObject, CLLocationManagerDelegate {
    private let m = CLLocationManager()
    var fix: CLLocation?
    var onFix: ((CLLocation) -> Void)?
    private(set) var running = false
    override init() { super.init(); m.delegate = self; m.activityType = .otherNavigation; m.desiredAccuracy = kCLLocationAccuracyBest; m.distanceFilter = 5; m.pausesLocationUpdatesAutomatically = false }
    var status: CLAuthorizationStatus { m.authorizationStatus }
    var allowed: Bool { status == .authorizedWhenInUse || status == .authorizedAlways }
    var background = false { didSet { guard background != oldValue else { return }; configure() } }
    var precise = true { didSet { guard precise != oldValue else { return }; m.desiredAccuracy = precise ? kCLLocationAccuracyBest : kCLLocationAccuracyHundredMeters; m.distanceFilter = precise ? 5 : kCLDistanceFilterNone } }
    private func configure() { m.allowsBackgroundLocationUpdates = background && allowed; m.showsBackgroundLocationIndicator = false }
    func start() { if status == .notDetermined { m.requestWhenInUseAuthorization(); return }; guard allowed else { return }; configure(); m.startUpdatingLocation(); running = true }
    func stop() { m.stopUpdatingLocation(); running = false }
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { MainActor.assumeIsolated { if allowed { start() } } }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        guard let x = l.last, x.horizontalAccuracy >= 0, x.horizontalAccuracy < 200, abs(x.timestamp.timeIntervalSinceNow) < 60 else { return }
        MainActor.assumeIsolated { fix = x; onFix?(x) }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { /* métro, tunnel : on garde le dernier point */ }
}

/// Notifications locales, programmées à l'avance : elles partent même si l'app est fermée.
@MainActor final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()
    private let c = UNUserNotificationCenter.current()
    private var planned: [String: Int] = [:]
    func prepare() { c.delegate = self }
    func ask() { c.requestAuthorization(options: [.alert, .sound]) { _, _ in } }
    func now(_ id: String, _ title: String, _ body: String, urgent: Bool = false) { post("now." + id, title, body, nil, urgent) }
    private func post(_ id: String, _ title: String, _ body: String, _ at: Date?, _ urgent: Bool = false) {
        let n = UNMutableNotificationContent(); n.title = title; n.body = body; n.sound = .default; n.threadIdentifier = "soiree"; n.relevanceScore = urgent ? 1 : 0.6
        let t = at.map { UNTimeIntervalNotificationTrigger(timeInterval: max(1, $0.timeIntervalSinceNow), repeats: false) }
        c.add(UNNotificationRequest(identifier: id, content: n, trigger: t))
    }
    func plan(_ v: NightView, _ night: Night) {
        var want: [(String, Double, String, String)] = []
        if v.index <= 4, let l = v.dinner?.leave, let last = v.dinner?.latest {
            want.append(("bill", l - 10, "Demandez l'addition", "Départ conseillé dans 10 min, pour une place face à l'Arc."))
            want.append(("leave", l, "C'est l'heure d'y aller", "25 min à pied jusqu'au contrôle, rue Pierre-Charron. L'app vous guide."))
            if last > l + 8 { want.append(("latest", last - 5, "Dernier moment pour partir", "Après \(v.latest), vous risquez de manquer le mapping.")) }
        }
        if v.index <= 8 { want.append(("map", -15, "Le mapping commence dans 5 min", "Regardez l'Arc. Votre sortie sera avenue George-V.")); want.append(("out", 11, "Bonne année ! On rentre ?", "Sortez par l'avenue George-V. L'app a choisi la station la plus calme.")) }
        if v.index <= 9 { want.append(("last", 107, "Derniers métros à Victor Hugo", "La station ferme à 02:12. Ensuite, Porte Dauphine reste ouverte toute la nuit.")) }
        let keep = Set(want.map(\.0)); let drop = planned.keys.filter { !keep.contains($0) }
        if !drop.isEmpty { c.removePendingNotificationRequests(withIdentifiers: drop.map { "plan." + $0 }); drop.forEach { planned[$0] = nil } }
        for (id, m, t, b) in want where m > night.minute + 0.3 { let k = Int(m.rounded()); if let o = planned[id], abs(o - k) < 2 { continue }; planned[id] = k; post("plan." + id, t, b, night.date(m)) }
    }
    func clear() { c.removeAllPendingNotificationRequests(); planned = [:] }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { n.request.identifier.hasPrefix("plan.") ? [.banner, .sound] : [] }
}

/// Métros en direct : le site d'abord, sinon Transitous directement.
@MainActor final class FeedService {
    weak var night: Night?
    private var busy = false, next = Date.distantPast
    static let site = "https://31decembre.fixit-service.fr/api.php"
    private let s: URLSession = { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 12; c.waitsForConnectivity = false; c.httpAdditionalHeaders = ["User-Agent": "Notre31/1.0 (+https://fixit-service.fr)"]; return URLSession(configuration: c) }()

    func refresh(force: Bool = false) async {
        guard let night, let e = night.engine, night.preview == nil, night.isNight, !busy, force || Date.now >= next else { return }
        busy = true; defer { busy = false }
        let ph: String = e.call("phase") ?? "retour"
        if let j = await get("\(Self.site)?a=live&p=\(ph)") as? [String: Any] {
            if let r = j["reports"], let t = json(r) { _ = e.rawJSON("reports", t) }
            if j["ok"] as? Bool == true, let st = j["stations"], let at = j["at"], let t = json(["phase": ph, "at": at, "stations": st]) { _ = e.rawJSON("feed", t); next = .now.addingTimeInterval(45); night.tick(); return }
        }
        guard let src: [Source] = e.call("sources", ph) else { return }
        var out: [String: Any] = [:]; let t = Date.now.timeIntervalSince1970
        for x in src {
            let id = "fr-reseau-urbain-et-interurbain-dile-de-france-mobilites_IDFM%3A\(x.id)"
            if let raw = await get("https://api.transitous.org/api/v5/stoptimes?stopId=\(id)&n=50&mode=SUBWAY"), let a = json(["raw": raw, "phase": ph, "key": x.key, "t": t]), let d = e.rawJSON("digest", a), let o = try? JSONSerialization.jsonObject(with: Data(d.utf8)) as? [String: Any], let v = o["v"] { out[x.key] = v }
        }
        if !out.isEmpty, let j = json(["phase": ph, "at": t, "stations": out]) { _ = e.rawJSON("feed", j); next = .now.addingTimeInterval(60) } else { next = .now.addingTimeInterval(25) }
        night.tick()
    }
    func send(_ id: String, _ level: Int) async {
        guard let u = URL(string: Self.site + "?a=report") else { return }
        var r = URLRequest(url: u); r.httpMethod = "POST"; r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type"); r.httpBody = Data("id=\(id)&level=\(level)".utf8); _ = try? await s.data(for: r)
    }
    private func get(_ u: String) async -> Any? {
        guard let url = URL(string: u), let (d, r) = try? await s.data(from: url), (r as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONSerialization.jsonObject(with: d)
    }
    private func json(_ o: Any) -> String? { guard JSONSerialization.isValidJSONObject(o), let d = try? JSONSerialization.data(withJSONObject: o) else { return nil }; return String(decoding: d, as: UTF8.self) }
}
