import SwiftUI

// MARK: - Ce que décrit bento.js : des rangées de tuiles, les mêmes que sur le site

struct Row: Decodable, Equatable { let h: Double; let f: Bool; let t: [Tile] }        // h : hauteur, -1 pour la grande tuile, 0 selon le contenu
struct TileBox: Decodable, Equatable { let t, r, b, l: Double; let al: String }
struct TileLevel: Decodable, Equatable { let n: Int; let t: String }
struct TileRun: Decodable, Equatable { let w: Int; let t: String }
struct TilePart: Decodable, Equatable { let m: Double; let c: String; let t: String }
struct TileAct: Decodable, Equatable { let t: String; let a: String }
struct TileItem: Decodable, Equatable { let id: String?, at: String?, t: String, body: String?, v: String?, n: Int?, line: String?, a: String?, rep: String?, c: String?, state: String?, note: String?, drift: Int? }
struct Tile: Decodable, Equatable {
    let k: String, w: Int, c: String?
    let top, title, sub, body, big, unit, img, pos, line, a, btn, dir, label, at, dest, tone, note, value, id, t, fx: String?
    let flip, tall, num, small, rt, mini, map, cone, duo, xl: Bool?
    let to, p: Double?, left: Int?, total: Int?
    let box: TileBox?, level: TileLevel?, runs: [TileRun]?, parts: [TilePart]?, items: [TileItem]?, main: TileAct?, plans: [Double]?, target: [Double]?
    static let large: Set<String> = ["hero", "turn", "count", "stops", "trains", "timeline", "list", "steps", "facts", "photo", "warn", "pic", "map", "tels", "bar", "report"]
    var lg: Bool { Self.large.contains(k) || (k == "text" && title != nil) || tall == true || num == true }
}

// MARK: - Actions

extension Night {
    /// Une tuile dit ce qu'elle fait en un mot, comme sur le site.
    func act(_ a: String, _ open: OpenURLAction) {
        let p = a.split(separator: ":", maxSplits: 1).map(String.init), v = p.count > 1 ? p[1] : ""
        switch p[0] {
        case "next": main()
        case "start": start()
        case "prev": back()
        case "stop": stop()
        case "trouble": openTroubles()
        case "tr": solve(v)
        case "close": sheet = nil
        case "map": focus = nil; bigMap = true; buzz(.light)
        case "duo": duoOpen = true
        case "home": if let q = position { home = q; say("Maison enregistrée sur ce téléphone"); buzz(.success) } else { location.start(); say("Activez d'abord votre position.") }
        case "nohome": home = nil; say("Maison effacée")
        case "island": testIsland()
        case "voice": voice.toggle()
        case "fx": effects.toggle(); tick()
        case "prev31": if preview != nil { leavePreview() } else { enterPreview() }
        case "geo": if location.status == .denied { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } } else { location.start() }
        case "open": report(v, 1)
        case "focus": focus = spots?.list.first { $0.id == v }?.p ?? homes?.list.first { $0.id == v }?.p ?? homes?.shut.first { $0.id == v }?.p; follow = .trip; bigMap = true
        case "plans": if let u = URL(string: "https://maps.apple.com/?daddr=\(v)&dirflg=w") { open(u) }
        case "tel": if let u = URL(string: "tel:\(v)") { open(u) }
        default: break
        }
    }
    static func ident(_ a: String) -> String { ["next": "main", "home": "setHome", "island": "testIsland"][a] ?? (a.hasPrefix("tr:") ? "t-" + a.dropFirst(3) : a) }
}

struct Press: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.96 : 1).animation(.spring(duration: 0.22), value: c.isPressed) } }
/// Un vrai bouton autour d'une tuile, avec le partage natif pour « Envoyer ma position ».
struct Tap<L: View>: View {
    @Environment(Night.self) private var night
    @Environment(\.openURL) private var open
    let a: String; @ViewBuilder let label: L
    var body: some View {
        if a == "share", let p = night.position, let u = URL(string: "https://maps.apple.com/?ll=\(p[0]),\(p[1])&q=Je%20suis%20ici") { ShareLink(item: u, message: Text("Je suis ici")) { label }.buttonStyle(Press()) }
        else { Button { if a == "share" { night.location.start(); night.say("Activez d'abord votre position.") } else { night.act(a, open) } } label: { label }.buttonStyle(Press()).accessibilityIdentifier(Night.ident(a)) }
    }
}

