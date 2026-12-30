import CoreLocation
import Foundation
import JavaScriptCore

/// Moteur de la soirée : le même fichier JavaScript que le site, exécuté dans l'app, sans réseau.
@MainActor final class Engine {
    private let ctx: JSContext
    private let fn: JSValue
    private(set) var lastError: String?

    init?() {
        guard let c = JSContext() else { return nil }
        ctx = c
        var failure: String?
        c.exceptionHandler = { _, e in failure = e?.toString(); NSLog("N31 moteur : %@", e?.toString() ?? "?") }
        for f in ["data", "engine", "bridge"] {
            guard let u = Bundle.main.url(forResource: f, withExtension: "js"), let s = try? String(contentsOf: u, encoding: .utf8) else { NSLog("N31 fichier absent : %@", f); return nil }
            c.evaluateScript(s, withSourceURL: u)
        }
        guard failure == nil, let g = c.objectForKeyedSubscript("n31"), !g.isUndefined else { return nil }
        fn = g
        c.exceptionHandler = { [weak self] _, e in let t = e?.toString(); NSLog("N31 moteur : %@", t ?? "?"); MainActor.assumeIsolated { self?.lastError = t } }
    }

    private struct Box<T: Decodable>: Decodable { let v: T }

    func call<T: Decodable>(_ name: String, _ arg: (any Encodable)? = nil) -> T? {
        guard let s = raw(name, arg), let d = s.data(using: .utf8) else { return nil }
        do { return try JSONDecoder().decode(Box<T>.self, from: d).v } catch { NSLog("N31 lecture %@ : %@", name, "\(error)"); lastError = "\(name) : \(error)"; return nil }
    }
    @discardableResult func raw(_ name: String, _ arg: (any Encodable)? = nil) -> String? {
        var a = ""
        if let arg { guard let d = try? JSONEncoder().encode(arg) else { return nil }; a = String(decoding: d, as: UTF8.self) }
        return rawJSON(name, a)
    }
    func rawJSON(_ name: String, _ json: String) -> String? {
        guard let r = fn.call(withArguments: [name, json]), r.isString else { return nil }
        return r.toString()
    }
    func callJSON<T: Decodable>(_ name: String, _ json: String) -> T? {
        guard let s = rawJSON(name, json), let d = s.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Box<T>.self, from: d).v
    }
}

// MARK: - Ce que renvoie le moteur

struct Input: Encodable { var now: Double, wall: Double, preview: Bool, pos: [Double]?, acc: Double, speed: Double?, mode: String, home: [Double]?, still: Double?, vehicle: Double, wrong: Bool }
/// Position filtrée et calée sur la rue par le moteur.
struct Fixed: Decodable, Equatable { let p: [Double]; let acc: Double; let src: String; let on: Bool; let v: Double?; let wrong: Bool; let crs: Double? }
struct Ride: Decodable, Equatable { let next: String; let left: Int; let dest: String }
/// Ce qu'il faut chercher des yeux : la plaque de rue, la ligne, l'enseigne.
struct Sign: Decodable, Equatable { let skin: String, top: String, name: String, caps: Bool, line: String?, icon: String?, big: String?, deg: Double?, dist: String? }
struct Turn: Decodable, Equatable { let deg: Double; let icon: String?; let over: String; let text: String }
struct Train: Decodable, Equatable, Identifiable { let m: Double; let t: String; let w: Int; let rt: Bool; var id: Double { m } }
struct Trains: Decodable, Equatable { let line: String; let dir: String; let at: String; let list: [Train] }
struct Level: Decodable, Equatable { let n: Int; let t: String; let src: String }
struct Risk: Decodable, Equatable { let t: String; let why: String; let k: Int }
struct StationInfo: Decodable, Equatable { let id: String; let line: String; let n: String; let p: [Double]; let level: Level; let risk: Risk; let last: String }
struct SpotInfo: Decodable, Equatable { let id: String; let n: String; let p: [Double]; let level: Level }
struct Scenario: Decodable, Equatable { let leave: String; let place: String; let margin: Int }
struct Dinner: Decodable, Equatable { let since: String; let scen: [Scenario]; let crowd: String; let crowdN: Int; let leave: Double; let latest: Double; let bill: Double }
struct Count: Decodable, Equatable { let to: Double; let label: String; let at: String }
struct Step: Decodable, Equatable, Identifiable { let id: String; let t: String; let c: String; let state: String; let how: String; let at: String; let dur: String; let drift: Int }
struct NightView: Decodable, Equatable {
    let id: String, index: Int, total: Int, title: String, sign: Sign, at: Double, body: String, turn: Turn?, then: String, kpi: [[String]], warn: [String], main: String, target: [Double]?, route: String?
    let trains: Trains?, station: StationInfo?, spot: SpotInfo?, dinner: Dinner?, count: Count?, progress: Double?, mood: String, line: String?, chain: [Step]
    let margin: Int?, homeAt: String, leaveAt: String?, latest: String, now: String, here: [Double], real: Bool, avenue: Double, guide: Bool, board: Double?, msg: String?, moved: String?, live: Bool, liveAt: Double?, lines: [String], ride: Ride?, aboard: Bool
}
struct Part: Decodable, Equatable { let m: Double; let k: String; let t: String }
struct HomeOption: Decodable, Equatable, Identifiable {
    let id: String, line: String, n: String, p: [Double], why: String, level: Level, risk: Risk, parts: [Part], dep: String, rt: Bool, dir: String, off: String, stop: String, end: String, homeM: Double, home: String, total: String, walk: String, last: String, shut: String?, trace: String?, info: [String], official: Bool
    var key: String { id + line }
}
struct Homes: Decodable, Equatable { let start: String, sim: Bool, list: [HomeOption], shut: [HomeOption], trains: Trains? }
struct SpotOption: Decodable, Equatable, Identifiable { let id: String, n: String, p: [Double], ep: [Double]?, txt: String, ent: String?, arc: Int, inside: Bool, out: Bool, level: Level, walk: String, queue: Int, eta: Double, etaT: String, map: Bool }
struct Spots: Decodable, Equatable { let over: Bool; let list: [SpotOption] }
struct Trouble: Decodable, Equatable, Identifiable { let k: String; let t: String; var id: String { k } }
struct Place: Decodable, Equatable, Identifiable { let n: String; let sub: String; let p: [Double]; var id: String { n } }
struct Solution: Decodable, Equatable { let title: String; let body: String; let share: Bool; let tel: String?; let opts: [Place] }
struct LineGeo: Decodable { let line: String; let g: [[Double]] }
struct Geometry: Decodable { let routes: [String: [[Double]]]; let lines: [String: LineGeo]; let zone: [[Double]]; let pts: [String: [Double]] }
struct TrainSet: Decodable { let line: String; let t: [[Double]] }
struct Along: Decodable { let off: Double; let left: Double; let ahead: [Double]; let centre: [Double] }
struct Source: Decodable { let key: String; let id: Int }

extension Array where Element == Double { var coord: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: first ?? 48.87, longitude: count > 1 ? self[1] : 2.3) } }
extension CLLocationCoordinate2D {
    func distance(_ o: CLLocationCoordinate2D) -> Double { CLLocation(latitude: latitude, longitude: longitude).distance(from: CLLocation(latitude: o.latitude, longitude: o.longitude)) }
    func bearing(to o: CLLocationCoordinate2D) -> Double { let d = atan2((o.longitude - longitude) * cos(latitude * .pi / 180), o.latitude - latitude) * 180 / .pi; return d < 0 ? d + 360 : d }
}
