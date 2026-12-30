import CoreLocation
import Network
import Observation
import SwiftUI
import UIKit

let midnight: TimeInterval = 1_798_758_000          // 1er janvier 2027, 0 h, heure de Paris

enum Tab: String, CaseIterable, Identifiable {
    case now, spot, home, info
    var id: String { rawValue }
    var title: String { ["now": "Maintenant", "spot": "Se placer", "home": "Rentrer", "info": "Infos"][rawValue]! }
    var icon: String { ["now": "arrow.up", "spot": "flag.fill", "home": "tram.fill", "info": "info"][rawValue]! }
}

/// État de la soirée. Tout le calcul est dans le moteur ; ici, l'horloge, la position et les effets.
@MainActor @Observable final class Night {
    static let shared = Night()

    let engine: Engine?
    let geo: Geometry?
    let location = LocationService()
    let feed = FeedService()
    @ObservationIgnored let motion = MotionService()
    @ObservationIgnored let speaker = Speaker()

    private(set) var view: NightView?
    private(set) var homes: Homes?
    private(set) var spots: Spots?
    private(set) var rows: [Row] = []           // la grille de l'écran affiché
    var bigMap = false                          // carte en grand, par-dessus la grille
    var focus: [Double]?                        // endroit à montrer sur la carte
    private(set) var online = true
    @ObservationIgnored private let net = NWPathMonitor()
    var tab: Tab = .now { didSet { sheet = nil; bigMap = false; focus = nil; tick() } }
    var preview: Double? { didSet { if preview != nil { sheet = nil } } }
    var playing = false
    var sheet: Sheet? { didSet { if sheet != oldValue { refreshRows() } } }
    var sheetKey: String { switch sheet { case nil: ""; case .list: "liste"; case .solution(let s): s.title } }
    var mode = UserDefaults.standard.string(forKey: "mode") ?? "calme" { didSet { UserDefaults.standard.set(mode, forKey: "mode"); tick() } }
    var home: [Double]? = UserDefaults.standard.array(forKey: "home") as? [Double] { didSet { UserDefaults.standard.set(home, forKey: "home"); tick() } }
    var effects = UserDefaults.standard.object(forKey: "fx") as? Bool ?? true { didSet { UserDefaults.standard.set(effects, forKey: "fx") } }
    var welcomed = UserDefaults.standard.bool(forKey: "seen") { didSet { UserDefaults.standard.set(welcomed, forKey: "seen") } }
    var toast: String?
    private(set) var reports: [String: Int] = [:]
    private(set) var me: Fixed?                 // position filtrée, calée sur la rue
    private(set) var heading: Double?           // boussole
    var voice = UserDefaults.standard.bool(forKey: "voice") { didSet { UserDefaults.standard.set(voice, forKey: "voice"); if voice { speaker.say("Consignes à voix haute activées.") } else { speaker.stop() }; refreshRows() } }
    var duoOpen = false { didSet { if !duoOpen { refreshRows() } } }
    var follow: MapFollow = .trip             // ce que suit la carte
    private(set) var recenterAsk = 0          // un appui sur le bouton recentrer
    func recenter() { recenterAsk += 1 }
    var speed: Double? { me?.v }
    private(set) var minute: Double = 0
    private(set) var liveOn = false
    var testing = false                     // essai de la Dynamic Island

    enum Sheet: Equatable { case list([Trouble]); case solution(Solution) }

    @ObservationIgnored private var clockShift: TimeInterval = 0
    @ObservationIgnored private var fixedPos: [Double]?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastMsg: String?
    @ObservationIgnored private var yum = false
    @ObservationIgnored private var lastFixTick = 0.0
    @ObservationIgnored private var spoken = ""
    @ObservationIgnored private var stopWarned = false
    /// Guidage quitté à la main ou soirée finie : on ne relance pas tout seul cette nuit.
    private var declined: Bool { get { Date.now.timeIntervalSince1970 - UserDefaults.standard.double(forKey: "declined") < 36000 } set { UserDefaults.standard.set(newValue ? Date.now.timeIntervalSince1970 : 0, forKey: "declined") } }
    @ObservationIgnored private var playTask: Task<Void, Never>?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored private var testTask: Task<Void, Never>?
    @ObservationIgnored private var bg: UIBackgroundTaskIdentifier = .invalid
    @ObservationIgnored private var foreground = true

