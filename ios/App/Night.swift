import CoreLocation
import Observation
import SwiftUI
import UIKit

let midnight: TimeInterval = 1_798_758_000          // 1er janvier 2027, 0 h, heure de Paris

enum Tab: String, CaseIterable, Identifiable {
    case now, spot, home, info
    var id: String { rawValue }
    var title: String { ["now": "Maintenant", "spot": "Se placer", "home": "Rentrer", "info": "Infos"][rawValue]! }
    var icon: String { ["now": "sparkles", "spot": "mappin.and.ellipse", "home": "tram.fill", "info": "info.circle"][rawValue]! }
}

/// État de la soirée. Tout le calcul est dans le moteur ; ici, l'horloge, la position et les effets.
@MainActor @Observable final class Night {
    static let shared = Night()

    let engine: Engine?
    let geo: Geometry?
    let location = LocationService()
    let feed = FeedService()

    private(set) var view: NightView?
    private(set) var homes: Homes?
    private(set) var spots: Spots?
    var tab: Tab = .now { didSet { sheet = nil; tick() } }
    var preview: Double? { didSet { if preview != nil { sheet = nil } } }
    var playing = false
    var sheet: Sheet?
    var mode = UserDefaults.standard.string(forKey: "mode") ?? "calme" { didSet { UserDefaults.standard.set(mode, forKey: "mode"); tick() } }
    var home: [Double]? = UserDefaults.standard.array(forKey: "home") as? [Double] { didSet { UserDefaults.standard.set(home, forKey: "home"); tick() } }
    var effects = UserDefaults.standard.object(forKey: "fx") as? Bool ?? true { didSet { UserDefaults.standard.set(effects, forKey: "fx") } }
    var welcomed = UserDefaults.standard.bool(forKey: "seen") { didSet { UserDefaults.standard.set(welcomed, forKey: "seen") } }
    var toast: String?
    private(set) var reports: [String: Int] = [:]
    private(set) var speed: Double?
    private(set) var minute: Double = 0
    private(set) var liveOn = false
    var testing = false                     // essai de la Dynamic Island

    enum Sheet: Equatable { case list([Trouble]); case solution(Solution) }

    private var clockShift: TimeInterval = 0
    private var fixedPos: [Double]?
    private var timer: Timer?
    private var lastMsg: String?, yum = false, lastTitle = ""
    private var walkFrom: (t: Date, p: CLLocationCoordinate2D)?
    private var playTask: Task<Void, Never>?, toastTask: Task<Void, Never>?, testTask: Task<Void, Never>?
    private var bg: UIBackgroundTaskIdentifier = .invalid
    private var foreground = true

    // MARK: horloge
    var now: Date { Date.now.addingTimeInterval(clockShift) }
    var realMinute: Double { (now.timeIntervalSince1970 - midnight) / 60 }
    var isNight: Bool { realMinute >= -420 && realMinute <= 360 }
    var guiding: Bool { view?.guide == true && preview == nil }
    /// Date système qui correspond à une minute du moteur.
    func date(_ m: Double) -> Date { Date.now.addingTimeInterval((m - minute) * 60) }

