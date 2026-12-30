import SwiftUI

/// Moteur de particules : gravité, frottement, traînées. Dessiné en Canvas, coupé quand l'app n'est pas visible.
final class FireEngine {
    struct P { var x, y, vx, vy, l, m, w, g: Double; var c: Color; var tw: Bool }
    struct R { var x, y0, ty, k, v: Double; var c: Color; var big: Bool }
    static let colors: [Color] = [.or, .lanterne, .menthe, .craie, Color(hex: "#7CC7FF"), Color(hex: "#FFE3A6")]
    var ps: [P] = [], rs: [R] = [], next = 0.15, last: Date?, n = 0
    func launch(_ x: Double, _ y0: Double, _ y: Double, _ big: Bool) { if rs.count < 9 { rs.append(R(x: x, y0: y0, ty: y, k: 0, v: .random(in: 0.92...1.1), c: Self.colors.randomElement()!, big: big)) } }
    private func burst(_ r: R) {
        guard ps.count < 640 else { return }
        let t = Double.random(in: 0...1), n = r.big ? 84 : 54, v0 = r.big ? 210.0 : 150
        for i in 0..<n {
            let a: Double = Double(i) / Double(n) * 2 * Double.pi + Double.random(in: -0.03...0.03), s: Double
            if t < 0.35 { s = i % 2 == 0 ? v0 : v0 * 0.62 } else if t < 0.6 { s = v0 * Double.random(in: 0.82...1) } else { s = v0 * Double.random(in: 0...1).squareRoot() }
            let life: Double = Double.random(in: 1.1...(t > 0.8 ? 2.5 : 1.8)), c: Color = t < 0.35 && i % 2 == 1 ? Color.craie : r.c
            ps.append(P(x: r.x, y: r.ty, vx: cos(a) * s, vy: sin(a) * s, l: 0, m: life, w: r.big ? 2.5 : 1.9, g: t > 0.8 ? 95 : 62, c: c, tw: t > 0.6))
        }
    }
    func dt(_ d: Date) -> Double { let x = last.map { min(0.05, max(0, d.timeIntervalSince($0))) } ?? 0.016; last = d; return x }
    func draw(_ g: inout GraphicsContext, _ dt: Double, ground: Double = .infinity) {
        g.blendMode = .plusLighter
        for i in rs.indices.reversed() {
            rs[i].k += dt * rs[i].v / 0.95; let r = rs[i], e = 1 - pow(1 - min(1, r.k), 2.2), y = r.y0 + (r.ty - r.y0) * e
            g.stroke(Path { $0.move(to: CGPoint(x: r.x, y: y + 16 * (1 - e) + 3)); $0.addLine(to: CGPoint(x: r.x, y: y)) }, with: .color(Color(hex: "#FFE3A6").opacity(0.85)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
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

struct FireworksView: View {
    enum Mode { case welcome, wait, mapping, fire }
    var mode: Mode
    @State private var e = FireEngine()
    @State private var size = CGSize.zero
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    private struct Star { let x, y, r, p: Double }
    private static let stars: [Star] = (0..<46).map { (i: Int) -> Star in
        let x = Double((i * 7919) % 997) / 997, y = Double((i * 6151) % 991) / 991 * 0.7, r = 0.6 + Double(i % 5) * 0.2
        return Star(x: x, y: y, r: r, p: Double(i))
    }
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: phase == .background)) { t in
            Canvas { g, s in paint(&g, s, t.date) }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .onTapGesture(coordinateSpace: .local) { p in e.launch(p.x, size.height * (mode == .welcome ? 0.62 : 0.86), max(24, p.y), true); UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        .accessibilityHidden(true)
    }
    private func paint(_ g: inout GraphicsContext, _ s: CGSize, _ date: Date) {
        let dt: Double = e.dt(date), k: Double = date.timeIntervalSinceReferenceDate, w = Double(s.width), h = Double(s.height), welcome = mode == .welcome
        let base: Double = h * (welcome ? 0.62 : 0.86)
        if !welcome {
            for a in Self.stars { let o: Double = 0.25 + 0.35 * abs(sin(k * 0.7 + a.p)); g.fill(Path(CGRect(x: a.x * w, y: a.y * h, width: a.r, height: a.r)), with: .color(Color.craie.opacity(o))) }
            skyline(&g, s, base)
        }
        e.next -= dt
        if e.next < 0, !(calm && e.n > 2) { shoot(w, h, base); e.n += 1 }
        e.draw(&g, dt, ground: welcome ? .infinity : base + 10)
        if !welcome {
            arch(&g, CGPoint(x: w / 2, y: base + 3), min(w * 0.27, h * 0.42), k, mode != .wait)
            g.fill(Path(CGRect(x: 0, y: base + 2, width: w, height: h)), with: .color(Color(hex: "#081D29")))
        }
    }
    private func shoot(_ w: Double, _ h: Double, _ base: Double) {
        switch mode {
        case .welcome: e.launch(Double.random(in: 0.14...0.86) * w, base, Double.random(in: 0.12...0.36) * h, e.n % 2 == 0); e.next = e.n < 5 ? 0.32 : Double.random(in: 0.8...1.9)
        case .fire: e.launch(Double.random(in: 0.1...0.9) * w, base, Double.random(in: 0.12...0.46) * h, Bool.random()); e.next = Double.random(in: 0.16...0.55)
        case .wait: e.launch(Double.random(in: 0.1...0.9) * w, base, Double.random(in: 0.2...0.46) * h, false); e.next = Double.random(in: 1.6...3)
        case .mapping: e.next = 1
        }
    }
    private func skyline(_ g: inout GraphicsContext, _ s: CGSize, _ base: Double) {
        var p = Path(); p.move(to: CGPoint(x: 0, y: s.height)); let n = 15
        for i in 0..<n {
            let a = Double(i) / Double(n) * s.width, b = Double(i + 1) / Double(n) * s.width, y = base + 4 - Double((i * 7919) % 13)
            if abs((a + b) / 2 - s.width / 2) < s.width * 0.17 { p.addLine(to: CGPoint(x: a, y: base + 12)); p.addLine(to: CGPoint(x: b, y: base + 12)) }
            else { p.addLine(to: CGPoint(x: a, y: y)); p.addLine(to: CGPoint(x: a + (b - a) * 0.12, y: y - 7)); p.addLine(to: CGPoint(x: b - (b - a) * 0.12, y: y - 7)); p.addLine(to: CGPoint(x: b, y: y)) }
        }
        p.addLine(to: CGPoint(x: s.width, y: s.height)); p.closeSubpath(); g.fill(p, with: .color(Color(hex: "#081D29")))
    }
    private func archPath(_ o: CGPoint, _ s: Double) -> Path {
        let ox = Double(o.x), oy = Double(o.y), l: Double = ox - s / 2, top: Double = oy - s * 1.06, d: Double = s * 0.3
        var x = Path(); x.move(to: CGPoint(x: l, y: oy))
        let left: [[Double]] = [[0, 0.12], [-0.03, 0.12], [-0.03, 0.05], [0.03, 0.05], [0.03, 0]], right: [[Double]] = [[-0.03, 0], [-0.03, 0.05], [0.03, 0.05], [0.03, 0.12], [0, 0.12]]
        for p in left { x.addLine(to: CGPoint(x: l + s * p[0], y: top + s * p[1])) }
        for p in right { x.addLine(to: CGPoint(x: l + s + s * p[0], y: top + s * p[1])) }
        x.addLine(to: CGPoint(x: l + s, y: oy)); x.addLine(to: CGPoint(x: ox + d / 2, y: oy)); x.addLine(to: CGPoint(x: ox + d / 2, y: oy - s * 0.46))
        x.addArc(center: CGPoint(x: ox, y: oy - s * 0.46), radius: d / 2, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
        x.addLine(to: CGPoint(x: ox - d / 2, y: oy)); x.closeSubpath(); return x
    }
    private func arch(_ g: inout GraphicsContext, _ o: CGPoint, _ s: Double, _ t: Double, _ on: Bool) {
        let path = archPath(o, s), l: Double = Double(o.x) - s / 2, hh: Double = s * 1.06, top: Double = Double(o.y) - hh
        g.fill(path, with: .color(on ? Color.carte2 : Color.trait))
        if on { var m = g; m.clip(to: path); mapping(&m, CGPoint(x: Double(o.x), y: Double(o.y) - s * 0.46), s, l, top, hh, t) }
        let y: Double = top + s * 0.24
        g.stroke(Path { $0.move(to: CGPoint(x: l, y: y)); $0.addLine(to: CGPoint(x: l + s, y: y)) }, with: .color(Color.nuit.opacity(0.55)), lineWidth: max(1, s * 0.013))
    }
    private func mapping(_ m: inout GraphicsContext, _ mid: CGPoint, _ s: Double, _ l: Double, _ top: Double, _ hh: Double, _ t: Double) {
        let c = FireEngine.colors, u: Double = t / 3.6, ph: Int = Int(u) % 5, k: Double = u.truncatingRemainder(dividingBy: 1), mx = Double(mid.x), my = Double(mid.y)
        switch ph {
        case 0:
            for i in 0..<16 { let f: Double = (Double(i) / 16 + k).truncatingRemainder(dividingBy: 1); m.fill(Path(CGRect(x: l - 9, y: top + f * hh, width: s + 18, height: hh / 26)), with: .color(c[i % 5])) }
        case 1:
            for i in 0..<10 { let f: Double = (Double(i) / 9 + k * 0.11).truncatingRemainder(dividingBy: 1), r: Double = f * s * 0.95; m.stroke(Path(ellipseIn: CGRect(x: mx - r, y: my - r, width: r * 2, height: r * 2)), with: .color(c[(i + Int(t * 2)) % 5]), lineWidth: s * 0.035) }
        case 2:
            let a: Double = (s + 12) / 9, b: Double = hh / 9
            for i in 0..<9 { for j in 0..<9 { let o: Double = 0.25 + 0.75 * abs(sin(t * 2.4 + Double(i) * 0.8 + Double(j))), n: Int = (i * 3 + j * 2 + Int(t * 4)) % 6; m.fill(Path(CGRect(x: l - 6 + Double(i) * a, y: top + Double(j) * b, width: a - 1.5, height: b - 1.5)), with: .color(c[n].opacity(o))) } }
        case 3:
            m.fill(Path(CGRect(x: l - 9, y: top, width: s + 18, height: hh)), with: .color(Color.or)); m.draw(Text("2027").font(.fixedDisplay(s * 0.23)).foregroundStyle(Color.nuit), at: CGPoint(x: mx, y: top + s * 0.29))
        default:
            for i in 0..<26 { let a: Double = Double(i) / 26 * 2 * Double.pi + t * 0.6, e = CGPoint(x: mx + cos(a) * s, y: my + sin(a) * s); m.stroke(Path { $0.move(to: mid); $0.addLine(to: e) }, with: .color(c[i % 5]), lineWidth: s * 0.03) }
        }
    }
}

/// Lanternes qui se balancent et bol fumant, pendant tout le dîner.
struct DinnerView: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    private let lanterns: [(Double, Double, Double, Double)] = [(0.10, 0.11, 25, 0), (0.33, 0.03, 19, 1.3), (0.66, 0.05, 21, 2.1), (0.90, 0.13, 26, 3.4)]
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 40, paused: phase == .background)) { tl in
            Canvas { g, s in
                let t = tl.date.timeIntervalSinceReferenceDate, w = Double(s.width), h = Double(s.height)
                for l in lanterns { lantern(g, l, w, h, t) }
                bowl(&g, w / 2, h * 0.94, min(74, w * 0.19), h, t)
            }
        }
        .accessibilityHidden(true)
    }
    private func lantern(_ base: GraphicsContext, _ d: (Double, Double, Double, Double), _ w: Double, _ h: Double, _ t: Double) {
        var q = base; let l: Double = d.1 * h, r: Double = d.2, swing: Double = calm ? 0 : sin(t * 0.9 + d.3) * 0.075, red = Color.lanterne, gold = Color.or
        q.translateBy(x: d.0 * w, y: -6); q.rotate(by: .radians(swing))
        q.stroke(Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 0, y: l)) }, with: .color(Color.trait), lineWidth: 1.5)
        let c = CGPoint(x: 0, y: l + r), halo = Gradient(colors: [red.opacity(0.34), red.opacity(0)]), k: Double = r * 3.1
        q.fill(Path(ellipseIn: CGRect(x: -k, y: l + r - k, width: k * 2, height: k * 2)), with: .radialGradient(halo, center: c, startRadius: r * 0.3, endRadius: k))
        let top: Double = l + r * 0.16, high: Double = r * 1.68
        q.fill(Path(ellipseIn: CGRect(x: -r, y: top, width: r * 2, height: high)), with: .color(red))
        for z in [0.33, 0.7] { q.stroke(Path(ellipseIn: CGRect(x: -r * z, y: top, width: r * 2 * z, height: high)), with: .color(Color(hex: "#C63F2D")), lineWidth: 1.4) }
        for y in [l + r * 0.10, l + r * 1.76] { q.fill(Path(CGRect(x: -r * 0.42, y: y, width: r * 0.84, height: 5)), with: .color(gold)) }
        let f: Double = l + r * 1.8
        for z in [-4.0, 0, 4] { q.stroke(Path { $0.move(to: CGPoint(x: z, y: f)); $0.addLine(to: CGPoint(x: z * 1.3, y: f + 13)) }, with: .color(gold), lineWidth: 2) }
    }
    private func bowl(_ g: inout GraphicsContext, _ cx: Double, _ by: Double, _ R: Double, _ h: Double, _ t: Double) {
        let rim: Double = by - R * 0.66
        for i in 0..<5 {                                                 // vapeur
            let x0: Double = cx + Double(i - 2) * 13, ph: Double = Double(i) * 1.7
            var p = Path()
            for j in 0...18 { let k: Double = Double(j) / 18, x: Double = x0 + sin(k * 5.2 - t * 1.7 + ph) * 9 * k, y: Double = by - R * 0.74 - k * h * 0.3; if j == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) } }
            let o: Double = 0.13 + 0.10 * sin(t * 1.3 + ph)
            g.stroke(p, with: .color(Color.craie.opacity(o)), style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
        }
        let sticks: [[Double]] = [[0.15, 0.7, 1.5, 1.34], [0.36, 0.64, 1.66, 1.16]]
        for a in sticks { g.stroke(Path { $0.move(to: CGPoint(x: cx + R * a[0], y: by - R * a[1])); $0.addLine(to: CGPoint(x: cx + R * a[2], y: by - R * a[3])) }, with: .color(Color(hex: "#D9A05B")), style: StrokeStyle(lineWidth: 5, lineCap: .round)) }
        g.fill(Path(ellipseIn: CGRect(x: cx - R * 0.93, y: by - R * 0.86, width: R * 1.86, height: R * 0.4)), with: .color(Color.or))
        for i in -3...3 { let c = CGPoint(x: cx + Double(i) * R * 0.22, y: rim); g.stroke(Path { $0.addArc(center: c, radius: R * 0.13, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false) }, with: .color(Color(hex: "#E8A93F")), lineWidth: 3) }
        let peas: [[Double]] = [[-0.5, -0.02], [0.42, 0.05], [0.02, -0.08]]
        for a in peas { g.fill(Path(ellipseIn: CGRect(x: cx + a[0] * R - 3.6, y: rim + a[1] * R - 3.6, width: 7.2, height: 7.2)), with: .color(Color.menthe)) }
        var b = Path(); let low = CGPoint(x: cx, y: by + R * 0.12)
        b.move(to: CGPoint(x: cx - R, y: rim))
        b.addCurve(to: low, control1: CGPoint(x: cx - R * 0.92, y: by + R * 0.02), control2: CGPoint(x: cx - R * 0.5, y: by + R * 0.12))
        b.addCurve(to: CGPoint(x: cx + R, y: rim), control1: CGPoint(x: cx + R * 0.5, y: by + R * 0.12), control2: CGPoint(x: cx + R * 0.92, y: by + R * 0.02))
        b.addQuadCurve(to: CGPoint(x: cx - R, y: rim), control: CGPoint(x: cx, y: rim + R * 0.44)); b.closeSubpath()
        g.fill(b, with: .color(Color.craie))
        g.stroke(Path { $0.move(to: CGPoint(x: cx - R * 0.84, y: by - R * 0.26)); $0.addQuadCurve(to: CGPoint(x: cx + R * 0.84, y: by - R * 0.26), control: CGPoint(x: cx, y: by - R * 0.02)) }, with: .color(Color.lanterne), lineWidth: 5)
    }
}
