import SwiftUI

/// Moteur de particules : gravité, frottement, traînées. Dessiné en Canvas, coupé quand l'app n'est pas visible.
final class FireEngine {
    struct P { var x, y, vx, vy, l, m, w, g: Double; var c: Color; var tw: Bool }
    struct R { var x, y0, ty, k, v: Double; var c: Color; var big: Bool }
    static let colors: [Color] = [.jaune, Color(hex: "#FF4D5E"), .vert, .email, Color(hex: "#5FA8FF"), Color(hex: "#FF7AC0")]
    var ps: [P] = [], rs: [R] = [], next = 0.15, last: Date?, n = 0
    func launch(_ x: Double, _ y0: Double, _ y: Double, _ big: Bool) { if rs.count < 9 { rs.append(R(x: x, y0: y0, ty: y, k: 0, v: .random(in: 0.92...1.1), c: Self.colors.randomElement()!, big: big)) } }
    private func burst(_ r: R) {
        guard ps.count < 640 else { return }
        let t = Double.random(in: 0...1), n = r.big ? 84 : 54, v0 = r.big ? 210.0 : 150
        for i in 0..<n {
            let a: Double = Double(i) / Double(n) * 2 * Double.pi + Double.random(in: -0.03...0.03), s: Double
            if t < 0.35 { s = i % 2 == 0 ? v0 : v0 * 0.62 } else if t < 0.6 { s = v0 * Double.random(in: 0.82...1) } else { s = v0 * Double.random(in: 0...1).squareRoot() }
            let life: Double = Double.random(in: 1.1...(t > 0.8 ? 2.5 : 1.8)), c: Color = t < 0.35 && i % 2 == 1 ? Color.email : r.c
            ps.append(P(x: r.x, y: r.ty, vx: cos(a) * s, vy: sin(a) * s, l: 0, m: life, w: r.big ? 2.5 : 1.9, g: t > 0.8 ? 95 : 62, c: c, tw: t > 0.6))
        }
    }
    func dt(_ d: Date) -> Double { let x = last.map { min(0.05, max(0, d.timeIntervalSince($0))) } ?? 0.016; last = d; return x }
    func draw(_ g: inout GraphicsContext, _ dt: Double, ground: Double = .infinity) {
        g.blendMode = .plusLighter
        for i in rs.indices.reversed() {
            rs[i].k += dt * rs[i].v / 0.95; let r = rs[i], e = 1 - pow(1 - min(1, r.k), 2.2), y = r.y0 + (r.ty - r.y0) * e
            g.stroke(Path { $0.move(to: CGPoint(x: r.x, y: y + 16 * (1 - e) + 3)); $0.addLine(to: CGPoint(x: r.x, y: y)) }, with: .color(Color(hex: "#FFE9B8").opacity(0.85)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            if r.k >= 1 { burst(r); rs.remove(at: i) }
        }
        let drag = pow(0.18, dt)
        for i in ps.indices.reversed() {
            ps[i].l += dt; if ps[i].l > ps[i].m { ps.swapAt(i, ps.count - 1); ps.removeLast(); continue }
            ps[i].vx *= drag; ps[i].vy = ps[i].vy * drag + ps[i].g * dt; let ox = ps[i].x, oy = ps[i].y; ps[i].x += ps[i].vx * dt; ps[i].y += ps[i].vy * dt
            let p = ps[i]; if p.y > ground { continue }
            let k: Double = 1 - p.l / p.m, o: Double = p.tw && k < 0.5 ? k * (Bool.random() ? 0.3 : 1.6) : k, wide: Double = p.w * (0.45 + k * 0.6)
            let from = CGPoint(x: ox - p.vx * 0.035, y: oy - p.vy * 0.035), to = CGPoint(x: p.x, y: p.y)
            g.stroke(Path { $0.move(to: from); $0.addLine(to: to) }, with: .color(p.c.opacity(min(1, o))), style: StrokeStyle(lineWidth: wide, lineCap: .round))
        }
        g.blendMode = .normal
    }
}

/// Ce qui remplace la carte au restaurant et pendant le spectacle.
struct StageView: View {
    @Environment(Night.self) private var night
    let mood: String
    var body: some View {
        if mood == "dinner" { DinnerView() }
        else { FireworksView(mode: night.minute < -10 ? .wait : night.minute < 0 ? .mapping : .fire) }
    }
}

struct FireworksView: View {
    enum Mode { case welcome, wait, mapping, fire }
    var mode: Mode
    @State private var e = FireEngine()
    @State private var size = CGSize.zero
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    private struct Star { let x, y, r, p: Double }
    private static let stars: [Star] = (0..<50).map { (i: Int) -> Star in
        let x = Double((i * 7919) % 997) / 997, y = Double((i * 6151) % 991) / 991 * 0.6, r = 0.7 + Double(i % 5) * 0.22
        return Star(x: x, y: y, r: r, p: Double(i))
    }
    private struct Person { let x, s, p: Double; let phone: Bool; let front: Bool }
    private static let people: [Person] = (0..<30).map { (i: Int) -> Person in
        let j = Double((i * 37) % 11) / 11 - 0.5
        return Person(x: (Double(i) + 0.5) / 30 + j * 0.024, s: 0.84 + Double((i * 53) % 7) / 7 * 0.34, p: Double(i) * 1.3, phone: i % 6 == 3, front: i % 2 == 1)
    }
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: phase == .background)) { t in
            Canvas { g, s in paint(&g, s, t.date) }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { p in e.launch(p.x, size.height * (mode == .welcome ? 0.6 : 0.86), max(24, p.y), true); UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        .accessibilityHidden(true)
    }
    private func paint(_ g: inout GraphicsContext, _ s: CGSize, _ date: Date) {
        let dt: Double = e.dt(date), k: Double = date.timeIntervalSinceReferenceDate, w = Double(s.width), h = Double(s.height), welcome = mode == .welcome
        let base: Double = h * (welcome ? 0.6 : 0.87)
        let sky: [Color] = welcome ? [Color(hex: "#0A1130"), Color(hex: "#1A2C6B"), Color(hex: "#0E193B")] : [Color(hex: "#160A28"), Color(hex: "#3A1D66"), Color(hex: "#6E3570")]
        g.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(Gradient(colors: sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        for a in Self.stars { let o: Double = 0.2 + 0.3 * abs(sin(k * 0.7 + a.p)); g.fill(Path(CGRect(x: a.x * w, y: a.y * h, width: a.r, height: a.r)), with: .color(Color.email.opacity(o))) }
        e.next -= dt
        if e.next < 0, !(calm && e.n > 2) { shoot(w, h, base); e.n += 1 }
        e.draw(&g, dt, ground: welcome ? .infinity : base + 10)
        guard !welcome else { return }
        skyline(&g, w, h, base)
        arch(&g, CGPoint(x: w / 2, y: base), min(w * 0.36, h * 0.37), k, mode != .wait)
        g.fill(Path(CGRect(x: 0, y: base, width: w, height: h - base)), with: .linearGradient(Gradient(colors: [Color(hex: "#8A4A86"), Color(hex: "#3A1D4E")]), startPoint: CGPoint(x: 0, y: base), endPoint: CGPoint(x: 0, y: h)))
        crowd(&g, w, h, k)
    }
    private func shoot(_ w: Double, _ h: Double, _ base: Double) {
        switch mode {
        case .welcome: e.launch(Double.random(in: 0.1...0.9) * w, base, Double.random(in: 0.1...0.32) * h, e.n % 2 == 0); e.next = e.n < 5 ? 0.3 : Double.random(in: 0.7...1.7)
        case .fire: e.launch(Double.random(in: 0.08...0.92) * w, base, Double.random(in: 0.42...0.62) * h, Bool.random()); e.next = Double.random(in: 0.16...0.5)
        case .wait: e.launch(Double.random(in: 0.1...0.9) * w, base, Double.random(in: 0.45...0.62) * h, false); e.next = Double.random(in: 1.6...3)
        case .mapping: e.next = 1
        }
    }
    /// Immeubles haussmanniens de part et d'autre, fenêtres allumées.
    private func skyline(_ g: inout GraphicsContext, _ w: Double, _ h: Double, _ base: Double) {
        let bw: Double = w * 0.105, dark = Color(hex: "#120A20"), lit = Color(hex: "#FFC460").opacity(0.78), off = Color(hex: "#9682BE").opacity(0.16)
        for side in [-1.0, 1.0] { for i in 0..<6 {
            let n = Double(i), x: Double = w / 2 + side * (w * 0.235 + n * bw) - (side < 0 ? bw : 0), top: Double = base - h * (0.17 + n * 0.034) - Double((i * 7919) % 9)
            var p = Path(); p.move(to: CGPoint(x: x, y: h)); p.addLine(to: CGPoint(x: x, y: top)); p.addLine(to: CGPoint(x: x + bw * 0.13, y: top - h * 0.035)); p.addLine(to: CGPoint(x: x + bw * 0.87, y: top - h * 0.035)); p.addLine(to: CGPoint(x: x + bw, y: top)); p.addLine(to: CGPoint(x: x + bw, y: h)); p.closeSubpath()
            p.addRect(CGRect(x: x + bw * 0.2, y: top - h * 0.052, width: bw * 0.09, height: h * 0.02)); p.addRect(CGRect(x: x + bw * 0.68, y: top - h * 0.058, width: bw * 0.11, height: h * 0.03))
            g.fill(p, with: .color(dark))
            for r in 0..<5 { for k in 0..<3 {
                let on = (i * 31 + r * 17 + k * 7 + (side > 0 ? 5 : 0)) % 5 < 2
                let q = CGRect(x: x + bw * (0.17 + Double(k) * 0.27), y: top + h * (0.022 + Double(r) * 0.043), width: bw * 0.12, height: h * 0.024)
                g.fill(Path(q), with: .color(on ? lit : off))
            } }
        } }
    }
    private func archPath(_ o: CGPoint, _ s: Double) -> Path {
        let ox = Double(o.x), oy = Double(o.y), l: Double = ox - s / 2, top: Double = oy - s * 1.02, d: Double = s * 0.31, spring: Double = oy - s * 0.44
        let left: [[Double]] = [[0, 0.25], [-0.022, 0.25], [-0.022, 0.205], [0, 0.205], [0, 0.035], [-0.014, 0.035], [-0.014, 0]]
        var x = Path(); x.move(to: CGPoint(x: l, y: oy))
        for p in left { x.addLine(to: CGPoint(x: l + s * p[0], y: top + s * p[1])) }
        for p in left.reversed() { x.addLine(to: CGPoint(x: l + s - s * p[0], y: top + s * p[1])) }
        x.addLine(to: CGPoint(x: l + s, y: oy)); x.addLine(to: CGPoint(x: ox + d / 2, y: oy)); x.addLine(to: CGPoint(x: ox + d / 2, y: spring))
        x.addArc(center: CGPoint(x: ox, y: spring), radius: d / 2, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
        x.addLine(to: CGPoint(x: ox - d / 2, y: oy)); x.closeSubpath(); return x
    }
    private func arch(_ g: inout GraphicsContext, _ o: CGPoint, _ s: Double, _ t: Double, _ on: Bool) {
        let path = archPath(o, s), cx = Double(o.x), by = Double(o.y), l: Double = cx - s / 2, hh: Double = s * 1.02, top: Double = by - hh, d: Double = s * 0.31, dark = Color(hex: "#120A20")
        let glow: Color = on ? Color(hex: "#8A5BFF").opacity(0.55) : Color(hex: "#FFC46E").opacity(0.3), mid = CGPoint(x: cx, y: by - s * 0.4)
        g.fill(Path(CGRect(x: cx - s * 1.3, y: by - s * 1.7, width: s * 2.6, height: s * 1.7)), with: .radialGradient(Gradient(colors: [glow, glow.opacity(0)]), center: mid, startRadius: s * 0.2, endRadius: s * 1.25))
        if on {
            g.fill(path, with: .color(Color(hex: "#2B1D4A"))); var m = g; m.clip(to: path); mapping(&m, CGPoint(x: cx, y: by - s * 0.44), s, l, top, hh, t)
        } else { g.fill(path, with: .linearGradient(Gradient(colors: [Color(hex: "#9B7A5C"), Color(hex: "#E9C79A")]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: by))) }
        let ink: GraphicsContext.Shading = .color(dark.opacity(0.4))
        g.fill(Path(CGRect(x: l, y: top + s * 0.25, width: s, height: s * 0.012)), with: ink); g.fill(Path(CGRect(x: l, y: top + s * 0.19, width: s, height: s * 0.01)), with: ink)
        for q in [l + s * 0.055, cx + d / 2 + s * 0.055] { g.stroke(Path(CGRect(x: q, y: by - s * 0.6, width: s * 0.235, height: s * 0.15)), with: ink, lineWidth: s * 0.012); g.stroke(Path(CGRect(x: q, y: by - s * 0.4, width: s * 0.235, height: s * 0.3)), with: ink, lineWidth: s * 0.012) }
    }
    private func mapping(_ m: inout GraphicsContext, _ mid: CGPoint, _ s: Double, _ l: Double, _ top: Double, _ hh: Double, _ t: Double) {
        let c = FireEngine.colors, u: Double = t / 3.6, ph: Int = Int(u) % 5, k: Double = u.truncatingRemainder(dividingBy: 1), mx = Double(mid.x), my = Double(mid.y)
        switch ph {
        case 0:
            for i in 0..<16 { let f: Double = (Double(i) / 16 + k).truncatingRemainder(dividingBy: 1); m.fill(Path(CGRect(x: l - 9, y: top + f * hh, width: s + 18, height: hh / 24)), with: .color(c[i % 6])) }
        case 1:
            for i in 0..<10 { let f: Double = (Double(i) / 9 + k * 0.11).truncatingRemainder(dividingBy: 1), r: Double = f * s * 0.95; m.stroke(Path(ellipseIn: CGRect(x: mx - r, y: my - r, width: r * 2, height: r * 2)), with: .color(c[(i + Int(t * 2)) % 6]), lineWidth: s * 0.04) }
        case 2:
            let a: Double = (s + 12) / 9, b: Double = hh / 9
            for i in 0..<9 { for j in 0..<9 { let o: Double = 0.25 + 0.75 * abs(sin(t * 2.4 + Double(i) * 0.8 + Double(j))), n: Int = (i * 3 + j * 2 + Int(t * 4)) % 6; m.fill(Path(CGRect(x: l - 6 + Double(i) * a, y: top + Double(j) * b, width: a - 1.5, height: b - 1.5)), with: .color(c[n].opacity(o))) } }
        case 3:
            m.fill(Path(CGRect(x: l - 9, y: top, width: s + 18, height: hh)), with: .color(Color.cobalt)); m.draw(Text("2027").font(.fixedDisplay(s * 0.4)).foregroundStyle(Color.email), at: CGPoint(x: mx, y: top + s * 0.24))
        default:
            for i in 0..<26 { let a: Double = Double(i) / 26 * 2 * Double.pi + t * 0.6, e = CGPoint(x: mx + cos(a) * s, y: my + sin(a) * s); m.stroke(Path { $0.move(to: mid); $0.addLine(to: e) }, with: .color(c[i % 6]), lineWidth: s * 0.034) }
        }
    }
    /// La foule, de dos, quelques téléphones levés.
    private func crowd(_ g: inout GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        let u: Double = max(12, w * 0.038)
        for front in [false, true] {
            let ink = Color(hex: front ? "#07040D" : "#100919")
            for q in Self.people where q.front == front {
                let r: Double = u * q.s * (front ? 1 : 0.84), bob: Double = calm ? 0 : sin(t * 1.6 + q.p) * 1.5, x: Double = q.x * w, y: Double = h - (front ? u * 0.95 : u * 1.9) + bob
                g.fill(Path(ellipseIn: CGRect(x: x - r * 0.62, y: y - r * 0.62, width: r * 1.24, height: r * 1.24)), with: .color(ink))
                g.fill(Path(roundedRect: CGRect(x: x - r * 1.1, y: y + r * 0.62, width: r * 2.2, height: h), cornerRadius: r * 0.9), with: .color(ink))
                if q.phone {
                    g.stroke(Path { $0.move(to: CGPoint(x: x + r * 0.8, y: y + r * 1.1)); $0.addLine(to: CGPoint(x: x + r * 1.05, y: y - r * 1.05)) }, with: .color(ink), style: StrokeStyle(lineWidth: r * 0.42, lineCap: .round))
                    g.fill(Path(roundedRect: CGRect(x: x + r * 0.62, y: y - r * 2.35, width: r * 0.86, height: r * 1.4), cornerRadius: 3), with: .color(ink))
                    g.fill(Path(roundedRect: CGRect(x: x + r * 0.72, y: y - r * 2.22, width: r * 0.66, height: r * 1.14), cornerRadius: 2), with: .color(Color(hex: "#BEAAFF").opacity(0.85)))
                }
            }
        }
    }
}

/// Lanternes de papier sur deux plans, lumières floues : la scène de tout le dîner.
struct DinnerView: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    private struct Lamp { let x, y, r, p: Double; let near: Bool }
    private static let lamps: [Lamp] = [Lamp(x: 0.06, y: 0.60, r: 15, p: 0, near: false), Lamp(x: 0.27, y: 0.50, r: 17, p: 1, near: false), Lamp(x: 0.55, y: 0.57, r: 15, p: 2.2, near: false), Lamp(x: 0.79, y: 0.48, r: 17, p: 3, near: false), Lamp(x: 0.95, y: 0.62, r: 15, p: 4, near: false),
        Lamp(x: 0.17, y: 0.56, r: 27, p: 0.7, near: true), Lamp(x: 0.43, y: 0.47, r: 24, p: 2.7, near: true), Lamp(x: 0.69, y: 0.60, r: 28, p: 4.4, near: true), Lamp(x: 0.90, y: 0.52, r: 25, p: 5.2, near: true)]
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 40, paused: phase == .background)) { tl in
            Canvas { g, s in
                let t: Double = calm ? 0 : tl.date.timeIntervalSinceReferenceDate, w = Double(s.width), h = Double(s.height)
                g.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(Gradient(colors: [Color(hex: "#24040A"), Color(hex: "#5E1012")]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
                for i in 0..<26 { spark(&g, i, w, h, t) }
                for l in Self.lamps { lamp(g, l, w, h, t) }
            }
        }
        .accessibilityHidden(true)
    }
    private func spark(_ g: inout GraphicsContext, _ i: Int, _ w: Double, _ h: Double, _ t: Double) {
        let a: Double = Double((i * 7919) % 997) / 997, b: Double = Double((i * 6151) % 991) / 991, v: Double = 0.008 + a * 0.02, r: Double = 3 + Double((i * 53) % 13), ph: Double = Double(i) * 1.7
        let f: Double = (b - t * v).truncatingRemainder(dividingBy: 1.16), y: Double = (f < 0 ? f + 1.16 : f) - 0.08, x: Double = a + sin(t * 0.15 + ph) * 0.02, o: Double = 0.10 + 0.08 * sin(t * 0.8 + ph)
        g.fill(Path(ellipseIn: CGRect(x: x * w - r, y: y * h - r, width: r * 2, height: r * 2)), with: .color(Color(hex: "#FFB050").opacity(max(0, o))))
    }
    private func lamp(_ base: GraphicsContext, _ d: Lamp, _ w: Double, _ h: Double, _ t: Double) {
        var q = base; let u: Double = min(1.7, max(0.8, w / 390)), r: Double = d.r * u, swing: Double = sin(t * (d.near ? 0.8 : 0.6) + d.p) * (d.near ? 0.055 : 0.035), gold = Color(hex: "#E9B44C")
        q.opacity = d.near ? 1 : 0.5; q.translateBy(x: d.x * w, y: -10); q.rotate(by: .radians(swing))
        q.stroke(Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 0, y: d.y * h)) }, with: .color(gold.opacity(0.55)), lineWidth: 1.3)
        q.translateBy(x: 0, y: d.y * h)
        let c = CGPoint(x: 0, y: r * 0.84), k: Double = r * 3.2, halo = Color(hex: "#FF6E32")
        q.fill(Path(ellipseIn: CGRect(x: -k, y: r * 0.84 - k, width: k * 2, height: k * 2)), with: .radialGradient(Gradient(colors: [halo.opacity(0.5), halo.opacity(0)]), center: c, startRadius: r * 0.1, endRadius: k))
        let body = Gradient(stops: [.init(color: Color(hex: "#FFC26B"), location: 0), .init(color: Color(hex: "#F2452F"), location: 0.42), .init(color: Color(hex: "#A81611"), location: 1)])
        q.fill(Path(ellipseIn: CGRect(x: -r, y: 0, width: r * 2, height: r * 1.68)), with: .radialGradient(body, center: CGPoint(x: 0, y: r), startRadius: r * 0.1, endRadius: r * 1.05))
        if d.near { for z in [0.22, 0.52, 0.8] { q.stroke(Path(ellipseIn: CGRect(x: -r * z, y: 0, width: r * 2 * z, height: r * 1.68)), with: .color(Color(hex: "#6E0808").opacity(0.55)), lineWidth: max(1, r * 0.035)) } }
        for y in [-r * 0.06, r * 1.62] { q.fill(Path(roundedRect: CGRect(x: -r * 0.4, y: y, width: r * 0.8, height: r * 0.17), cornerRadius: 3), with: .color(gold)) }
        for z in [-0.24, -0.08, 0.08, 0.24] { q.stroke(Path { $0.move(to: CGPoint(x: z * r, y: r * 1.77)); $0.addQuadCurve(to: CGPoint(x: z * r * 1.1, y: r * 2.44), control: CGPoint(x: z * r * 1.2, y: r * 2.12)) }, with: .color(gold), style: StrokeStyle(lineWidth: max(1.2, r * 0.05), lineCap: .round)) }
    }
}
