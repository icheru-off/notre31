import MapKit
import SwiftUI

/// Carte 3D qui suit la marche, avec métros, foule et tracé animés par-dessus.
struct NightMap: View {
    /// Bas de la plaque et haut de la feuille : la partie visible est entre les deux, centrée sur la carte.
    let hang: CGFloat, cut: CGFloat
    private var zoomOut: Double { Double(hang + cut) / 440 }
    private var share: Double { max(0.25, Double((cut - hang) / (cut + hang))) }
    @Environment(Night.self) private var night
    @Environment(\.scenePhase) private var phase
    @State private var cam: MapCameraPosition = .camera(MapCamera(centerCoordinate: .init(latitude: 48.8703, longitude: 2.2975), distance: 5200, heading: 0, pitch: 0))
    @State private var key = ""
    @State private var mode: Follow = .trip
    @State private var north = 0.0               // orientation de la carte, pour le cône de direction
    @State private var fx = MapFX()

    struct Pin: Identifiable { let id: String; let p: CLLocationCoordinate2D; let title: String; var symbol: String?; var line: String?; var color: Color = .cobalt; var ink: Color = .white; var big = false; var spot: Bool = false; var round = false }

    /// Ce que suit la caméra : le trajet, vous, vous et la boussole, ou rien quand on déplace la carte.
    enum Follow { case trip, me, compass, free }

    var body: some View {
        MapReader { proxy in
            Map(position: $cam, interactionModes: [.pan, .zoom, .pitch, .rotate]) {
                if let g = night.geo {
                    MapPolygon(coordinates: g.zone.map(\.coord)).foregroundStyle(Color(hex: "#FF7A1A").opacity(0.13)).stroke(Color(hex: "#FF7A1A"), style: StrokeStyle(lineWidth: 2.2, dash: [5, 5]))
                    ForEach(lines, id: \.self) { k in if let l = g.lines[k] { MapPolyline(coordinates: l.g.map(\.coord)).stroke(Color.line(l.line).opacity(0.9), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)) } }
                    if let r = route, let c = g.routes[r]?.map(\.coord) { MapPolyline(coordinates: c).stroke(Color.cobalt, style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round)); MapPolyline(coordinates: c).stroke(Color.email, style: StrokeStyle(lineWidth: 6.5, lineCap: .round, lineJoin: .round)) }
                }
                ForEach(pins) { p in Annotation(p.title, coordinate: p.p) { PinDot(pin: p) }.annotationTitles(p.title.isEmpty ? .hidden : .automatic) }
                if night.preview != nil, let v = night.view { Annotation("", coordinate: v.here.coord) { MeDot(real: false) }.annotationTitles(.hidden) }
                if let p = night.shown {                                  // vous, toujours affiché : aperçu ou non, Paris ou non
                    if let a = night.me?.acc, a > 14, a < 800, night.view?.aboard != true { MapCircle(center: p.coord, radius: a).foregroundStyle(Color(hex: "#7CC7FF").opacity(0.13)).stroke(Color(hex: "#7CC7FF").opacity(0.5), lineWidth: 1) }
                    Annotation("", coordinate: p.coord) { MeDot(real: true, angle: night.heading.map { $0 - north }) }.annotationTitles(.hidden)
                }
                if let s = Duo.shared.spot, Duo.shared.paired != nil { Annotation("L'autre iPhone", coordinate: s.p.coord) { PinDot(pin: Pin(id: "duo", p: s.p.coord, title: "", symbol: "heart.fill", color: Color(hex: "#FF5FA2"), ink: .white)) } }
            }
            .mapStyle(.standard(elevation: .realistic, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
            .mapControlVisibility(.hidden)
            .overlay { effects(proxy) }
            .onMapCameraChange(frequency: .continuous) { north = $0.camera.heading }
            .onChange(of: cam.positionedByUser) { _, u in if u { mode = .free } }
        }
        .overlay(alignment: .topTrailing) {
            MapKey(icon: ["location", "location.fill", "location.north.line.fill", "location"][[Follow.trip, .me, .compass, .free].firstIndex(of: mode) ?? 0], label: "Me recentrer", on: mode == .me || mode == .compass, action: recenter)
                .padding(.trailing, 12).padding(.top, hang + 10).accessibilityIdentifier("recenter")
        }
        .onChange(of: night.shown) { if mode == .me || mode == .compass { follow() } }
        .onChange(of: night.heading) { if mode == .compass { follow() } }
        .onChange(of: camKey, initial: true) { follow() }
        .onChange(of: night.tab) { mode = .trip; key = ""; follow() }
        .onChange(of: night.view?.id) { if mode == .free { mode = .trip }; key = ""; follow() }
    }