    init() {
        engine = Engine()
        geo = engine?.call("geometry")
        let a = ProcessInfo.processInfo.arguments
        func arg(_ k: String) -> String? { a.firstIndex(of: k).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
        if let m = arg("-n31now").flatMap(Double.init) { clockShift = midnight + m * 60 - Date.now.timeIntervalSince1970; welcomed = true }
        if let p = arg("-n31pos") { let v = p.split(separator: ",").compactMap { Double($0) }; if v.count == 2 { fixedPos = v } }
        if a.contains("-n31reset") { for k in ["guide", "home", "seen", "mode", "fx"] { UserDefaults.standard.removeObject(forKey: k) }; home = nil; mode = "calme"; effects = true; welcomed = arg("-n31now") != nil || arg("-n31preview") != nil }
        if let m = arg("-n31preview").flatMap(Double.init) { preview = m; welcomed = true } else if !isNight { preview = -130 }
        if preview == nil { restore() }
        location.onFix = { [weak self] l in self?.moved(l) }
        feed.night = self
        tick()
        if a.contains("-n31start") { start() }
        if let t = arg("-n31tab").flatMap(Tab.init) { tab = t }
    }

    func begin() {
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.second() } }
        t.tolerance = 0.2; RunLoop.main.add(t, forMode: .common); timer = t
        if welcomed, location.allowed { location.start() }
        Notifier.shared.prepare()
        IntentBridge.next = { [weak self] in self?.main() }
        LiveCenter.shared.adopt(guiding: guiding)
        tick(); Task { await feed.refresh(force: true) }
    }

    private var beat = 0
    private func second() {
        beat += 1
        if preview != nil, isNight == false { if beat % 5 == 0 { tick() }; return }
        if preview != nil, !manualPreview, isNight { preview = nil; restore(); tick() }      // 17 h : passage en direct
        if beat % (foreground ? 2 : 5) == 0 { tick() }
        if beat % 5 == 0 { Task { await feed.refresh() } }
    }
    private(set) var manualPreview = false

    // MARK: moteur
    private var input: Input {
        minute = preview ?? min(360, max(-420, realMinute))
        let p = fixedPos ?? location.fix.map { [$0.coordinate.latitude, $0.coordinate.longitude] }
        return Input(now: minute, wall: now.timeIntervalSince1970, preview: preview != nil, pos: p, acc: fixedPos != nil ? 12 : location.fix?.horizontalAccuracy ?? 0, speed: speed, mode: mode, home: home)
    }
    var position: [Double]? { fixedPos ?? location.fix.map { [$0.coordinate.latitude, $0.coordinate.longitude] } }

    func tick() {
        guard let engine, let v: NightView = engine.call("tick", input) else { return }
        apply(v)
    }
    private func apply(_ v: NightView) {
        if v != view { view = v }
        if tab == .home || v.id == "back" { let h: Homes? = engine?.call("homes"); if h != homes { homes = h } }
        if tab == .spot || v.id == "place" { let s: Spots? = engine?.call("spots"); if s != spots { spots = s } }
        if preview == nil { effectsOf(v) }
        liveOn = LiveCenter.shared.running
        location.precise = v.id != "resto"
    }
    private func effectsOf(_ v: NightView) {
        if let m = v.moved { changed(m, v) }
        if v.guide, v.id == "resto", !yum, v.title == "Bon appétit" { yum = true; save(); say("Bon appétit à vous deux !"); Notifier.shared.now("yum", "Bon appétit à vous deux !", "L'app surveille la foule et les métros. Elle vous prévient quand il faut partir."); buzz(.success) }
        if v.guide, let m = v.msg, m != lastMsg { lastMsg = m; save(); buzz(.warning); Notifier.shared.now("msg", "Changement de station", m, urgent: true) }
        if v.guide { Notifier.shared.plan(v, self); LiveCenter.shared.update(state(v), alert: v.moved != nil && v.moved != "fin") }
    }
    private func changed(_ m: String, _ v: NightView) {
        if m == "fin" { finish(); return }
        save(); sheet = nil; buzz(.success); walkFrom = nil
        if m == "resto" { yum = false; say("Bien arrivés chez Mr Zhang") }
        if !foreground, m != "resto" { Notifier.shared.now("step", v.title, v.body.isEmpty ? v.then : v.body) }
    }
    private func finish() {
        say("Bien rentrés. Bonne année !"); lastMsg = nil; yum = false; save(); buzz(.success)
        Notifier.shared.clear(); LiveCenter.shared.end(); location.background = false; tick()
    }

    // MARK: actions
    func start() {
        preview = nil; playing = false; manualPreview = false
        guard isNight, let v: NightView = engine.flatMap({ e in _ = e.raw("state", input); return e.call("start") }) else { return }
        location.start(); location.background = true; Notifier.shared.ask(); save(); view = v
        LiveCenter.shared.start(state(v)); Notifier.shared.plan(v, self); liveOn = LiveCenter.shared.running; buzz(.success); tick()
    }
    func stop() { guard let v: NightView = engine?.call("stop") else { return }; save(); apply(v); LiveCenter.shared.end(); Notifier.shared.clear(); location.background = false; liveOn = false }
    /// Bouton principal, dans l'app ou depuis la Live Activity.
    func main() {
        if let p = preview, !testing { _ = p; let m: Double = engine?.call("legStart", 1) ?? -300; playing = false; preview = m; tick(); return }
        guard let engine else { return }
        _ = engine.raw("state", input); if let v: NightView = engine.call("next") { apply(v); buzz(.light) }
    }
    func back() {
        if preview != nil { let m: Double = engine?.call("legStart", -1) ?? -300; playing = false; preview = m; tick(); return }
        if let v: NightView = engine?.call("prev") { apply(v) }
    }
    func openTroubles() { let l: [Trouble]? = engine?.call("troubles"); if let l { sheet = .list(l) } }
    func solve(_ k: String) { let s: Solution? = engine?.call("trouble", k); if let s { sheet = .solution(s); save(); tick(); buzz(.light) } }
    func report(_ id: String, _ level: Int) {
        guard preview == nil else { say("Les signalements s'ouvrent le soir du 31."); return }
        struct R: Encodable { let id: String; let level: Int }
        reports[id] = level; if let v: NightView = engine?.call("report", R(id: id, level: level)) { save(); apply(v) }
        say(level == 4 && (homes?.list.contains { $0.id == id } == true || homes?.shut.contains { $0.id == id } == true) ? "Station écartée, trajet refait" : "Merci, conseil mis à jour"); buzz(.light)
        Task { await feed.send(id, level) }
    }
    func setPreview(_ m: Double) { playing = false; manualPreview = isNight; preview = m; tick() }
    func leavePreview() { if isNight { manualPreview = false; preview = nil; restore(); tick() } else { say("L'app passera en direct le 31 à 17 h.") } }
    func enterPreview() { save(); manualPreview = true; preview = -130; tick() }
    func play() {
        playing.toggle(); playTask?.cancel(); guard playing else { return }
        manualPreview = isNight; tab = .now; if preview == nil || preview! >= 108 { preview = -270 }
        playTask = Task { [weak self] in
            var last = Date.now
            while !Task.isCancelled, let self, self.playing, let p = self.preview {
                let d = min(0.2, Date.now.timeIntervalSince(last)); last = .now
                let k = ["resto": 9.0, "rdv": 4, "show": 2.2, "place": 7][self.view?.id ?? ""] ?? 2.6
                self.preview = min(108, p + d * k); self.tick(); if self.preview! >= 108 { self.playing = false }
                try? await Task.sleep(for: .milliseconds(90))
            }
        }
    }
    /// Fait défiler les grands moments dans la Dynamic Island, pour vérifier avant le 31.
    func testIsland() {
        guard !testing, !guiding, let engine else { return }
        guard LiveCenter.shared.available else { say("Activez les activités en direct : Réglages, Notre 31."); return }
        testing = true; say("Revenez à l'écran d'accueil et regardez en haut")
        bg = UIApplication.shared.beginBackgroundTask { [weak self] in MainActor.assumeIsolated { self?.endTest() } }
        testTask = Task { [weak self] in
            for (i, m) in [-264.0, -248, -170, -92, -82, -30, 0.5, 26, 62, 92].enumerated() {
                guard !Task.isCancelled, let self else { return }
                var x = self.input; x.now = m; x.preview = true; x.pos = nil
                if let v: NightView = engine.call("state", x) { let s = self.state(v, frozen: true); if i == 0 { LiveCenter.shared.start(s) } else { LiveCenter.shared.update(s, alert: false) } }
                self.liveOn = true; self.tick(); try? await Task.sleep(for: .seconds(i == 0 ? 4 : 2.6))
            }
            self?.endTest()
        }
    }
    func endTest() { guard testing else { return }; testing = false; testTask?.cancel(); LiveCenter.shared.end(); liveOn = false; if bg != .invalid { UIApplication.shared.endBackgroundTask(bg); bg = .invalid }; tick() }

    func say(_ t: String) { toast = t; toastTask?.cancel(); toastTask = Task { try? await Task.sleep(for: .seconds(2.8)); if !Task.isCancelled { toast = nil } } }
    enum Buzz { case light, success, warning }
    func buzz(_ b: Buzz) {
        guard foreground else { return }
        switch b { case .light: UIImpactFeedbackGenerator(style: .soft).impactOccurred(); case .success: UINotificationFeedbackGenerator().notificationOccurred(.success); case .warning: UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    }

    // MARK: sauvegarde
    private func save() { guard preview == nil, let s = engine?.raw("save") else { return }; UserDefaults.standard.set(["json": s, "at": Date.now.timeIntervalSince1970, "yum": yum] as [String: Any], forKey: "guide") }
    private func restore() {
        guard let d = UserDefaults.standard.dictionary(forKey: "guide"), let s = d["json"] as? String, let at = d["at"] as? Double, Date.now.timeIntervalSince1970 - at < 36000 else { return }
        yum = d["yum"] as? Bool ?? false
        if s.hasPrefix("{\"v\":"), let ok: Bool = engine?.callJSON("restore", String(s.dropFirst(5).dropLast())), ok { location.background = true }
    }
    func phase(_ p: ScenePhase) {
        foreground = p == .active
        if p == .active { if welcomed, location.allowed { location.start() }; tick(); Task { await feed.refresh(force: true) } }
        else if p == .background { save(); playing = false; if !guiding && !testing { location.stop() } }
    }
    private func moved(_ l: CLLocation) {
        let id = view?.id ?? ""
        if ["go", "back", "home"].contains(id), l.horizontalAccuracy < 35 {
            if let f = walkFrom { let dt = l.timestamp.timeIntervalSince(f.t); if dt > 25 { let v = f.p.distance(l.coordinate) * 1.08 / (dt / 60); if v > 28, v < 125 { speed = speed.map { $0 * 0.7 + v * 0.3 } ?? 37 + v * 0.5 }; walkFrom = (l.timestamp, l.coordinate) } }
            else { walkFrom = (l.timestamp, l.coordinate) }
        } else { walkFrom = nil }
        if !foreground || beat % 2 == 1 { tick() }
    }

    // MARK: Live Activity
    func state(_ v: NightView, frozen: Bool = false) -> NightAttributes.ContentState {
        let icons = ["rdv": "person.2.fill", "corr": "arrow.triangle.swap", "resto": "fork.knife", "go": "arrow.up", "gate": "shield.lefthalf.filled", "place": "mappin.and.ellipse", "show": "sparkles", "back": "arrow.up", "home": "house.fill"]
        let line = ["m11": "11", "m2": "2", "metro": v.line ?? "2", "change": "1"][v.id]
        var short = v.now, label = "", end: Date?, clock: String?
        if let t = v.turn { short = t.over.replacingOccurrences(of: "Dans ", with: ""); if short == "Maintenant" { short = "Ici" } }
        if let c = v.count { end = date(c.to); label = c.label; let left = c.to - (frozen ? -1e9 : minute); short = c.at; if frozen { let n = max(0, Int((c.to - frozenMinute(v)).rounded())); clock = n >= 60 ? "\(n / 60) h \(String(format: "%02d", n % 60))" : "\(n) min"; end = nil }; _ = left }
        else if v.id == "go", v.kpi.count > 1 { label = "au contrôle"; if v.kpi[1].first?.isEmpty == false { clock = nil } }
        else if v.id == "back" { label = "à la station" }
        var facts = v.kpi.prefix(3).map { NightAttributes.Fact(v: $0.first ?? "", l: $0.count > 1 ? $0[1] : "") }
        if let d = v.dinner { facts = [.init(v: v.leaveAt ?? "", l: "départ conseillé"), .init(v: d.crowd, l: "sur les Champs")] }
        if let s = v.station, v.id == "back" { facts = [.init(v: v.kpi.first?.first ?? "", l: "à pied"), .init(v: s.n, l: "ligne \(s.line)"), .init(v: v.homeAt, l: "maison")] }
        if ["m11", "m2", "metro", "change"].contains(v.id) || facts.isEmpty { facts = v.index < 5 ? [.init(v: v.chain.first { $0.id == "resto" }?.at ?? "", l: "au restaurant")] : [.init(v: v.homeAt, l: "maison")] }
        if v.id == "show" { facts = [.init(v: "George-V", l: "sortie"), .init(v: v.homeAt, l: "maison")] }
        let started = v.count == nil ? nil : Date.now
        return .init(step: v.id, index: v.index, total: v.total, over: v.turn?.over ?? (v.dinner != nil && v.title == "Bon appétit" ? "Chez Mr Zhang" : ""), title: v.turn?.text ?? v.title.replacingOccurrences(of: "Allez vers : ", with: ""), short: short, symbol: v.turn?.icon == "join" ? "mappin" : icons[v.id] ?? "sparkles", angle: v.turn?.icon == "join" ? nil : v.turn?.deg, line: line, start: started, end: end, endLabel: label, clock: clock, facts: Array(facts), action: frozen ? "" : v.main, warn: v.warn.first, mood: v.mood, progress: v.progress ?? 0.5)
    }
    private func frozenMinute(_ v: NightView) -> Double { let p = v.now.split(separator: ":").compactMap { Double($0) }; guard p.count == 2 else { return 0 }; let m = p[0] * 60 + p[1]; return m > 720 ? m - 1440 : m }
}
