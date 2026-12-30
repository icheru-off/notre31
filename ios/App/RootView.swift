import SwiftUI

/// Trois étages : la plaque accrochée en haut, la carte au milieu, la feuille en bas, séparées par le ruban de la soirée.
struct RootView: View {
    @Environment(Night.self) private var night
    @State private var tall = false
    @State private var flat = false                 // carte affichée à la place de la scène du dîner ou du spectacle
    @GestureState private var drag: CGFloat = 0
    private var scene: String { night.tab == .now && night.sheet == nil && ["dinner", "fire"].contains(night.view?.mood ?? "") ? night.view!.mood : "" }
    var body: some View {
        GeometryReader { g in
            let inTop: CGFloat = g.safeAreaInsets.top, inBottom: CGFloat = g.safeAreaInsets.bottom
            let full: CGFloat = g.size.height + inTop + inBottom, small = full < 720
            let sign: CGFloat = small ? 92 : 108, hang: CGFloat = inTop + 6 + sign
            let rest: CGFloat = full * (tall ? 0.72 : small ? 0.46 : 0.49)
            let cut: CGFloat = max(hang + 80, min(full * 0.8, rest + drag))
            ZStack(alignment: .top) {
                Color.fond
                NightMap(hang: hang, cut: cut).frame(height: hang + cut)
                if !scene.isEmpty, !flat { StageView(mood: scene).frame(height: cut + 6).transition(.opacity) }
                VStack(spacing: 0) {
                    Color.clear.frame(height: cut).allowsHitTesting(false)
                    SheetView(handle: AnyView(handle), bottom: inBottom).frame(height: max(0, full - cut))
                }
                .animation(.spring(duration: 0.42, bounce: 0.16), value: tall)
                VStack(alignment: .leading, spacing: 10) {
                    SignView(height: sign)
                    HStack(alignment: .top) {
                        StatusPill(); Spacer(minLength: 0)
                        VStack(spacing: 8) {
                            MapKey(icon: night.follow == .me ? "location.fill" : night.follow == .compass ? "location.north.line.fill" : "location", label: "Me recentrer", on: night.follow == .me || night.follow == .compass) {
                                if !scene.isEmpty, !flat { night.follow = .trip; withAnimation(.smooth(duration: 0.4)) { flat = true } }      // la scène s'efface devant la carte
                                night.recenter()
                            }.accessibilityIdentifier("recenter")
                            if !scene.isEmpty { MapKey(icon: flat ? "sparkles" : "map", label: flat ? "Voir la scène" : "Voir la carte", dark: true) { withAnimation(.smooth(duration: 0.4)) { flat.toggle() } }.accessibilityIdentifier("scene") }
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.top, inTop + 6)
                if let t = night.toast { Text(t).font(.text(17, .bold)).foregroundStyle(Color.noir).padding(.horizontal, 18).padding(.vertical, 13).background(Color.email, in: RoundedRectangle(cornerRadius: 10)).shadow(color: .black.opacity(0.35), radius: 14, y: 8).padding(.horizontal, 20).padding(.top, cut - 66).transition(.scale(scale: 0.85).combined(with: .opacity)).id(t) }
            }
            .frame(width: g.size.width, height: full).ignoresSafeArea()
            .animation(.spring(duration: 0.4, bounce: 0.3), value: night.toast)
        }
        .onChange(of: scene) { flat = false }
        .dynamicTypeSize(.xSmall ... .xxLarge)
        .sheet(isPresented: Binding(get: { night.duoOpen }, set: { night.duoOpen = $0; if !$0, !night.guiding { Duo.shared.stop() } })) { DuoView().environment(night).preferredColorScheme(.dark).presentationDragIndicator(.visible) }
        .overlay { if !night.welcomed { WelcomeView().transition(.move(edge: .top)) } }
        .animation(.smooth(duration: 0.5), value: night.welcomed)
    }
    private var handle: some View {
        Capsule().fill(Color.trait).frame(width: 40, height: 5).frame(maxWidth: .infinity).frame(height: 24).contentShape(Rectangle())
            .gesture(DragGesture(coordinateSpace: .global).updating($drag) { v, s, _ in s = v.translation.height }.onEnded { v in tall = v.predictedEndTranslation.height > 60 ? true : v.predictedEndTranslation.height < -60 ? false : tall })
            .onTapGesture { tall.toggle() }
            .accessibilityElement().accessibilityLabel(tall ? "Réduire la carte" : "Agrandir la carte").accessibilityAddTraits(.isButton).accessibilityAction { tall.toggle() }
    }
}

/// La plaque double : à gauche ce qu'il faut faire, à droite ce qu'il faut chercher des yeux.
struct SignView: View {
    @Environment(Night.self) private var night
    let height: CGFloat
    @State private var angle = 0.0
    private static let icons: [String: String] = ["table": "fork.knife", "controle": "checkmark.shield", "drapeau": "flag.fill", "feu": "sparkles", "maison": "house.fill", "repere": "mappin", "pieton": "figure.walk", "alerte": "exclamationmark.triangle.fill", "info": "info"]
    var body: some View {
        let s = night.sign, k = Look.shared.skin, side: CGFloat = height * 0.89
        let kind: String = s.line ?? s.big ?? (s.deg != nil ? "fleche" : s.icon ?? "")
        GeometryReader { g in
            let w: CGFloat = max(80, g.size.width - side - 7)
            HStack(spacing: 7) {
                ZStack {
                    Enamel(face: .email, ink: .noir, edge: k.bord, gloss: false)
                    left(s, k).foregroundStyle(Color.noir)
                }
                .frame(width: side, height: height).id(kind).transition(.hang)
                ZStack(alignment: .leading) {
                    Enamel(face: k.plaque, ink: k.encre, edge: k.bord).overlay { Shine(trigger: s.name).clipShape(RoundedRectangle(cornerRadius: 8)).padding(6) }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.top).font(.fixedText(16, .semibold)).lineLimit(1).minimumScaleFactor(0.75)
                        PlaqueName(name: s.name, caps: s.caps, width: w - 34, height: height - 41)
                    }
                    .foregroundStyle(k.encre).padding(.horizontal, 17)
                }
                .frame(width: w, height: height).id(s.name).transition(.hang)
            }
        }
        .frame(height: height).shadow(color: .black.opacity(0.4), radius: 13, y: 9)
        .animation(.spring(duration: 0.55, bounce: 0.22), value: s.name).animation(.spring(duration: 0.55, bounce: 0.22), value: kind)
        .onChange(of: s.deg, initial: true) { _, d in
            guard let d else { return }
            var a = d; while a - angle > 180 { a -= 360 }; while a - angle < -180 { a += 360 }
            withAnimation(.spring(duration: 0.6, bounce: 0.35)) { angle = a }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(spoken(s)).accessibilityAddTraits(.isHeader).accessibilityIdentifier("sign")
    }
    private func spoken(_ s: Sign) -> String {
        var l: [String] = []
        if let d = s.dist, !d.isEmpty { l.append(d == "Ici" ? "Maintenant" : "Dans " + d) }
        if let n = s.line { l.append("Ligne " + n) }
        l.append(s.top); l.append(s.name); return l.joined(separator: ", ")
    }
    @ViewBuilder private func left(_ s: Sign, _ k: Skin) -> some View {
        if let l = s.line { LineBadge(line: l, size: height * 0.61) }
        else if let b = s.big { Text(b).font(.fixedDisplay(height * 0.66)) }
        else {
            VStack(spacing: 1) {
                if s.deg != nil { Image(systemName: "arrow.up").font(.system(size: height * 0.40, weight: .heavy)).foregroundStyle(k.plaque).rotationEffect(.degrees(angle)).frame(height: height * 0.47) }
                else { Image(systemName: Self.icons[s.icon ?? ""] ?? "sparkles").font(.system(size: height * (s.dist == nil ? 0.38 : 0.31), weight: .bold)).frame(height: height * (s.dist == nil ? 0.5 : 0.42)) }
                if let d = s.dist, !d.isEmpty { Text(d).font(.fixedDisplay(height * 0.25)).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText()).padding(.horizontal, 9) }
            }
        }
    }
}