    // MARK: horloge
    var now: Date { Date.now.addingTimeInterval(clockShift) }
    var realMinute: Double { (now.timeIntervalSince1970 - midnight) / 60 }
    var isNight: Bool { realMinute >= -420 && realMinute <= 360 }
    var guiding: Bool { view?.guide == true && preview == nil }
    /// Date système qui correspond à une minute du moteur.
    func date(_ m: Double) -> Date { Date.now.addingTimeInterval((m - minute) * 60) }

    @ObservationIgnored private var testing31 = false
    init() {
        engine = Engine()
        geo = engine?.call("geometry")
        let a = ProcessInfo.processInfo.arguments
        func arg(_ k: String) -> String? { a.firstIndex(of: k).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
        if let m = arg("-n31now").flatMap(Double.init) { clockShift = midnight + m * 60 - Date.now.timeIntervalSince1970; welcomed = true }
        if let p = arg("-n31pos") { let v = p.split(separator: ",").compactMap { Double($0) }; if v.count == 2 { fixedPos = v } }
        if a.contains("-n31reset") { for k in ["guide", "home", "seen", "mode", "fx", "voice", "declined", "duo", "duoSpot"] { UserDefaults.standard.removeObject(forKey: k) }; home = nil; mode = "calme"; effects = true; welcomed = arg("-n31now") != nil || arg("-n31preview") != nil }
        if let m = arg("-n31preview").flatMap(Double.init) { preview = m; welcomed = true } else if !isNight { preview = -130 }
        if preview == nil { restore() }
        location.onFix = { [weak self] l in self?.moved(l) }
        location.onHeading = { [weak self] h in guard let self, abs(((h - (self.heading ?? 999)).truncatingRemainder(dividingBy: 360) + 540).truncatingRemainder(dividingBy: 360) - 180) > 3 else { return }; self.heading = h }
        motion.onSteps = { [weak self] d in self?.stepped(d) }
        Duo.shared.position = { [weak self] in guard let self, let p = self.shown else { return nil }; return (p, self.me?.acc ?? 30) }
        testing31 = a.contains { $0.hasPrefix("-n31") }
        feed.night = self
        tick()
        if a.contains("-n31start") { start() }
        if a.contains("-n31duo") { Task { try? await Task.sleep(for: .seconds(2)); duoOpen = true; Duo.shared.start(pairing: true) } }
        if let t = arg("-n31tab").flatMap(Tab.init) { tab = t }
    }

    func begin() {
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.second() } }
        t.tolerance = 0.2; RunLoop.main.add(t, forMode: .common); timer = t
        if welcomed, location.allowed { location.start() }
        Notifier.shared.prepare(); if welcomed, !testing31 { Notifier.shared.ask() }
        IntentBridge.next = { [weak self] in self?.main() }
        LiveCenter.shared.adopt(guiding: guiding); if guiding { motion.start() }
        net.pathUpdateHandler = { [weak self] p in let ok = p.status == .satisfied; Task { @MainActor in guard let self, self.online != ok else { return }; self.online = ok; if ok { await self.feed.refresh(force: true) } } }
        net.start(queue: .main)
        tick(); autoStart(); Task { await feed.refresh(force: true) }
    }

    @ObservationIgnored private var beat = 0
    private func second() {
        beat += 1
        if preview != nil, isNight == false { if beat % 5 == 0 { tick() }; return }
        if preview != nil, !manualPreview, isNight { preview = nil; restore(); tick() }      // 17 h : passage en direct
        if beat % 5 == 0 { autoStart() }
        if beat % (foreground ? 2 : 5) == 0 { tick() }
        if beat % 5 == 0 { Task { await feed.refresh() } }
    }
    @ObservationIgnored private(set) var manualPreview = false

    // MARK: moteur
    private var input: Input {
        minute = preview ?? min(360, max(-420, realMinute))
        let p = position
        return Input(now: minute, wall: now.timeIntervalSince1970, preview: preview != nil, pos: p, acc: fixedPos != nil ? 12 : me?.acc ?? 0, speed: speed, mode: mode, home: home, still: motion.still, vehicle: motion.vehicle, wrong: me?.wrong ?? false)
    }
    var position: [Double]? { fixedPos ?? me?.p }
    /// Point affiché : la rame quand vous êtes sous terre, sinon la position filtrée.
    var shown: [Double]? { if guiding, let v = view, v.aboard { return v.here }; return position }

    func tick() {
        guard let engine, let v: NightView = engine.call("tick", input) else { return }
        apply(v)
    }
    private func apply(_ v: NightView) {
        if v != view { view = v }
        if tab == .home || v.id == "back" { let h: Homes? = engine?.call("homes"); if h != homes { homes = h } }
        if tab == .spot || v.id == "place" { let s: Spots? = engine?.call("spots"); if s != spots { spots = s } }
        refreshRows()
        if preview == nil { effectsOf(v) }
        liveOn = LiveCenter.shared.running
        location.need = v.id == "resto" && v.guide ? .table : ["m11", "m2", "metro", "change"].contains(v.id) && v.guide ? .ride : .walk
    }
    private struct RowsIn: Encodable { let tab: String, pop: String?, home: Bool, duo: Bool, testing: Bool, status: [[String]], buttons: [[String]] }
    /// La grille est décrite par bento.js : mêmes tuiles, mêmes textes que le site.
    private func refreshRows() {
        var pop: String?
        if tab == .now, let s = sheet { if case .solution = s { pop = "solution" } else { pop = "list" } }
        let i = RowsIn(tab: tab.rawValue, pop: pop, home: home != nil, duo: Duo.shared.paired != nil, testing: testing, status: tab == .info ? status : [], buttons: tab == .info ? switches : [])
        if let r: [Row] = engine?.call("rows", i), r != rows { rows = r }
    }
    private var status: [[String]] {
        let geo: String = !location.allowed ? "Inactive" : me.map { "Active, à \(Int($0.acc)) m près" + ($0.on ? ", calée sur la rue" : "") + (location.blurred ? ". Activez « Position exacte » dans Réglages." : "") } ?? "Autorisée, recherche en cours"
        return [["Position", geo], ["Vitesse de marche", speed.map { String(format: "%.1f km/h, mesurée", $0 * 0.06).replacingOccurrences(of: ".", with: ",") } ?? "4,4 km/h, puis la vôtre dès que vous marchez"], ["Métros", view?.live == true ? "En direct" : "Horaires prévus du 31"], ["Sans réseau", "Tout le calcul se fait dans l'iPhone. Seul le fond de carte a besoin d'internet."]]
    }
    private var switches: [[String]] {
        (location.allowed ? [] : [["Activer ma position", "geo", "white"]]) + [["Consignes à voix haute : \(voice ? "activées" : "coupées")", "voice", voice ? "mint" : "dark"], [preview != nil ? "Quitter l'aperçu" : "Essayer l'app à une autre heure", "prev31", "dark"], ["Animations : \(effects ? "activées" : "coupées, batterie préservée")", "fx", "dark"]]
    }
    private func effectsOf(_ v: NightView) {
        if let m = v.moved { changed(m, v) }
        if v.guide, v.id == "resto", !yum, v.title == "Bon appétit" { yum = true; save(); say("Bon appétit à vous deux !"); Notifier.shared.now("yum", "Bon appétit à vous deux !", "L'app surveille la foule et les métros. Elle vous prévient quand il faut partir."); buzz(.success) }
        if v.guide { talk(v) }
        if v.guide, v.ride?.left == 1, v.id != "change", !stopWarned { stopWarned = true; buzz(.warning); if !foreground { Notifier.shared.now("stop", "Descendez au prochain arrêt", v.ride?.dest ?? "", urgent: true) } } else if v.ride == nil { stopWarned = false }
        if v.guide, let m = v.msg, m != lastMsg { lastMsg = m; save(); buzz(.warning); Notifier.shared.now("msg", "Changement de station", m, urgent: true) }
        if v.guide { Notifier.shared.plan(v, self); LiveCenter.shared.update(state(v), alert: v.moved != nil && v.moved != "fin") }
    }
    private func changed(_ m: String, _ v: NightView) {
        if m == "fin" { finish(); return }
        save(); sheet = nil; bigMap = false; buzz(.success); stopWarned = false
        if m == "resto" { yum = false; say("Bien arrivés chez Mr Zhang") }
        if !foreground, m != "resto", !LiveCenter.shared.running { Notifier.shared.now("step", v.title, v.body.isEmpty ? v.then : v.body) }
    }
    /// Une consigne n'est dite qu'une fois : à l'approche, puis au moment de tourner.
    private func talk(_ v: NightView) {
        guard voice else { return }
        var t = ""
        if let w = v.warn.first { t = w } else if let r = v.turn { let d = Int(r.over.filter(\.isNumber)) ?? 0; if r.over == "Maintenant" { t = r.text } else if r.over.hasPrefix("Dans"), r.over.hasSuffix(" m"), d <= 60 { t = "Dans \(d) mètres, \(r.text)" } else if v.moved != nil { t = "\(r.over), \(r.text)" } } else if v.moved != nil { t = v.title + ". " + v.body }
        let k = v.id + (v.warn.first ?? (v.turn?.text ?? "")) + (v.turn?.over == "Maintenant" ? "!" : "")
        guard !t.isEmpty, k != spoken else { return }; spoken = k; speaker.say(t)
    }
    private func finish() {
        say("Bien rentrés. Bonne année !"); lastMsg = nil; yum = false; save(); buzz(.success)
        declined = true; motion.stop(); if voice { speaker.say("Vous êtes rentrés. Bonne année !") }
        Notifier.shared.clear(); LiveCenter.shared.end(); location.background = false; tick()
    }

    // MARK: actions
    func start() {
        preview = nil; playing = false; manualPreview = false
        guard isNight, let v: NightView = engine.flatMap({ e in _ = e.raw("state", input); return e.call("start") }) else { return }
        location.start(); location.background = true; motion.start(); Duo.shared.start(); declined = false; Notifier.shared.ask(); save(); view = v
        LiveCenter.shared.start(state(v), asked: true); Notifier.shared.plan(v, self); liveOn = LiveCenter.shared.running; buzz(.success); tick()
    }
    /// Le 31, ouvrir l'app après 19:10 suffit : la soirée démarre sans bouton.
    private func autoStart() { guard foreground, welcomed, isNight, preview == nil, !guiding, !declined, realMinute >= -290, realMinute <= 100, !testing31 || ProcessInfo.processInfo.arguments.contains("-n31auto") else { return }; start(); if guiding { say("La soirée est lancée") } }
    func stop() { declined = true; motion.stop(); speaker.stop(); guard let v: NightView = engine?.call("stop") else { return }; save(); apply(v); LiveCenter.shared.end(); Notifier.shared.clear(); location.background = false; liveOn = false }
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
                let pace: [String: Double] = ["resto": 9, "rdv": 4, "show": 2.2, "place": 7], k: Double = pace[self.view?.id ?? ""] ?? 2.6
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
                let shown: NightView? = engine.call("state", x)
                if let v = shown { let s = self.state(v, frozen: true); if i == 0 { LiveCenter.shared.start(s, asked: true) } else { LiveCenter.shared.update(s, alert: false) } }
                self.liveOn = true; self.tick(); try? await Task.sleep(for: .seconds(i == 0 ? 4 : 2.4))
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
        if p == .active { if welcomed, location.allowed { location.start() }; if guiding || duoOpen { Duo.shared.start() }; tick(); autoStart(); Task { await feed.refresh(force: true) } }
        else if p == .background { save(); playing = false; location.compass(false); Duo.shared.stop(); if !guiding && !testing { location.stop() } }
    }
    private struct Raw: Encodable { let t, acc, spd, crs: Double; let p: [Double]; let still: Double? }
    private func moved(_ l: CLLocation) {
        let t = now.timeIntervalSince1970 + min(0, l.timestamp.timeIntervalSinceNow), old = me
        let r = Raw(t: t, acc: l.horizontalAccuracy, spd: l.speedAccuracy >= 0 && l.speedAccuracy < 2 ? l.speed : l.speed >= 0 && l.speedAccuracy < 0 ? l.speed : -1, crs: l.courseAccuracy >= 0 && l.courseAccuracy < 50 ? l.course : l.courseAccuracy < 0 && l.course >= 0 ? l.course : -1, p: [l.coordinate.latitude, l.coordinate.longitude], still: motion.still)
        if let f: Fixed = engine?.call("fix", r) { me = f }
        let far = old.map { $0.p.coord.distance(me?.p.coord ?? $0.p.coord) > 4 } ?? true
        if far, t - lastFixTick > (foreground ? 0.9 : 2.5) { lastFixTick = t; tick() }
    }
    private struct Walked: Encodable { let t, d: Double; let hdg: Double? }
    private func stepped(_ d: Double) { if let f: Fixed = engine?.call("steps", Walked(t: now.timeIntervalSince1970, d: d, hdg: heading)) { me = f } }

    // MARK: Live Activity
    private static let icons: [String: String] = ["rdv": "person.2.fill", "corr": "arrow.triangle.swap", "resto": "fork.knife", "go": "arrow.up", "gate": "shield.lefthalf.filled", "place": "mappin.and.ellipse", "show": "sparkles", "back": "arrow.up", "home": "house.fill"]
    typealias Live = NightAttributes.ContentState
    func state(_ v: NightView, frozen: Bool = false) -> Live {
        let lines: [String: String] = ["m11": "11", "m2": "2", "metro": v.line ?? "2", "change": "1"]
        var short = v.now, label = "", end: Date?, clock: String?
        if let t = v.turn { let d = t.over.replacingOccurrences(of: "Dans ", with: ""); short = d == "Maintenant" ? "Ici" : d }
        if let c = v.count {
            label = c.label; short = c.at
            if frozen { let n = max(0, Int((c.to - frozenMinute(v)).rounded())); clock = n >= 60 ? "\(n / 60) h \(String(format: "%02d", n % 60))" : "\(n) min" } else { end = date(c.to) }
        } else if v.id == "go" { label = "au contrôle" } else if v.id == "back" { label = "à \(v.station?.n ?? "la station")" }
        let join = v.turn?.icon == "join"
        let symbol: String = join ? "mappin" : Self.icons[v.id] ?? "sparkles"
        let over: String = v.ride.map { $0.left > 1 ? "\($0.left) arrêts" : "Prochain arrêt" } ?? v.turn?.over ?? (v.dinner != nil && v.title == "Bon appétit" ? "Chez Mr Zhang" : "")
        let title: String = v.turn?.text ?? v.title.replacingOccurrences(of: "Allez vers\u{00a0}: ", with: "")
        if (v.id == "go" || v.id == "back"), v.kpi.count > 1 { clock = v.kpi[1].first }          // heure d'arrivée, en grand
        return Live(step: v.id, index: v.index, total: v.total, over: over, title: title, short: short, symbol: symbol, angle: join ? nil : v.turn?.deg, line: lines[v.id], start: nil, end: end, endLabel: label, clock: clock, facts: facts(v), action: frozen ? "" : v.main, warn: v.warn.first, mood: v.mood, progress: v.progress ?? 0.5, skin: v.sign.skin, top: v.sign.top, name: v.sign.name, caps: v.sign.caps, dist: v.sign.dist, at: v.at)
    }
    private func facts(_ v: NightView) -> [NightAttributes.Fact] {
        typealias F = NightAttributes.Fact
        if let d = v.dinner { return [F(v: v.leaveAt ?? "", l: "départ conseillé"), F(v: d.crowd, l: "sur les Champs")] }
        if v.id == "back", let s = v.station { return [F(v: v.kpi.first?.first ?? "", l: "à pied"), F(v: v.homeAt, l: "maison"), F(v: s.n, l: "ligne \(s.line)")] }
        if v.id == "go" { return [F(v: v.kpi.first?.first ?? "", l: "à pied"), F(v: v.kpi.last?.first ?? "", l: "de marge")] }
        if v.id == "show" { return [F(v: "George-V", l: "sortie"), F(v: v.homeAt, l: "maison")] }
        if let r = v.ride { return [F(v: r.next, l: r.left > 1 ? "prochain arrêt" : "descendez ici"), F(v: v.index < 4 ? v.chain.first { $0.id == "resto" }?.at ?? "" : v.homeAt, l: v.index < 4 ? "au restaurant" : "maison")] }
        let ride = ["m11", "m2", "metro", "change", "rdv", "corr", "home"].contains(v.id)
        if ride || v.kpi.isEmpty { return v.index < 4 ? [F(v: v.chain.first { $0.id == "resto" }?.at ?? "", l: "au restaurant")] : [F(v: v.homeAt, l: "maison")] }
        return v.kpi.prefix(3).map { F(v: $0.first ?? "", l: $0.count > 1 ? $0[1] : "") }
    }
    private func frozenMinute(_ v: NightView) -> Double { let p = v.now.split(separator: ":").compactMap { Double($0) }; guard p.count == 2 else { return 0 }; let m = p[0] * 60 + p[1]; return m > 720 ? m - 1440 : m }
}