// MARK: - Images 3D

struct Pic: View {
    let t: Tile
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var inside = false
    private func place(_ s: CGSize) -> TileBox? {
        guard let b = t.box else { return nil }
        guard t.k == "hero", t.w == 6, s.height < 235 else { return b }                 // grande tuile basse : l'objet passe à droite
        return t.pos == "right" ? TileBox(t: 0.26, r: -0.06, b: -0.02, l: 0.44, al: "br") : TileBox(t: 0.07, r: 0.02, b: -0.02, l: 0.5, al: "br")
    }
    var body: some View {
        GeometryReader { g in
            if let n = t.img, let b = place(g.size) {
                let w = g.size.width, h = g.size.height, flip = t.flip == true
                let al: Alignment = ["b": .bottom, "br": .bottomTrailing, "tr": .topTrailing, "c": .center, "r": .trailing][b.al] ?? .center
                let train = t.pos == "right" || t.pos == "half", rise = ["center", "bol", "home", "tower", "bottom"].contains(t.pos ?? "")
                Image(n).resizable().scaledToFit().scaleEffect(x: flip ? -1 : 1).frame(width: max(1, w * (1 - b.r - b.l)), height: max(1, h * (1 - b.t - b.b)), alignment: al)
                    .offset(x: w * b.l + (inside || !train ? 0 : w * 0.8), y: h * b.t + (inside || !rise ? 0 : h * 0.3))
                    .animation(calm ? nil : train ? .timingCurve(0.12, 0.8, 0.2, 1, duration: 0.9) : .spring(duration: 0.6, bounce: 0.25), value: inside)
            }
        }
        .accessibilityHidden(true).allowsHitTesting(false).onAppear { inside = true }
    }
}

// MARK: - Une tuile

struct TileView: View {
    let t: Tile, index: Int
    var body: some View {
        let k = Tint.of(t.c), shape = RoundedRectangle(cornerRadius: t.lg ? 32 : 28, style: .continuous)
        Group {
            switch t.k {
            case "acts": ActsTile(t: t)
            case "sources": SourcesTile()
            case "map": MapPanel(mini: t.mini == true).clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            case "btn": Tap(a: t.a ?? "") { Text(t.t ?? "").font(.n(t.xl == true ? 22 : 17, t.xl == true ? .bold : .semi)).tracking(-0.4).multilineTextAlignment(.center).foregroundStyle(k.ink).padding(.horizontal, 14).frame(maxWidth: .infinity, maxHeight: .infinity).background(k.bg, in: shape) }
            case "pick": Tap(a: t.a ?? "") { PickTile(t: t).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(k.bg, in: shape).clipShape(shape) }
            case "photo" where t.btn == nil: Tap(a: t.a ?? "") { PhotoTile(t: t).background(k.bg, in: shape).clipShape(shape) }.accessibilityElement(children: .combine)
            default: content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background { back }.clipShape(shape)
            }
        }
        .foregroundStyle(k.ink).modifier(Pose(i: index))
    }
    private var phase: FireworksView.Mode? { t.fx == nil ? nil : FireworksView.Mode.now }
    @ViewBuilder private var back: some View {
        let k = Tint.of(t.c)
        if t.fx != nil { ShowBack(base: k.bg) } else { k.bg }
    }
    @ViewBuilder private var content: some View {
        let k = Tint.of(t.c)
        switch t.k {
        case "hero": HeroTile(t: t, k: k)
        case "turn": TurnTile(t: t)
        case "stat": StatTile(t: t, k: k)
        case "level": LevelTile(t: t, k: k)
        case "count": CountTile(t: t, k: k)
        case "stops": StopsTile(t: t, k: k)
        case "trains": TrainsTile(t: t, k: k)
        case "text": TextTile(t: t, k: k)
        case "pic": Pic(t: t)
        case "warn": Text(t.body ?? "").font(.t(17, .semi)).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 19).padding(.vertical, 16)
        case "photo": PhotoTile(t: t)
        case "timeline": TimelineTile(t: t, k: k)
        case "list": ListTile(t: t)
        case "steps", "facts": FactsTile(t: t, k: k)
        case "bar": BarTile(t: t, k: k)
        case "mode": ModeTile(value: t.value ?? "calme")
        case "report": ReportRow(id: t.id ?? "", label: t.label ?? "").padding(15)
        case "tels": TelsTile(t: t)
        default: EmptyView()
        }
    }
}

