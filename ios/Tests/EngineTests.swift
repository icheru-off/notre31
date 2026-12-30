import XCTest
@testable import Notre31

@MainActor final class EngineTests: XCTestCase {
    private func input(_ m: Double, preview: Bool = true, pos: [Double]? = nil) -> Input { Input(now: m, wall: midnight + m * 60, preview: preview, pos: pos, acc: 10, speed: nil, mode: "calme", home: [48.846, 2.409], still: nil, vehicle: 0, wrong: false) }

    func testEveryMinute() throws {
        let e = try XCTUnwrap(Engine()); var seen = Set<String>()
        for m in stride(from: -300.0, through: 110, by: 1) {
            let v: NightView = try XCTUnwrap(e.call("state", input(m)), "minute \(m) : \(e.lastError ?? "")"); seen.insert(v.id)
            XCTAssertFalse(v.title.isEmpty); XCTAssertEqual(v.chain.last?.id, "home"); XCTAssertFalse((v.title + v.body + v.then).contains("undefined"))
            let h: Homes = try XCTUnwrap(e.call("homes")); XCTAssertFalse(h.list.isEmpty); let s: Spots = try XCTUnwrap(e.call("spots")); XCTAssertGreaterThan(s.list.count, 3)
            let st = Night.shared.state(v, frozen: true); XCTAssertLessThan(try JSONEncoder().encode(st).count, 3500, "Live Activity trop lourde")
        }
        XCTAssertEqual(seen.count, 13); XCTAssertNil(e.lastError)
    }
    /// Chaque tuile de chaque écran se lit et tient sur six colonnes.
    func testTiles() throws {
        let e = try XCTUnwrap(Engine()); struct I: Encodable { let tab: String, pop: String?, home: Bool, duo: Bool, testing: Bool, status: [[String]], buttons: [[String]] }
        for m in stride(from: -300.0, through: 110, by: 2) { for t in ["now", "spot", "home", "info"] {
            _ = e.raw("state", input(m)); let r: [Row] = try XCTUnwrap(e.call("rows", I(tab: t, pop: nil, home: false, duo: false, testing: false, status: [["Position", "Active"]], buttons: [["Animations", "fx", "dark"]])), "\(t) \(m) : \(e.lastError ?? "")")
            XCTAssertFalse(r.isEmpty); for x in r { XCTAssertEqual(x.t.map(\.w).reduce(0, +), 6); for y in x.t { if let n = y.img { XCTAssertNotNil(UIImage(named: n), n) } } }
        } }
        for f in ["N31Geist-Medium", "N31Geist-Semi", "N31Geist-Bold"] { XCTAssertNotNil(UIFont(name: f, size: 20), f) }
    }
    func testGeometry() throws { let g: Geometry = try XCTUnwrap(Engine()?.call("geometry")); XCTAssertGreaterThan(g.routes["aller"]!.count, 40); XCTAssertEqual(g.lines.count, 6); XCTAssertEqual(g.pts["resto"]!.count, 2) }