    // MARK: contenu
    private var tab: Tab { night.tab == .info ? .now : night.tab }
    private var lines: [String] { tab == .now ? night.view?.lines ?? [] : tab == .home ? Array(Set((night.homes?.list.prefix(4) ?? []).compactMap { ["2": "2n", "6": "6n", "9": "9m", "1": "1v"][$0.line] })).sorted() : [] }
    private var route: String? {
        guard let v = night.view else { return nil }
        if tab == .now { return v.route }
        guard let g = night.geo else { return nil }
        if tab == .home, let t = night.homes?.list.first?.trace, let e = g.pts["sortie"], v.here.coord.distance(e.coord) < 700 { return t }
        if tab == .spot, let a = night.spots?.list.first, let r = g.pts["resto"], v.here.coord.distance(r.coord) < 350 { return a.out ? "foch" : "aller" }
        return nil
    }
    private var pins: [Pin] {
        guard let g = night.geo, let v = night.view else { return [] }
        func at(_ k: String) -> CLLocationCoordinate2D { (g.pts[k] ?? [48.87, 2.3]).coord }
        var l = [Pin(id: "arc", p: at("arc"), title: "Arc", symbol: "building.columns.fill", color: Color(hex: "#6A35E0"))]
        func st(_ id: String, _ p: CLLocationCoordinate2D, _ n: String, _ line: String, _ big: Bool = false) -> Pin { Pin(id: id, p: p, title: n, line: line, color: .badge(line), ink: .lineText(line), big: big, round: true) }
        switch tab {
        case .spot: for (i, s) in (night.spots?.list ?? []).enumerated() { l.append(Pin(id: s.id, p: s.p.coord, title: i == 0 ? s.n : "", symbol: i == 0 ? "flag.fill" : nil, color: .level(s.level.n), ink: .noir, big: i == 0, spot: true)) }; if let a = night.spots?.list.first, let e = a.ep, !a.out, !a.inside { l.append(Pin(id: "ent", p: e.coord, title: "Entrée", symbol: "checkmark.shield", color: Color(hex: "#FF7A1A"), ink: .noir)) }
        case .home: for (i, o) in (night.homes?.list ?? []).enumerated() { l.append(st(o.key, o.p.coord, i == 0 ? o.n : "", o.line, i == 0)) }; for o in night.homes?.shut ?? [] { l.append(Pin(id: "x" + o.key, p: o.p.coord, title: "", symbol: "xmark", color: Color(hex: "#3B3E4C"), ink: .gris, round: true)) }
        default:
            if v.index <= 5 { l.append(Pin(id: "resto", p: at("resto"), title: "Mr Zhang", symbol: "fork.knife", color: Color(hex: "#C4261D"))) }
            if ["rdv", "m11", "corr"].contains(v.id) { l.append(st("j", at("jourdain"), "Jourdain", "11")); l.append(st("b", at("belleville"), "Belleville", "2")) }
            if v.id == "go" || v.id == "gate" { l.append(Pin(id: "gate", p: v.id == "gate" ? v.target?.coord ?? at("controle") : at("controle"), title: "Contrôle", symbol: "checkmark.shield", color: Color(hex: "#FF7A1A"), ink: .noir)) }
            if v.id == "place", let s = v.spot { l.append(Pin(id: "best", p: s.p.coord, title: s.n, symbol: "flag.fill", color: Color(hex: "#6A35E0"), big: true)) }
            if v.id == "show" || v.id == "back" { l.append(Pin(id: "out", p: at("sortie"), title: "Sortie", symbol: "figure.walk")) }
            if v.id == "back", let s = v.station { l.append(st("st", s.p.coord, s.n, s.line, true)) }
            if v.id == "metro" || v.id == "change" { l.append(st("nat", at("nation"), "Nation", "1")); if v.id == "change" { l.append(st("pv", at("vincennes"), "Porte de Vincennes", "1")) } }
            if v.id == "home", let h = night.home { l.append(Pin(id: "home", p: h.coord, title: "Maison", symbol: "house.fill")) }
        }
        return l
    }