/// Une plaque qui change se décroche et se raccroche par le haut.
struct Hang: ViewModifier { let a: Double; func body(content: Content) -> some View { content.rotation3DEffect(.degrees(a), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.45).opacity(a == 0 ? 1 : 0) } }
extension AnyTransition { static var hang: AnyTransition { .asymmetric(insertion: .modifier(active: Hang(a: -86), identity: Hang(a: 0)), removal: .opacity.animation(.easeOut(duration: 0.12))) } }
struct Shine: View {
    let trigger: String
    var body: some View {
        GeometryReader { g in
            LinearGradient(colors: [.white.opacity(0), .white.opacity(0.5), .white.opacity(0)], startPoint: .leading, endPoint: .trailing).frame(width: g.size.width * 0.36, height: g.size.height * 1.4).rotationEffect(.degrees(14))
                .keyframeAnimator(initialValue: -0.7, trigger: trigger) { v, x in v.offset(x: g.size.width * x, y: -g.size.height * 0.2) } keyframes: { _ in KeyframeTrack { LinearKeyframe(-0.7, duration: 0.28); CubicKeyframe(1.4, duration: 0.8); MoveKeyframe(-0.7) } }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct SheetView: View {
    @Environment(Night.self) private var night
    let handle: AnyView, bottom: CGFloat
    var body: some View {
        VStack(spacing: 0) {
            TimeRibbon().zIndex(2)
            handle
            ScrollViewReader { sc in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 0).id("top")
                        if night.preview != nil { PreviewBar().padding(.bottom, 14) }
                        content.modifier(Arrive(still: night.playing)).id(key)
                    }
                    .padding(.horizontal, 18).padding(.bottom, 30).frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden).transaction(value: key) { $0.animation = nil }.onChange(of: key) { sc.scrollTo("top", anchor: .top) }
            }
            TabRow().padding(.bottom, max(0, bottom - 6))
        }
        .background(Color.fond).foregroundStyle(Color.email).font(.text(18))
    }
    private var key: String { night.tab.rawValue + (night.tab == .now ? (night.view?.id ?? "") + (night.sheet == nil ? "" : "s") : "") }
    @ViewBuilder private var content: some View {
        switch night.tab {
        case .now: if let s = night.sheet { TroubleView(sheet: s) } else if let v = night.view { NowView(v: v) } else { Text("Le moteur n'a pas démarré. Fermez puis rouvrez l'app.") }
        case .spot: SpotView()
        case .home: HomeView()
        case .info: InfoView()
        }
    }
}