/// Les tuiles se posent l'une après l'autre quand l'étape change.
struct Pose: ViewModifier {
    let i: Int
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var on = false
    func body(content: Content) -> some View { content.scaleEffect(on || calm ? 1 : 0.92).opacity(on || calm ? 1 : 0).onAppear { withAnimation(.spring(duration: 0.42, bounce: 0.22).delay(Double(min(i, 9)) * 0.026)) { on = true } } }
}
/// Fond du spectacle : la couleur tourne pendant le mapping, les fusées partent derrière l'Arc.
struct ShowBack: View {
    @Environment(Night.self) private var night
    let base: Color
    var body: some View {
        ZStack {
            if night.minute >= -10, night.minute < 0, night.view?.id == "show" { PhaseAnimator([base, .bleu, Color(hex: "#B4238F"), Color(hex: "#C22C3F")]) { $0 } animation: { _ in .linear(duration: 2.5) } } else { base }
            if night.effects { FireworksView(mode: .now) }
        }
    }
}

struct HeroTile: View {
    let t: Tile, k: Tint
    var body: some View {
        GeometryReader { g in
            let low = g.size.height < 235, side = t.pos == "side"
            ZStack(alignment: .topLeading) {
                Pic(t: t)
                if let l = t.line {
                    HStack(spacing: 12) { LineBadge(line: l, size: 44, white: true); VStack(alignment: .leading, spacing: 1) { Text(t.top ?? "").font(.n(15, .medium)); Text(t.title ?? "").gros(27, 0.04).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader) } }.padding(.horizontal, 19).padding(.top, 17)
                } else if side {
                    VStack(alignment: .leading, spacing: 0) { Text(t.top ?? "").font(.n(16, .semi)).lineLimit(1); Spacer(minLength: 4); title(23) }.padding(.horizontal, 19).padding(.vertical, 17)
                } else {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(t.top ?? "").font(.n(t.w == 6 ? 16 : 15, .semi)).lineLimit(low && t.count ? 2 : 1).minimumScaleFactor(0.75).frame(maxWidth: low && t.count ? g.size.width * 0.52 : .infinity, alignment: .leading)
                        if let to = t.to { Countdown(to: to, size: low ? 62 : t.w == 6 ? 98 : 60).padding(.top, -2) }
                        if t.title != nil { title(t.w == 6 ? (low ? 38 : (t.title ?? "").count > 13 ? 40 : 54) : t.pos == "half" ? 30 : t.w == 2 ? 31 : 25).frame(maxWidth: low && t.pos == "center" ? g.size.width * 0.52 : .infinity, alignment: .leading) }
                        if let s = t.sub { Text(s).font(.n(16, .semi)).padding(.top, 2) }
                    }.padding(.horizontal, t.w == 6 ? 20 : 16).padding(.top, 17)
                }
            }
        }
        .modifier(LowHero(t: t))
    }
    private func title(_ s: CGFloat) -> some View { Text(t.title ?? "").gros(s, s > 34 ? 0.055 : 0.04).lineSpacing(-s * 0.12).lineLimit(3).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: t.w == 6).accessibilityAddTraits(.isHeader) }
}
extension Tile { var count: Bool { k == "hero" && to != nil } }
/// Tuile « voici quoi faire » : hauteur selon le texte.
struct LowHero: ViewModifier {
    let t: Tile
    func body(content: Content) -> some View {
        if t.pos == "low" {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) { Text(t.top ?? "").font(.n(16, .semi)); Text(t.title ?? "").gros(33, 0.045).lineSpacing(-3).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader); Text(t.body ?? "").font(.t(17, .semi)).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.top, 7) }
                Spacer(minLength: 0); Image(t.img ?? "cone").resizable().scaledToFit().frame(width: 82).padding(.top, -4).accessibilityHidden(true)
            }.padding(19)
        } else { content }
    }
}