    // MARK: caméra
    /// Un appui : sur vous. Un deuxième : la carte tourne avec vous. Un troisième : retour au trajet.
    private func recenter() {
        night.buzz(.light)
        guard night.position != nil else {
            if night.location.status == .denied || night.location.status == .restricted { night.say("Position refusée. Autorisez-la dans Réglages, Notre 31."); return }
            night.location.start(); night.say("Recherche de votre position"); mode = .me; return
        }
        if night.location.blurred { night.location.sharpen() }
        switch mode {
        case .me: if night.heading != nil { mode = .compass; night.say("La carte tourne avec vous") } else { mode = .trip }
        case .compass: mode = .trip; night.say("Vue du trajet")
        default: mode = .me; night.say(night.me.map { "Vous êtes ici, à \(Int($0.acc)) m près" } ?? "Vous êtes ici")
        }
        key = ""; follow()
    }
    private var camKey: String {
        guard let v = night.view else { return "" }
        return "\(night.tab)\(v.id)\(Int(v.here[0] * 9000))\(Int(v.here[1] * 6000))\(night.homes?.list.first?.key ?? "")\(v.spot?.id ?? "")"
    }
    private func fly(_ c: MapCamera, _ d: Double) { withAnimation(night.playing && !key.isEmpty ? .linear(duration: 0.35) : .smooth(duration: d)) { cam = .camera(c) } }
    private func fit(_ pts: [CLLocationCoordinate2D], _ k: String, pitch: Double = 0, heading: Double = 0) {
        guard key != k else { return }; key = k
        let la = pts.map(\.latitude), lo = pts.map(\.longitude), c = CLLocationCoordinate2D(latitude: (la.min()! + la.max()!) / 2, longitude: (lo.min()! + lo.max()!) / 2)
        let h = (la.max()! - la.min()!) * 111_195, w = (lo.max()! - lo.min()!) * 73_200
        fly(MapCamera(centerCoordinate: c, distance: max(1100, max(h * 2.75 / share, w * 2.5 * Double(hang + cut) / 393)) * (pitch > 0 ? 1.05 : 1), heading: heading, pitch: pitch), 1)
    }
    private func follow() {
        if mode == .free { return }
        if mode != .trip {
            guard let p = night.shown?.coord else { return }
            let turn = mode == .compass, wide: Double = max(620.0, min(9000.0, (night.me?.acc ?? 10.0) * 9.0)) * zoomOut
            withAnimation(.smooth(duration: key == "me" ? 0.45 : 0.9)) { cam = .camera(MapCamera(centerCoordinate: p, distance: wide, heading: turn ? night.heading ?? 0 : 0, pitch: turn ? 50 : 0)) }
            key = "me"; return
        }
        guard let v = night.view, let g = night.geo else { return }
        func at(_ k: String) -> CLLocationCoordinate2D { (g.pts[k] ?? [48.87, 2.3]).coord }
        let me = v.here.coord
        switch tab {
        case .spot: fit([at("arc"), at("foch")] + (night.spots?.list.map { $0.p.coord } ?? []), "spot", pitch: 38, heading: -20)
        case .home: if let a = night.homes?.list.first { fit([me, a.p.coord, at("arc")], "h" + a.key) }
        default:
            switch v.id {
            case "go", "back":
                guard v.turn != nil, let r = v.route, let a: Along = night.engine?.call("along", AlongIn(route: r, p: v.here)) else { fit([me, v.target?.coord ?? at("arc")], v.id + "x"); return }
                key = "g" + v.id; let on = a.off < 140 && a.left > 30
                fly(MapCamera(centerCoordinate: on ? a.centre.coord : me, distance: 600 * zoomOut, heading: on ? me.bearing(to: a.ahead.coord) : 0, pitch: 58), 0.95)
            case "m2", "metro": key = "g" + v.id; fly(MapCamera(centerCoordinate: me, distance: 7600 * zoomOut), 1)
            case "resto": if key != "resto" { key = "resto"; fly(MapCamera(centerCoordinate: .init(latitude: 48.8716, longitude: 2.2895), distance: 1900 * zoomOut, heading: 62, pitch: 55), 1.6) }
            case "show": if key != "show" { key = "show"; fly(MapCamera(centerCoordinate: .init(latitude: 48.87285, longitude: 2.29785), distance: 1150 * zoomOut, heading: -66, pitch: 64), 1.8) }
            case "gate": fit([v.target?.coord ?? at("controle"), at("arc")], "gate\(v.target ?? [])", pitch: 45, heading: -25)
            case "place": fit([at("arc"), v.spot?.p.coord ?? me], "place" + (v.spot?.id ?? ""), pitch: 52, heading: -66)
            case "change", "home": fit([v.id == "home" ? night.home?.coord ?? at("nation") : at("nation"), at("vincennes")], v.id)
            default: fit([at("jourdain"), at("belleville")], "rdv")
            }
        }
    }
    struct AlongIn: Encodable { let route: String; let p: [Double] }

