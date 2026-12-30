import SwiftUI

/// Moteur de particules : gravité, frottement, traînées. Dessiné en Canvas, coupé quand l'app n'est pas visible.
final class FireEngine {
    struct P { var x, y, vx, vy, l, m, w, g: Double; var c: Color; var tw: Bool }
    struct R { var x, y0, ty, k, v: Double; var c: Color; var big: Bool }
    static let colors: [Color] = [.ambre, Color(hex: "#FF7A85"), .menthe, .white, Color(hex: "#8FA9FF"), Color(hex: "#FF8FC0")]
    var ps: [P] = [], rs: [R] = [], next = 0.15, last: Date?, n = 0
    func launch(_ x: Double, _ y0: Double, _ y: Double, _ big: Bool) { if rs.count < 9 { rs.append(R(x: x, y0: y0, ty: y, k: 0, v: .random(in: 0.92...1.1), c: Self.colors.randomElement()!, big: big)) } }
    private func burst(_ r: R) {
        guard ps.count < 640 else { return }
        let t = Double.random(in: 0...1), n = r.big ? 84 : 54, v0 = r.big ? 210.0 : 150
        for i in 0..<n {
            let a: Double = Double(i) / Double(n) * 2 * Double.pi + Double.random(in: -0.03...0.03), s: Double
            if t < 0.35 { s = i % 2 == 0 ? v0 : v0 * 0.62 } else if t < 0.6 { s = v0 * Double.random(in: 0.82...1) } else { s = v0 * Double.random(in: 0...1).squareRoot() }
            let life: Double = Double.random(in: 1.1...(t > 0.8 ? 2.5 : 1.8)), c: Color = t < 0.35 && i % 2 == 1 ? Color.white : r.c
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

/// Fusées sur fond transparent, derrière l'Arc.
struct FireworksView: View {
    enum Mode { case now, fire, wait, off }
    var mode: Mode
    @Environment(Night.self) private var night
    @State private var e = FireEngine()
    @State private var size = CGSize.zero
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    private var real: Mode {
        guard mode == .now else { return mode }
        if night.view?.id != "show" { return .wait }
        return night.minute < -10 ? .wait : night.minute < 0 ? .off : night.minute < 11 ? .fire : .off
    }
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 40.0, paused: phase == .background || (calm && real != .fire))) { t in
            Canvas { g, s in
                let dt = e.dt(t.date), m = real, w = Double(s.width), h = Double(s.height); e.next -= dt
                if e.next < 0, m == .fire || m == .wait, !calm { e.launch(.random(in: 0.06...0.94) * w, h * 0.8, .random(in: 0.18...0.55) * h, m == .fire && Bool.random()); e.next = m == .fire ? .random(in: 0.2...0.55) : .random(in: 1.5...3.2) }
                e.draw(&g, dt)
            }
        }
        .onGeometry { size = $0 }.contentShape(Rectangle())
        .onTapGesture { p in e.launch(Double(p.x), Double(size.height) * 0.8, max(20, Double(p.y)), true) }.accessibilityHidden(true)
    }
}
extension View { func onGeometry(_ f: @escaping (CGSize) -> Void) -> some View { background { GeometryReader { g in Color.clear.onAppear { f(g.size) }.onChange(of: g.size) { _, n in f(n) } } } } }