struct TurnTile: View {
    let t: Tile
    var body: some View {
        ZStack(alignment: .topLeading) {
            Pic(t: t).id(t.img ?? "").transition(.scale(scale: 0.4).combined(with: .opacity))
            VStack(alignment: .leading, spacing: 0) {
                (Text(t.big ?? "").gros(54, 0.05) + Text(t.unit.map { " " + $0 } ?? "").gros(27, 0.02)).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                Spacer(minLength: 0)
                if let s = t.top { Text(s).font(.n(16, .medium)).lineLimit(1).minimumScaleFactor(0.8) }
                Text(t.title ?? "").gros(23, 0.03).lineSpacing(-2).lineLimit(2).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            }.padding(.horizontal, 19).padding(.top, 11).padding(.bottom, 16)
        }
        .animation(.spring(duration: 0.45, bounce: 0.3), value: t).accessibilityElement(children: .combine)
    }
}

struct StatTile: View {
    let t: Tile, k: Tint
    private var value: some View { (Text(t.big ?? "").gros(29) + Text(t.unit.map { "\u{2009}" + $0 } ?? "").gros(17, 0.02)).lineLimit(1).minimumScaleFactor(0.55).contentTransition(.numericText()) }
    var body: some View {
        ZStack(alignment: .topLeading) {
            Pic(t: t)
            if t.num == true {
                VStack(alignment: .leading) { Text(t.big ?? "").gros(52, 0.06).lineLimit(1).minimumScaleFactor(0.45).contentTransition(.numericText()); Spacer(minLength: 0); Text(t.sub ?? "").font(.n(15, .semi)).lineLimit(1).minimumScaleFactor(0.7) }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 15)
            } else if t.tall == true {
                VStack(alignment: .leading, spacing: 1) { Spacer(minLength: 0); value; Text(t.top ?? "").font(.n(14, .medium)).foregroundStyle(k.soft).lineLimit(1).minimumScaleFactor(0.7) }.padding(.leading, 15).padding(.trailing, 10).padding(.bottom, 14)
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    Text(t.top ?? "").font(.n(14, .medium)).foregroundStyle(k.soft).lineLimit(t.w == 2 && t.sub == nil ? 2 : 1).minimumScaleFactor(0.8)
                    if t.sub == nil { Spacer(minLength: 0) }
                    value
                    if t.sub != nil { Spacer(minLength: 0); Text(t.sub ?? "").font(.n(14, .semi)).foregroundStyle(tone).lineLimit(2).minimumScaleFactor(0.8) }
                    if let p = t.p { Rail(p: p, k: k).padding(.top, 6) }
                }.padding(.horizontal, 15).padding(.top, 13).padding(.bottom, 14)
            }
        }
        .animation(.snappy, value: t).accessibilityElement(children: .combine)
    }
    private var tone: Color { t.tone.map { ["mint": Color.menthe, "amber": .ambre, "coral": Color(hex: "#FF7F8A")][$0] ?? k.soft } ?? k.soft }
}
struct Rail: View {
    let p: Double, k: Tint
    var body: some View { GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(k.rail); Capsule().fill(k.ink).frame(width: max(8, g.size.width * CGFloat(min(1, max(0, p))))) } }.frame(height: 8).animation(.smooth, value: p).accessibilityHidden(true) }
}
struct LevelTile: View {
    let t: Tile, k: Tint
    var body: some View {
        ZStack(alignment: .topLeading) {
            Pic(t: t)
            VStack(alignment: .leading, spacing: 2) { Text(t.top ?? "").font(.n(14, .medium)).foregroundStyle(k.soft).lineLimit(1).minimumScaleFactor(0.75); Text(t.level?.t ?? "").gros(18, 0.03).foregroundStyle([Color.menthe, .menthe, .ambre, Color(hex: "#FF9D5C"), Color(hex: "#FF7F8A")][max(0, min(4, t.level?.n ?? 0))]) }.padding(.horizontal, 15).padding(.top, 14)
        }.accessibilityElement(children: .combine)
    }
}