    // MARK: calque animé
    /// Repères à ne pas recouvrir par le tracé : position et demi-largeur.
    private var holes: [(CLLocationCoordinate2D, Double)] {
        var h = pins.map { ($0.p, $0.big ? 21.0 : $0.spot && $0.symbol == nil ? 13 : 16) }
        if let p = night.shown { h.append((p.coord, 13)) }
        if night.preview != nil, let v = night.view { h.append((v.here.coord, 13)) }
        return h
    }
    private func effects(_ proxy: MapProxy) -> some View {
        TimelineView(.animation(minimumInterval: night.effects ? 1.0 / 30.0 : 1.0 / 12.0, paused: phase == .background)) { t in
            Canvas { g, s in fx.draw(&g, s, t.date, proxy, night, lines, route, holes) }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct PinDot: View {
    let pin: NightMap.Pin
    @State private var pulse = false
    var body: some View {
        let d: CGFloat = pin.big ? 42 : pin.spot && pin.symbol == nil ? 25 : 33, r: CGFloat = pin.round ? d / 2 : d * 0.24
        ZStack {
            if pin.big { RoundedRectangle(cornerRadius: r).stroke(Color.email, lineWidth: 3).frame(width: d, height: d).scaleEffect(pulse ? 1.7 : 1).opacity(pulse ? 0 : 0.8).animation(.easeOut(duration: 2).repeatForever(autoreverses: false), value: pulse) }
            RoundedRectangle(cornerRadius: r).fill(pin.color).overlay(RoundedRectangle(cornerRadius: r).strokeBorder(Color.email, lineWidth: 3)).frame(width: d, height: d).shadow(color: .black.opacity(0.4), radius: 5, y: 3)
            if let l = pin.line { Text(l).font(.fixedDisplay(d * 0.62)).foregroundStyle(pin.ink) } else if let s = pin.symbol { Image(systemName: s).font(.system(size: d * 0.44, weight: .bold)).foregroundStyle(pin.ink) }
        }.onAppear { pulse = true }
    }
}
struct MeDot: View {
    let real: Bool; var angle: Double?
    var body: some View {
        let c = real ? Color(hex: "#2F9BFF") : Color.brume
        ZStack {
            if let angle { Cone().fill(LinearGradient(colors: [c.opacity(0.75), c.opacity(0)], startPoint: .bottom, endPoint: .top)).frame(width: 54, height: 46).offset(y: -25).rotationEffect(.degrees(angle)) }
            Circle().fill(c.opacity(0.28)).frame(width: 40, height: 40)
            Circle().fill(c).overlay(Circle().strokeBorder(.white, lineWidth: 4)).frame(width: 24, height: 24)
        }.frame(width: 100, height: 100).allowsHitTesting(false).accessibilityLabel("Vous")
    }
    private struct Cone: Shape { func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: r.midX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.minY + 6)); p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + 6), control: CGPoint(x: r.midX, y: r.minY - 6)); p.closeSubpath() } } }
}