/// Le ruban sépare la carte de la feuille. Avant le 31, le doigt dessus change l'heure.
struct TimeRibbon: View {
    @Environment(Night.self) private var night
    @State private var held = false
    var body: some View {
        let v = night.view, span = 410.0, on = night.preview != nil
        GeometryReader { g in
            Ribbon(at: v?.at ?? 0, index: v?.index ?? 0).animation(held || night.playing ? nil : .spring(duration: 0.8), value: v?.at)
                .contentShape(Rectangle().inset(by: -16))
                .gesture(DragGesture(minimumDistance: 0).onChanged { d in guard on else { return }; held = true; let x: Double = Double(d.location.x) / max(1, Double(g.size.width)), m: Double = min(1, max(0, x)) * span - 300; night.setPreview(m.rounded()) }.onEnded { _ in held = false }, including: on ? .all : .none)
        }
        .frame(height: 12)
        .accessibilityElement().accessibilityLabel(on ? "Heure simulée" : "Avancement de la soirée").accessibilityValue(v?.now ?? "").accessibilityIdentifier("ribbon")
        .accessibilityAdjustableAction { d in guard on, let p = night.preview else { return }; night.setPreview(min(110, max(-300, p + (d == .increment ? 10 : -10)))) }
    }
}

/// L'ancien écran s'efface d'un coup, le nouveau glisse : jamais deux textes superposés.
struct Arrive: ViewModifier {
    let still: Bool
    @State private var on = false
    func body(content: Content) -> some View { content.offset(y: on || still ? 0 : 16).opacity(on || still ? 1 : 0).onAppear { withAnimation(.smooth(duration: 0.38)) { on = true } } }
}

struct StatusPill: View {
    @Environment(Night.self) private var night
    var body: some View {
        let live = night.view?.live == true && night.preview == nil
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) { Circle().fill(live ? Color.vert : Color.jaune).frame(width: 9, height: 9); Text(live ? "Métros en direct" : "Horaires prévus") }.modifier(Chip())
            if night.guiding, night.view?.aboard != true, let m = night.me, m.src != "gps" || m.acc > 35 {        // on dit quand la position est moins sûre
                HStack(spacing: 7) { Image(systemName: m.src == "pas" ? "figure.walk" : "antenna.radiowaves.left.and.right"); Text(m.src == "pas" ? "GPS faible, vos pas prennent le relais" : "Position à \(Int(m.acc)) m près") }.modifier(Chip()).transition(.opacity)
            }
        }
    }
    private struct Chip: ViewModifier { func body(content: Content) -> some View { content.font(.fixedText(14.5, .semibold)).foregroundStyle(Color.email).lineLimit(1).fixedSize().padding(.horizontal, 10).frame(height: 31).background(Color.zinc, in: RoundedRectangle(cornerRadius: 8)) } }
}