/// Compte à rebours de l'app : une seconde à la fois, les chiffres basculent.
struct Countdown: View {
    @Environment(Night.self) private var night
    let to: Double, size: CGFloat
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { c in
            let m = night.preview == nil ? to - (night.now.addingTimeInterval(c.date.timeIntervalSinceNow).timeIntervalSince1970 - midnight) / 60 : to - night.minute, s = Self.txt(m), long = s.count > 5
            Text(s).font(.n(long ? size * 0.82 : size)).tracking(-size * (long ? 0.045 : 0.06)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).contentTransition(.numericText(countsDown: true)).animation(night.playing ? nil : .snappy(duration: 0.3), value: s)
        }
    }
    static func txt(_ m: Double) -> String { let s = max(0, Int((m * 60).rounded())); return s < 3600 ? String(format: "%02d:%02d", s / 60, s % 60) : String(format: "%d\u{2009}h\u{2009}%02d", s / 3600, s % 3600 / 60) }
}
struct CountTile: View {
    let t: Tile, k: Tint
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Countdown(to: t.to ?? 0, size: t.small == true ? 44 : 72).padding(.top, t.small == true ? 0 : -8)
            Spacer(minLength: 0)
            Text((t.label ?? "").prefix(1).uppercased() + (t.label ?? "").dropFirst() + (t.at.map { " à " + $0 } ?? "")).font(.n(16, .semi)).tracking(-0.3).foregroundStyle(k.soft).lineLimit(1).minimumScaleFactor(0.7)
        }.padding(.horizontal, 19).padding(.top, 12).padding(.bottom, 15).accessibilityElement(children: .combine)
    }
}
struct StopsTile: View {
    let t: Tile, k: Tint
    var body: some View {
        let left = t.left ?? 1, total = max(1, t.total ?? 1), done = max(0, total - left)
        VStack(alignment: .leading, spacing: 0) {
            HStack { Text(left > 1 ? "Prochain arrêt" : "Descendez au prochain"); Spacer(minLength: 8); if left > 1 { Text("Descente à \(t.dest ?? "")") } }.font(.n(14, .medium)).foregroundStyle(k.soft).lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 0); Text(t.title ?? "").gros(25, 0.035).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText()).accessibilityIdentifier("prochain"); Spacer(minLength: 0)
            GeometryReader { g in
                let p = CGFloat(min(1, t.p ?? Double(done) / Double(total)))
                ZStack(alignment: .leading) {
                    Capsule().fill(k.rail).frame(height: 6); Capsule().fill(Color.line("2")).frame(width: max(6, g.size.width * p), height: 6)
                    HStack(spacing: 0) { ForEach(0...total, id: \.self) { i in Circle().fill(i <= done || i == total ? Color.white : Color(hex: "#8A8CA3")).frame(width: i == total ? 14 : 6, height: i == total ? 14 : 6); if i < total { Spacer(minLength: 0) } } }
                }.frame(height: 14)
            }.frame(height: 14).accessibilityHidden(true)
        }.padding(.horizontal, 19).padding(.vertical, 15).animation(.smooth, value: t)
    }
}
struct TrainsTile: View {
    let t: Tile, k: Tint
    var body: some View {
        let l = Array((t.runs ?? []).prefix(t.w == 6 ? 4 : 3))
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) { LineBadge(line: t.line ?? "", size: 28); Text(t.title ?? "").font(.n(15, .semi)).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 4); Circle().fill(t.rt == true ? Color(hex: "#0FA968") : Color(hex: "#8A8CA3")).frame(width: 8, height: 8); Text(t.rt == true ? "En direct" : "Prévu").font(.n(14, .semi)).foregroundStyle(k.soft).fixedSize() }
            Spacer(minLength: 4)
            if l.isEmpty { Text("Plus de départ prévu ici.").font(.n(15, .medium)).foregroundStyle(k.soft) }
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                ForEach(Array(l.enumerated()), id: \.offset) { i, x in
                    VStack(alignment: .leading, spacing: 0) {
                        (Text(x.w < 1 ? "À quai" : x.w < 60 ? "\(x.w)" : x.t).gros(x.w < 1 ? 23 : i == 0 ? 36 : 27) + Text(x.w >= 1 && x.w < 60 ? "\u{2009}min" : "").font(.n(14, .semi))).contentTransition(.numericText())
                        Text(x.w < 60 ? x.t : "prévu").font(.n(13, .medium)).foregroundStyle(k.soft)
                    }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }.padding(.horizontal, 19).padding(.vertical, 14).animation(.spring(duration: 0.4), value: t).accessibilityElement(children: .combine)
    }
}
struct ActsTile: View {
    let t: Tile
    var body: some View {
        HStack(spacing: 10) {
            if let m = t.main { Tap(a: m.a) { Text(m.t).font(.n(19)).tracking(-0.5).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75).foregroundStyle(Color.fond).padding(.horizontal, 10).frame(maxWidth: .infinity, maxHeight: .infinity).background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous)) } }
            if t.duo == true { square("duo", "Se retrouver", .rose) { Image("phones").resizable().scaledToFit().padding(6) } }
            if t.map == true { square("map", "Voir la carte") { Image(systemName: "map").font(.system(size: 22, weight: .semibold)) } }
            if let p = t.plans, p.count == 2 { square("plans:\(p[0]),\(p[1])", "Ouvrir dans Plans") { Image(systemName: "location").font(.system(size: 22, weight: .semibold)) } }
            if t.cone == true { square("trouble", "Un imprévu ?") { Image("cone").resizable().scaledToFit().frame(height: 48) } }
        }
    }
    private func square<V: View>(_ a: String, _ l: String, _ c: Color = .tuile, @ViewBuilder _ v: () -> V) -> some View { Tap(a: a) { v().foregroundStyle(.white).frame(width: 68, height: 68).background(c, in: RoundedRectangle(cornerRadius: 28, style: .continuous)) }.accessibilityLabel(l) }
}
struct TextTile: View {
    let t: Tile, k: Tint
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let s = t.top { Text(s).font(.n(15, .medium)).foregroundStyle(k.soft) }
            if let s = t.title { Spacer(minLength: 0); Text(s).gros(25, 0.035).lineLimit(1).minimumScaleFactor(0.7) }
            if let s = t.sub { Text(s).font(.n(16, .medium)).lineLimit(1).minimumScaleFactor(0.7) }
            if let s = t.body { Text(s).font(.t(16)).lineSpacing(2.5).foregroundStyle(Color.clair).fixedSize(horizontal: false, vertical: true) }
        }.padding(.horizontal, t.title == nil ? 16 : 19).padding(.vertical, 15)
    }
}
struct PickTile: View { let t: Tile
    var body: some View { VStack(alignment: .leading, spacing: 5) { Text(t.title ?? "").gros(20, 0.03).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true); if let s = t.sub { Text(s).font(.n(15, .semi)).foregroundStyle(Tint.of(t.c).soft) } }.frame(maxWidth: t.img != nil && t.w == 6 ? 200 : .infinity, alignment: .leading).padding(16).frame(minHeight: 72).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background { Pic(t: t) } } }
