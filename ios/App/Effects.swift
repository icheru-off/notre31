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
            let a = Double(i) / Double(n) * 2 * .pi + .random(in: -0.03...0.03), s = t < 0.35 ? v0 * (i % 2 == 0 ? 1 : 0.62) : t < 0.6 ? v0 * .random(in: 0.82...1) : v0 * Double.random(in: 0...1).squareRoot()
            ps.append(P(x: r.x, y: r.ty, vx: cos(a) * s, vy: sin(a) * s, l: 0, m: .random(in: 1.1...(t > 0.8 ? 2.5 : 1.8)), w: r.big ? 2.5 : 1.9, g: t > 0.8 ? 95 : 62, c: t < 0.35 && i % 2 == 1 ? .craie : r.c, tw: t > 0.6))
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
            let k = 1 - p.l / p.m, o = p.tw && k < 0.5 ? k * (Bool.random() ? 0.3 : 1.6) : k
            g.stroke(Path { $0.move(to: CGPoint(x: ox - p.vx * 0.035, y: oy - p.vy * 0.035)); $0.addLine(to: CGPoint(x: p.x, y: p.y)) }, with: .color(p.c.opacity(min(1, o))), style: StrokeStyle(lineWidth: p.w * (0.45 + k * 0.6), lineCap: .round))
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
    private static let stars = (0..<46).map { i in (Double((i * 7919) % 997) / 997, Double((i * 6151) % 991) / 991 * 0.7, 0.6 + Double(i % 5) * 0.2, Double(i)) }
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: phase == .background)) { t in
            Canvas { g, s in
                let dt = e.dt(t.date), k = t.date.timeIntervalSinceReferenceDate, base = mode == .welcome ? s.height * 0.62 : s.height * 0.86
                if mode != .welcome { for a in Self.stars { g.fill(Path(CGRect(x: a.0 * s.width, y: a.1 * s.height, width: a.2, height: a.2)), with: .color(.craie.opacity(0.25 + 0.35 * abs(sin(k * 0.7 + a.3))))) }; skyline(&g, s, base) }
                e.next -= dt
                if e.next < 0, !(calm && e.n > 2) {
                    switch mode {
                    case .welcome: e.launch(.random(in: 0.14...0.86) * s.width, base, .random(in: 0.12...0.36) * s.height, e.n % 2 == 0); e.next = e.n < 5 ? 0.32 : .random(in: 0.8...1.9)
                    case .fire: e.launch(.random(in: 0.1...0.9) * s.width, base, .random(in: 0.12...0.46) * s.height, Bool.random()); e.next = .random(in: 0.16...0.55)
                    case .wait: e.launch(.random(in: 0.1...0.9) * s.width, base, .random(in: 0.2...0.46) * s.height, false); e.next = .random(in: 1.6...3)
                    case .mapping: e.next = 1
                    }
                    e.n += 1
                }
                e.draw(&g, dt, ground: mode == .welcome ? .infinity : base + 10)
                if mode != .welcome { arch(&g, CGPoint(x: s.width / 2, y: base + 3), min(s.width * 0.27, s.height * 0.42), k, mode != .wait); g.fill(Path(CGRect(x: 0, y: base + 2, width: s.width, height: s.height)), with: .color(Color(hex: "#081D29"))) }
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .onTapGesture(coordinateSpace: .local) { p in e.launch(p.x, size.height * (mode == .welcome ? 0.62 : 0.86), max(24, p.y), true); UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        .accessibilityHidden(true)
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
    private func arch(_ g: inout GraphicsContext, _ o: CGPoint, _ s: Double, _ t: Double, _ on: Bool) {
        let hh = s * 1.06, l = o.x - s / 2, top = o.y - hh, d = s * 0.3, c = FireEngine.colors
        let path = Path { x in
            x.move(to: CGPoint(x: l, y: o.y)); for (a, b) in [(0.0, 0.12), (-0.03, 0.12), (-0.03, 0.05), (0.03, 0.05), (0.03, 0.0)] { x.addLine(to: CGPoint(x: l + s * a, y: top + s * b)) }
            for (a, b) in [(-0.03, 0.0), (-0.03, 0.05), (0.03, 0.05), (0.03, 0.12), (0.0, 0.12)] { x.addLine(to: CGPoint(x: l + s + s * a, y: top + s * b)) }
            x.addLine(to: CGPoint(x: l + s, y: o.y)); x.addLine(to: CGPoint(x: o.x + d / 2, y: o.y)); x.addLine(to: CGPoint(x: o.x + d / 2, y: o.y - s * 0.46))
            x.addArc(center: CGPoint(x: o.x, y: o.y - s * 0.46), radius: d / 2, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true); x.addLine(to: CGPoint(x: o.x - d / 2, y: o.y)); x.closeSubpath()
        }
        g.fill(path, with: .color(on ? .carte2 : .trait))
        if on {
            var m = g; m.clip(to: path); let ph = Int(t / 3.6) % 5, k = (t / 3.6).truncatingRemainder(dividingBy: 1), mid = CGPoint(x: o.x, y: o.y - s * 0.46)
            switch ph {
            case 0: for i in 0..<16 { let y = top + (Double(i) / 16 + k).truncatingRemainder(dividingBy: 1) * hh; m.fill(Path(CGRect(x: l - 9, y: y, width: s + 18, height: hh / 26)), with: .color(c[i % 5])) }
            case 1: for i in 0..<10 { let r = (Double(i) / 9 + k * 0.11).truncatingRemainder(dividingBy: 1) * s * 0.95; m.stroke(Path(ellipseIn: CGRect(x: mid.x - r, y: mid.y - r, width: r * 2, height: r * 2)), with: .color(c[(i + Int(t * 2)) % 5]), lineWidth: s * 0.035) }
            case 2: for i in 0..<9 { for j in 0..<9 { m.fill(Path(CGRect(x: l - 6 + Double(i) * (s + 12) / 9, y: top + Double(j) * hh / 9, width: (s + 12) / 9 - 1.5, height: hh / 9 - 1.5)), with: .color(c[(i * 3 + j * 2 + Int(t * 4)) % 6].opacity(0.25 + 0.75 * abs(sin(t * 2.4 + Double(i) * 0.8 + Double(j)))))) } }
            case 3: m.fill(Path(CGRect(x: l - 9, y: top, width: s + 18, height: hh)), with: .color(.or)); m.draw(Text("2027").font(.fixedDisplay(s * 0.23)).foregroundStyle(Color.nuit), at: CGPoint(x: o.x, y: top + s * 0.29))
            default: for i in 0..<26 { let a = Double(i) / 26 * 2 * .pi + t * 0.6; m.stroke(Path { $0.move(to: mid); $0.addLine(to: CGPoint(x: mid.x + cos(a) * s, y: mid.y + sin(a) * s)) }, with: .color(c[i % 5]), lineWidth: s * 0.03) }
            }
        }
        g.stroke(Path { $0.move(to: CGPoint(x: l, y: top + s * 0.24)); $0.addLine(to: CGPoint(x: l + s, y: top + s * 0.24)) }, with: .color(.nuit.opacity(0.55)), lineWidth: max(1, s * 0.013))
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
                let t = tl.date.timeIntervalSinceReferenceDate, cx = s.width / 2, by = s.height * 0.94, red = Color.lanterne, gold = Color.or
                for (fx, fy, r, p) in lanterns {
                    var q = g; let l = fy * s.height; q.translateBy(x: fx * s.width, y: -6); q.rotate(by: .radians(calm ? 0 : sin(t * 0.9 + p) * 0.075))
                    q.stroke(Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 0, y: l)) }, with: .color(.trait), lineWidth: 1.5)
                    q.fill(Path(ellipseIn: CGRect(x: -r * 3.1, y: l + r - r * 3.1, width: r * 6.2, height: r * 6.2)), with: .radialGradient(Gradient(colors: [red.opacity(0.34), red.opacity(0)]), center: CGPoint(x: 0, y: l + r), startRadius: r * 0.3, endRadius: r * 3.1))
                    q.fill(Path(ellipseIn: CGRect(x: -r, y: l + r * 0.16, width: r * 2, height: r * 1.68)), with: .color(red))
                    for k in [0.33, 0.7] { q.stroke(Path(ellipseIn: CGRect(x: -r * k, y: l + r * 0.16, width: r * 2 * k, height: r * 1.68)), with: .color(Color(hex: "#C63F2D")), lineWidth: 1.4) }
                    q.fill(Path(CGRect(x: -r * 0.42, y: l + r * 0.10, width: r * 0.84, height: 5)), with: .color(gold)); q.fill(Path(CGRect(x: -r * 0.42, y: l + r * 1.76, width: r * 0.84, height: 5)), with: .color(gold))
                    for k in [-4.0, 0, 4] { q.stroke(Path { $0.move(to: CGPoint(x: k, y: l + r * 1.8)); $0.addLine(to: CGPoint(x: k * 1.3, y: l + r * 1.8 + 13)) }, with: .color(gold), lineWidth: 2) }
                }
                let R = min(74, s.width * 0.19)
                for i in 0..<5 {
                    let x0 = Double(i - 2) * 13, ph = Double(i) * 1.7
                    let w = Path { pa in for j in 0...18 { let k = Double(j) / 18, pt = CGPoint(x: cx + x0 + sin(k * 5.2 - t * 1.7 + ph) * 9 * k, y: by - R * 0.74 - k * s.height * 0.3); if j == 0 { pa.move(to: pt) } else { pa.addLine(to: pt) } } }
                    g.stroke(w, with: .color(.craie.opacity(0.13 + 0.10 * sin(t * 1.3 + ph))), style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
                }
                for (a, b, c, d) in [(0.15, 0.7, 1.5, 1.34), (0.36, 0.64, 1.66, 1.16)] { g.stroke(Path { $0.move(to: CGPoint(x: cx + R * a, y: by - R * b)); $0.addLine(to: CGPoint(x: cx + R * c, y: by - R * d)) }, with: .color(Color(hex: "#D9A05B")), style: StrokeStyle(lineWidth: 5, lineCap: .round)) }
                g.fill(Path(ellipseIn: CGRect(x: cx - R * 0.93, y: by - R * 0.86, width: R * 1.86, height: R * 0.4)), with: .color(gold))
                for i in -3...3 { g.stroke(Path { $0.addArc(center: CGPoint(x: cx + Double(i) * R * 0.22, y: by - R * 0.66), radius: R * 0.13, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false) }, with: .color(Color(hex: "#E8A93F")), lineWidth: 3) }
                for (a, b) in [(-0.5, -0.02), (0.42, 0.05), (0.02, -0.08)] { g.fill(Path(ellipseIn: CGRect(x: cx + a * R - 3.6, y: by - R * 0.66 + b * R - 3.6, width: 7.2, height: 7.2)), with: .color(.menthe)) }
                let y = by - R * 0.66
                g.fill(Path { b in b.move(to: CGPoint(x: cx - R, y: y)); b.addCurve(to: CGPoint(x: cx, y: by + R * 0.12), control1: CGPoint(x: cx - R * 0.92, y: by + R * 0.02), control2: CGPoint(x: cx - R * 0.5, y: by + R * 0.12)); b.addCurve(to: CGPoint(x: cx + R, y: y), control1: CGPoint(x: cx + R * 0.5, y: by + R * 0.12), control2: CGPoint(x: cx + R * 0.92, y: by + R * 0.02)); b.addQuadCurve(to: CGPoint(x: cx - R, y: y), control: CGPoint(x: cx, y: y + R * 0.44)); b.closeSubpath() }, with: .color(.craie))
                g.stroke(Path { $0.move(to: CGPoint(x: cx - R * 0.84, y: by - R * 0.26)); $0.addQuadCurve(to: CGPoint(x: cx + R * 0.84, y: by - R * 0.26), control: CGPoint(x: cx, y: by - R * 0.02)) }, with: .color(red), lineWidth: 5)
            }
        }
        .accessibilityHidden(true)
    }
}