    /// Toute la nuit avec GPS : chaque étape doit s'enchaîner seule.
    func testFullNight() throws {
        let e = try XCTUnwrap(Engine()); let g: Geometry = try XCTUnwrap(e.call("geometry")); var hist: [String] = []
        func tick(_ m: Double, _ p: [Double]?) -> NightView { let v: NightView = e.call("tick", input(m, preview: false, pos: p))!; if hist.last != v.id { hist.append(v.id) }; return v }
        func next() { let v: NightView = e.call("next")!; if hist.last != v.id { hist.append(v.id) } }
        struct F: Encodable { let route: String; let f: Double }
        _ = tick(-266, g.pts["jourdain"]); let _: NightView = e.call("start")!
        for m in stride(from: -266.0, to: -262, by: 0.5) { _ = tick(m, g.pts["jourdain"]) }
        if hist.last == "rdv" { next() }; _ = tick(-261, nil); next(); _ = tick(-258, g.pts["belleville"]); if hist.last == "m11" { next() }; _ = tick(-257, nil); if hist.last == "corr" { next() }; _ = tick(-256, nil); next()
        for m in stride(from: -255.0, to: -233, by: 1) { _ = tick(m, nil) }
        _ = tick(-232, g.pts["vh"]); _ = tick(-231, g.pts["resto"]); XCTAssertEqual(hist.last, "resto")
        for m in stride(from: -230.0, to: -131, by: 1) { _ = tick(m, g.pts["resto"]) }
        for i in 0...50 { let p: [Double] = e.call("path", F(route: "aller", f: Double(i) / 50))!; _ = tick(-130 + Double(i) / 2, p) }
        XCTAssertEqual(hist.last, "gate"); next()
        let s: Spots = e.call("spots")!; for m in stride(from: -80.0, to: 11, by: 1) { _ = tick(m, s.list[0].p) }
        XCTAssertEqual(hist.last, "show"); let b = tick(12, g.pts["sortie"]); if hist.last == "show" { next() }; XCTAssertEqual(hist.last, "back"); _ = b
        let r = tick(12.5, g.pts["sortie"]).route ?? "victorhugo"
        for i in 0...50 { let p: [Double] = e.call("path", F(route: r, f: Double(i) / 50))!; _ = tick(13 + Double(i) * 0.46, p) }
        if hist.last == "back" { next() }; _ = tick(38, nil); next(); for m in stride(from: 39.0, to: 72, by: 1) { _ = tick(m, nil) }
        _ = tick(73, g.pts["nation"]); if hist.last == "metro" { next() }; _ = tick(78, g.pts["vincennes"]); if hist.last == "change" { next() }
        XCTAssertEqual(hist, ["rdv", "m11", "corr", "m2", "resto", "go", "gate", "place", "show", "back", "metro", "change", "home"])
        XCTAssertEqual(tick(95, [48.846, 2.409]).moved, "fin"); XCTAssertNil(e.lastError)
    }
    /// GPS volontairement mauvais : la position filtrée doit rester au moins deux fois plus près de la vérité.
    func testTracker() throws {
        let e = try XCTUnwrap(Engine()); struct F: Encodable { let route: String; let f: Double }; struct R: Encodable { let t, acc, spd, crs: Double; let p: [Double]; let still: Double? }; struct W: Encodable { let t, d: Double; let hdg: Double? }
        _ = e.raw("state", input(-130, preview: false, pos: [48.87, 2.2841])); let _: NightView = try XCTUnwrap(e.call("start")); while true { let v: NightView = e.call("state", input(-129, preview: false, pos: [48.8698, 2.2855]))!; if v.id == "go" { break }; let _: NightView = e.call("next")! }
        var raw: [Double] = [], out: [Double] = [], ex = 0.0, ey = 0.0; var g = SystemRandomNumberGenerator()
        func n() -> Double { (0..<6).map { _ in Double.random(in: -1...1, using: &g) }.reduce(0, +) / 1.41 }
        for i in 0..<900 {
            let t = midnight - 129 * 60 + Double(i), p: [Double] = e.call("path", F(route: "aller", f: 0.02 + Double(i) * 1.23 / 1800))!; ex = ex * 0.95 + n() * 4; ey = ey * 0.95 + n() * 4
            if i % 3 == 0 { let _: Fixed? = e.call("steps", W(t: t, d: 3.69, hdg: nil)) }
            let q = [p[0] + ey / 111_195, p[1] + ex / 73_140]; if let o: Fixed = e.call("fix", R(t: t, acc: 14, spd: 1.2, crs: -1, p: q, still: 0)), i > 30 { raw.append(q.coord.distance(p.coord)); out.append(o.p.coord.distance(p.coord)) }
        }
        let a = raw.sorted()[raw.count / 2], b = out.sorted()[out.count / 2]; print("N31 GPS brut \(a) m, filtré \(b) m"); XCTAssertLessThan(b, a / 1.6)
    }
    func testClosureSwitchesStation() throws {
        let e = try XCTUnwrap(Engine()); _ = e.raw("state", input(14, preview: false, pos: [48.87006, 2.301])); let v: NightView = try XCTUnwrap(e.call("start")); XCTAssertEqual(v.station?.id, "victorhugo")
        let w = midnight + 19 * 60, dep = (0..<20).map { "{\"t\":\(w + Double($0) * 180),\"s\":\(w + Double($0) * 180),\"rt\":true}" }.joined(separator: ",")
        let st = "\"closed\":{},\"shut\":{},\"info\":[],\"cancel\":0"
        _ = e.rawJSON("feed", "{\"phase\":\"retour\",\"at\":\(w),\"stations\":{\"victorhugo\":{\"dep\":{\"2\":[\(dep)]},\"soon\":{\"2\":{\"t\":\(midnight + 2100),\"txt\":\"Fermeture\"}},\(st)},\"dauphine\":{\"dep\":{\"2\":[\(dep)]},\"soon\":{},\(st)}}}")
        let x: NightView = try XCTUnwrap(e.call("tick", input(19, preview: false, pos: [48.87006, 2.301]))); XCTAssertNotEqual(x.station?.id, "victorhugo"); XCTAssertNotNil(x.msg)
    }
    func testSpeed() throws { let e = try XCTUnwrap(Engine()); measure { for m in stride(from: -260.0, to: 90, by: 10) { let _: NightView? = e.call("state", input(m)) } } }
}