struct PhotoTile: View {
    let t: Tile
    var body: some View {
        let k = Tint.of(t.c)
        VStack(alignment: .leading, spacing: 4) {
            Text(t.title ?? "").gros(21, 0.035).fixedSize(horizontal: false, vertical: true)
            Text(t.body ?? "").font(.t(15)).lineSpacing(1.5).foregroundStyle(k.soft).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            if let b = t.btn { Tap(a: t.a ?? "") { Text(b).font(.n(15, .semi)).foregroundStyle(Color.fond).padding(.horizontal, 18).frame(height: 44).background(.white, in: Capsule()) }.padding(.top, 8) }
        }
        .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading).padding(.vertical, 16).padding(.leading, 19).padding(.trailing, 118).background(alignment: .topLeading) { Pic(t: t) }.contentShape(Rectangle())
    }
}
struct TimelineTile: View {
    let t: Tile, k: Tint
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) { Text(t.title ?? "").gros(21, 0.035).accessibilityAddTraits(.isHeader); Spacer(); if let n = t.note { Text(n).font(.n(15, .semi)).foregroundStyle(t.tone == "coral" ? Color(hex: "#FF7F8A") : t.tone == "amber" ? .ambre : .menthe) } }
            if let s = t.sub { Text(s).font(.n(15, .medium)).foregroundStyle(k.soft).padding(.top, 2) }
            VStack(alignment: .leading, spacing: 15) { ForEach(Array((t.items ?? []).enumerated()), id: \.offset) { _, x in row(x) } }.padding(.top, 14)
        }.padding(19)
    }
    private func row(_ x: TileItem) -> some View {
        let done = x.state == "done", cur = x.state == "cur" || x.state == "now", c = Color(hex: x.c ?? "#FFFFFF"), d = x.drift ?? 0
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(x.at ?? "").font(.n(16)).monospacedDigit().frame(width: 50, alignment: .leading)
            Circle().fill(done || cur ? c : Color.rail).overlay { if !done && !cur { Circle().strokeBorder(c, lineWidth: 4) } }.frame(width: 14, height: 14).background { if cur { Circle().fill(.white.opacity(0.16)).padding(-4) } }.opacity(done ? 0.55 : 1).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 7) { Text(x.t).font(.n(16, .semi)).fixedSize(horizontal: false, vertical: true); if d != 0 { Text("\(d > 0 ? "+" : "−")\(abs(d)) min").font(.n(13)).foregroundStyle(d > 0 ? Color.white : Tint.of("mint").ink).padding(.horizontal, 7).padding(.vertical, 2).background(d > 0 ? Color.corail : .menthe, in: Capsule()).fixedSize() } }
                if let n = x.note, !n.isEmpty { Text(n).font(.n(14, .medium)).foregroundStyle(k.soft) }
            }
            Spacer(minLength: 0)
        }.foregroundStyle(done ? Color(hex: "#8E90A3") : .white).accessibilityElement(children: .combine)
    }
}
struct FactsTile: View {
    let t: Tile, k: Tint
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(t.title ?? "").gros(21, 0.035).accessibilityAddTraits(.isHeader)
            ForEach(Array((t.items ?? []).enumerated()), id: \.offset) { _, x in
                if t.k == "steps" { HStack(alignment: .firstTextBaseline, spacing: 10) { Text(x.at ?? "").font(.n(16)).monospacedDigit().frame(width: 52, alignment: .leading); Text(x.t).font(.t(16)).fixedSize(horizontal: false, vertical: true) } }
                else { VStack(alignment: .leading, spacing: 1) { Text(x.t).font(.t(16, .semi)); Text(x.body ?? "").font(.t(15)).lineSpacing(1.5).foregroundStyle(Color.clair).fixedSize(horizontal: false, vertical: true) }.accessibilityElement(children: .combine) }
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(19)
    }
}
struct BarTile: View {
    let t: Tile, k: Tint
    private func color(_ c: String) -> Color { ["white": .white, "coral": .corail, "grey": Color(hex: "#8A8CA3"), "blue": .line("2"), "mint": .menthe, "l1": .line("1"), "l6": .line("6"), "l9": .line("9"), "l11": .line("11")][c] ?? .rail }
    var body: some View {
        let l = t.parts ?? []
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) { Text(t.title ?? "").gros(21, 0.035); Spacer(); Text(t.note ?? "").font(.n(14, .medium)).foregroundStyle(k.soft) }
            Spacer(minLength: 6)
            GeometryReader { g in let sum = l.map(\.m).reduce(0, +), w = g.size.width - CGFloat(max(0, l.count - 1)) * 3; HStack(spacing: 3) { ForEach(Array(l.enumerated()), id: \.offset) { _, p in RoundedRectangle(cornerRadius: 7).fill(color(p.c)).frame(width: max(5, w * p.m / max(1, sum))) } } }.frame(height: 20).accessibilityHidden(true)
            Spacer(minLength: 6)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 94), alignment: .leading)], alignment: .leading, spacing: 3) { ForEach(Array(l.enumerated()), id: \.offset) { _, p in HStack(spacing: 5) { RoundedRectangle(cornerRadius: 3).fill(color(p.c)).frame(width: 9, height: 9); Text(p.t).font(.n(13, .medium)).lineLimit(1).minimumScaleFactor(0.8) } } }.foregroundStyle(k.soft)
        }.padding(.horizontal, 19).padding(.vertical, 15)
    }
}
struct ModeTile: View {
    @Environment(Night.self) private var night
    let value: String
    var body: some View {
        HStack(spacing: 4) {
            ForEach([("calme", "Moins de monde"), ("rapide", "Plus rapide")], id: \.0) { k, n in
                let on = value == k
                Button { night.mode = k; night.buzz(.light) } label: { Text(n).font(.n(16, .semi)).tracking(-0.3).foregroundStyle(on ? Color.fond : Color(hex: "#C5C7D6")).frame(maxWidth: .infinity, maxHeight: .infinity).background { if on { Capsule().fill(.white) } }.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
        }.padding(5).animation(.snappy, value: value)
    }
}
struct ReportRow: View {
    @Environment(Night.self) private var night
    let id: String, label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(label).font(.n(15, .medium)).foregroundStyle(Color.doux).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(Array(["Ça passe", "Chargé", "Dense", "Bloqué"].enumerated()), id: \.offset) { i, t in
                    let on = night.reports[id] == i + 1, c = Color.level(i + 1), s = RoundedRectangle(cornerRadius: 18, style: .continuous)
                    Button { night.report(id, i + 1) } label: { Text(t).font(.n(14.5, .semi)).tracking(-0.3).lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(on ? Color.fond : .white).padding(.horizontal, 3).frame(maxWidth: .infinity, minHeight: 52).background { s.fill(on ? c : .rail).overlay(alignment: .bottom) { c.frame(height: 4) }.clipShape(s) } }.buttonStyle(Press())
                }
            }
        }
    }
}
struct ListTile: View {
    let t: Tile
    @State private var open: Set<String> = []
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(t.title ?? "").gros(21, 0.035).accessibilityAddTraits(.isHeader).padding(.bottom, 6)
            ForEach(Array((t.items ?? []).enumerated()), id: \.offset) { i, x in
                let key = x.id ?? x.t, on = open.contains(key)
                if i > 0 { Rectangle().fill(Color(hex: "#2C2E3D")).frame(height: 1) }
                Button { withAnimation(.spring(duration: 0.35, bounce: 0.1)) { if on { open.remove(key) } else { open.insert(key) } } } label: {
                    HStack(spacing: 10) { if let l = x.line { LineBadge(line: l, size: 28) }; Text(x.t).font(.n(17, .semi)).tracking(-0.3).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading); Spacer(minLength: 4); if let n = x.n, n > 0 { Squares(n: n) }; Text(x.v ?? "").font(.n(17)).tracking(-0.5).lineLimit(1).fixedSize().frame(minWidth: 52, alignment: .trailing) }.frame(minHeight: 52).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityElement(children: .combine)
                if on {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(x.body ?? "").font(.t(15)).lineSpacing(1.5).foregroundStyle(Color.clair).fixedSize(horizontal: false, vertical: true)
                        if let a = x.a { Tap(a: a) { Text(a.hasPrefix("open") ? "Elle est ouverte, la rétablir" : "Voir sur la carte").font(.n(16, .semi)).frame(maxWidth: .infinity, minHeight: 48).background(Color.rail, in: RoundedRectangle(cornerRadius: 24, style: .continuous)) } }
                        if let r = x.rep { ReportRow(id: r, label: "Vous y êtes ? Signalez l'affluence.") }
                    }.padding(.bottom, 16).transition(.opacity)
                }
            }
        }.padding(.horizontal, 19).padding(.top, 18).padding(.bottom, 8)
    }
}
struct Squares: View { let n: Int
    var body: some View { HStack(spacing: 4) { ForEach(1..<5) { i in RoundedRectangle(cornerRadius: 5.5).fill(i <= n ? Color.level(n) : .rail).frame(width: 15, height: 15) } }.accessibilityElement().accessibilityLabel(["", "Fluide", "Chargé", "Dense", "Saturé"][max(0, min(4, n))]) } }
struct TelsTile: View {
    let t: Tile
    var body: some View { HStack(spacing: 8) { ForEach(t.items ?? [], id: \.t) { x in Tap(a: "tel:" + x.t) { VStack(spacing: 0) { Text(x.t).gros(25, 0.05); Text(x.body ?? "").font(.n(13, .semi)) }.lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(Color.fond).frame(maxWidth: .infinity, maxHeight: .infinity).background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous)) } } }.padding(12) }
}
struct SourcesTile: View {
    var body: some View { Text("Métros : [Transitous](https://transitous.org/sources) et Île-de-France Mobilités. Fermetures : RATP, Préfecture de police, Mairie du 8e. Carte : Plans d'Apple. Trajets : © OpenStreetMap. Typographie : Geist. App gratuite et non commerciale, [code source](https://github.com/icheru-off/notre31) sous licence MIT. Contact : [fixit-service.fr](https://fixit-service.fr).").font(.t(13)).lineSpacing(1.5).foregroundStyle(Color.doux).tint(.white).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 8).padding(.bottom, 10) }
}