struct MapKey: View {
    let icon: String, label: String; var dark = false, on = false; let action: () -> Void
    var body: some View {
        Button(action: action) { Image(systemName: icon).font(.system(size: 19, weight: .bold)).foregroundStyle(dark ? Color.email : on ? Color.cobalt : Color.noir).frame(width: 48, height: 48).background(dark ? Color.zinc : Color.email, in: RoundedRectangle(cornerRadius: 10)).contentShape(Rectangle()) }
            .buttonStyle(Press()).shadow(color: .black.opacity(0.35), radius: 8, y: 5).accessibilityLabel(label)
    }
}

struct TabRow: View {
    @Environment(Night.self) private var night
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases) { t in
                let on = night.tab == t
                Button { night.tab = t; night.buzz(.light) } label: {
                    VStack(spacing: 3) { Image(systemName: t.icon).font(.system(size: 20, weight: on ? .bold : .semibold)).frame(height: 24); Text(t.title).font(.fixedText(13, .semibold)) }
                        .foregroundStyle(on ? Color.email : Color.brume).frame(maxWidth: .infinity).frame(height: 56).contentShape(Rectangle())
                        .overlay(alignment: .top) { UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4).fill(Color.email).frame(height: 4).padding(.horizontal, 14).scaleEffect(x: on ? 1 : 0).animation(.spring(duration: 0.3), value: on) }
                }
                .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("tab-\(t.rawValue)")
            }
        }
        .padding(.horizontal, 8).background(Color.fond).overlay(alignment: .top) { Rectangle().fill(Color.carte2).frame(height: 1.5) }
    }
}

struct Press: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.offset(y: c.isPressed ? 2 : 0).scaleEffect(c.isPressed ? 0.985 : 1).animation(.easeOut(duration: 0.12), value: c.isPressed) } }
struct BigButton: ButtonStyle {
    var ghost = false, tall = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.text(tall ? 20 : 18, .bold)).multilineTextAlignment(.center).foregroundStyle(ghost ? Color.email : Color.noir).padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: tall ? 66 : 56)
            .background { RoundedRectangle(cornerRadius: 11).fill(ghost ? Color.clear : Color.email).overlay { if ghost { RoundedRectangle(cornerRadius: 11).strokeBorder(Color.trait, lineWidth: 2) } } }
            .contentShape(Rectangle()).opacity(enabled ? 1 : 0.55).offset(y: c.isPressed ? 2 : 0).scaleEffect(c.isPressed ? 0.985 : 1).animation(.easeOut(duration: 0.12), value: c.isPressed)
    }
}

struct WelcomeView: View {
    @Environment(Night.self) private var night
    private let skin = Skin.of("maison")
    var body: some View {
        ZStack(alignment: .bottom) {
            FireworksView(mode: .welcome).ignoresSafeArea()
            VStack(spacing: 14) {
                ZStack {
                    Enamel(face: skin.plaque, ink: skin.encre, edge: skin.bord, radius: 17, edgeWidth: 6).overlay { Shine(trigger: "31").padding(9).clipped() }
                    VStack(spacing: 0) { Text("NOTRE").font(.fixedDisplay(31)).tracking(0.6); Text("31 DÉCEMBRE").font(.fixedDisplay(70)).lineLimit(1).minimumScaleFactor(0.6) }.foregroundStyle(.white).padding(.horizontal, 22)
                }
                .frame(height: 142).shadow(color: .black.opacity(0.45), radius: 20, y: 12).padding(.bottom, 10).accessibilityElement(children: .ignore).accessibilityLabel("Notre 31 décembre").accessibilityAddTraits(.isHeader)
                Text("L'app vous montre la plaque à chercher : la rue où tourner, la ligne à prendre, la station pour rentrer.").font(.text(19)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.bottom, 6)
                Button("Activer ma position") { night.location.start(); night.welcomed = true; Notifier.shared.ask() }.buttonStyle(BigButton())
                Button("Continuer sans") { night.welcomed = true }.buttonStyle(BigButton(ghost: true)).accessibilityIdentifier("skip")
                Text("Votre position reste sur ce téléphone. Elle n'est ni envoyée ni enregistrée.").font(.text(14)).foregroundStyle(skin.brume).multilineTextAlignment(.center)
            }
            .foregroundStyle(Color.email).padding(.horizontal, 22).padding(.bottom, 14)
        }
    }
}