@MainActor final class MapFX {
    private struct Dot { var k, o, s, p: Double }
    private var crowd = (0..<120).map { _ in Dot(k: .random(in: 0...1), o: .random(in: -1...1), s: .random(in: 0.4...1.2) * (Bool.random() ? 1 : -1), p: .random(in: 0...6)) }
    private let fire = FireEngine()
    private var sets: [TrainSet] = [], setsAt = Date.distantPast, setsKey = ""
    private struct In: Encodable { let keys: [String]; let now: Double }

    func draw(_ g: inout GraphicsContext, _ s: CGSize, _ d: Date, _ proxy: MapProxy, _ n: Night, _ keys: [String], _ route: String?, _ holes: [(CLLocationCoordinate2D, Double)]) {
        guard let v = n.view, let geo = n.geo else { return }
        let dt = fire.dt(d), t = d.timeIntervalSinceReferenceDate, a = CLLocationCoordinate2D(latitude: 48.87345, longitude: 2.2962), b = CLLocationCoordinate2D(latitude: 48.86930, longitude: 2.3098)
        func pt(_ c: CLLocationCoordinate2D) -> CGPoint? { proxy.convert(c, to: .local) }
        var m = g                                                        // le tracé contourne les repères
        for h in holes { if let p = pt(h.0) { m.clip(to: Path(ellipseIn: CGRect(x: p.x - h.1, y: p.y - h.1, width: h.1 * 2, height: h.1 * 2)), options: .inverse) } }
        if let r = route, let line = geo.routes[r], line.count > 2 { road(&m, s, line.map { pt($0.coord) }) }   // par-dessus les immeubles en 3D
        guard n.effects else { return }
        if v.avenue > 0, let p0 = pt(a), let p1 = pt(b) {
            let len = hypot(p1.x - p0.x, p1.y - p0.y), nx = -(p1.y - p0.y) / max(1, len), ny = (p1.x - p0.x) / max(1, len), sc = len / 1100
            if len > 60, len < 4000 {
                for i in 0..<Int(Double(crowd.count) * v.avenue / 100) {
                    crowd[i].k += crowd[i].s * dt * 0.0045; if crowd[i].k > 1 { crowd[i].k = 0 } else if crowd[i].k < 0 { crowd[i].k = 1 }
                    let q = crowd[i], k = pow(q.k, 1.35), c = a.latitude + (b.latitude - a.latitude) * k, o = a.longitude + (b.longitude - a.longitude) * k
                    guard let p = pt(.init(latitude: c, longitude: o)), p.x > -10, p.y > -10, p.x < s.width + 10, p.y < s.height + 10 else { continue }
                    let off = q.o * 22 * sc, r = min(3.2, max(1.3, 1.6 * sc))
                    g.fill(Path(ellipseIn: CGRect(x: p.x + nx * off - r, y: p.y + ny * off - r, width: r * 2, height: r * 2)), with: .color((k < 0.3 ? Color.rouge : k < 0.62 ? .orange2 : .jaune).opacity(0.55 + 0.35 * sin(t * 2 + q.p))))
                }
            }
        }
        if !keys.isEmpty {
            let k = keys.joined(); if d.timeIntervalSince(setsAt) > (n.playing ? 0.09 : 0.2) || k != setsKey { setsAt = d; setsKey = k; sets = n.engine?.call("trains", In(keys: keys, now: n.preview.map { $0 + (n.playing ? 0 : (t * 0.15).truncatingRemainder(dividingBy: 3)) } ?? n.realMinute)) ?? [] }
            for set in sets { for x in set.t where x.count == 4 {
                guard let p = pt(.init(latitude: x[0], longitude: x[1])), let q = pt(.init(latitude: x[2], longitude: x[3])), p.x > -30, p.y > -30, p.x < s.width + 30, p.y < s.height + 30 else { continue }
                var c = g; c.translateBy(x: p.x, y: p.y); c.rotate(by: .radians(atan2(q.y - p.y, q.x - p.x)))
                c.fill(Path(roundedRect: CGRect(x: -13, y: -5.5, width: 26, height: 11), cornerRadius: 5.5), with: .color(.email)); c.fill(Path(roundedRect: CGRect(x: -11, y: -3.5, width: 22, height: 7), cornerRadius: 3.5), with: .color(.line(set.line))); c.fill(Path(ellipseIn: CGRect(x: 6, y: -1.8, width: 3.6, height: 3.6)), with: .color(.white))
            } }
        }
        if let r = route, let line = geo.routes[r], line.count > 2 {
            let k = (t * 0.16).truncatingRemainder(dividingBy: 1)
            for i in 0..<12 { let u = k - Double(i) * 0.007; guard u > 0, let p = pt(Self.at(line, u)) else { continue }; let z = 4.6 * (1 - Double(i) / 16); m.fill(Path(ellipseIn: CGRect(x: p.x - z, y: p.y - z, width: z * 2, height: z * 2)), with: .color(Color(hex: "#5FA8FF").opacity(1 - Double(i) / 12))) }
        }
        let on = n.minute >= 0 && n.minute < 10
        if on, let p = pt(.init(latitude: 48.87379, longitude: 2.29504)) { fire.next -= dt; if fire.next < 0 { fire.launch(p.x + .random(in: -46...46), p.y, p.y - .random(in: 46...128), false); fire.next = .random(in: 0.2...0.6) } }
        if on || !fire.ps.isEmpty { fire.draw(&g, dt) }
    }
    /// Le tracé est redessiné au-dessus de la carte : MapKit le cacherait derrière les immeubles.
    private func road(_ g: inout GraphicsContext, _ s: CGSize, _ pts: [CGPoint?]) {
        var path = Path(), open = false
        for q in pts {
            guard let p = q, p.x.isFinite, p.y.isFinite, abs(p.x) < s.width * 4, abs(p.y) < s.height * 4 else { open = false; continue }
            if open { path.addLine(to: p) } else { path.move(to: p); open = true }
        }
        g.stroke(path, with: .color(Color.cobalt), style: StrokeStyle(lineWidth: 11.5, lineCap: .round, lineJoin: .round))
        g.stroke(path, with: .color(Color.email), style: StrokeStyle(lineWidth: 6.2, lineCap: .round, lineJoin: .round))
    }
    private static func at(_ l: [[Double]], _ f: Double) -> CLLocationCoordinate2D {
        var tot = 0.0, seg: [Double] = []; for i in 1..<l.count { let d = hypot(l[i][0] - l[i - 1][0], (l[i][1] - l[i - 1][1]) * 0.658); seg.append(d); tot += d }
        var x = tot * f; for (i, d) in seg.enumerated() { if x <= d, d > 0 { let k = x / d; return .init(latitude: l[i][0] + (l[i + 1][0] - l[i][0]) * k, longitude: l[i][1] + (l[i + 1][1] - l[i][1]) * k) }; x -= d }
        return l.last!.coord
    }
}
