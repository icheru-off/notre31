import SwiftUI

struct RootView: View {
    @Environment(Night.self) private var night
    @State private var tall = false
    @GestureState private var drag: CGFloat = 0
    var body: some View {
        GeometryReader { g in
            let full = g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom
            let top = max(full * 0.26, min(full * 0.78, full * (tall ? 0.68 : 0.42) + drag))
            ZStack(alignment: .top) {
                Color.fond.ignoresSafeArea()
                NightMap().frame(height: top + 34).ignoresSafeArea(edges: .top)
                VStack(spacing: 0) {
                    Color.clear.frame(height: max(0, top - g.safeAreaInsets.top)).allowsHitTesting(false)
                    Panel(handle: AnyView(handle)).frame(maxHeight: .infinity)
                }
                .animation(.spring(duration: 0.42, bounce: 0.18), value: tall)
                StatusPill().padding(.horizontal, 14).padding(.top, 6).frame(maxWidth: .infinity, alignment: .leading)
                if let t = night.toast { Text(t).font(.text(17, .semibold)).foregroundStyle(Color.nuit).padding(.horizontal, 20).padding(.vertical, 13).background(Color.craie, in: Capsule()).padding(.top, top - g.safeAreaInsets.top - 70).transition(.scale(scale: 0.8).combined(with: .opacity)).id(t) }
            }
            .animation(.spring(duration: 0.4, bounce: 0.3), value: night.toast)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { TabRow() }
        .sheet(isPresented: Binding(get: { night.duoOpen }, set: { night.duoOpen = $0; if !$0, !night.guiding { Duo.shared.stop() } })) { DuoView().environment(night).preferredColorScheme(.dark).presentationDragIndicator(.visible) }
        .overlay { if !night.welcomed { WelcomeView().transition(.move(edge: .top)) } }
        .animation(.smooth(duration: 0.5), value: night.welcomed)
    }
    private var handle: some View {
        Capsule().fill(Color.trait).frame(width: 42, height: 5).frame(maxWidth: .infinity).frame(height: 26).contentShape(Rectangle())
            .gesture(DragGesture(coordinateSpace: .global).updating($drag) { v, s, _ in s = v.translation.height }.onEnded { v in tall = v.predictedEndTranslation.height > 60 ? true : v.predictedEndTranslation.height < -60 ? false : tall })
            .onTapGesture { tall.toggle() }
            .accessibilityElement().accessibilityLabel(tall ? "Réduire la carte" : "Agrandir la carte").accessibilityAddTraits(.isButton).accessibilityAction { tall.toggle() }
    }
}

struct Panel: View {
    @Environment(Night.self) private var night
    let handle: AnyView
    var body: some View {
        VStack(spacing: 0) {
            handle
            ScrollViewReader { sc in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 0).id("top")
                        if night.preview != nil { PreviewBar().padding(.bottom, 20) }
                        content.modifier(Arrive(still: night.playing)).id(key)
                    }
                    .padding(.horizontal, 20).padding(.bottom, 30).frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden).transaction(value: key) { $0.animation = nil }.onChange(of: key) { sc.scrollTo("top", anchor: .top) }
            }
        }
        .background(Color.fond, in: UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous))
        .foregroundStyle(Color.craie).font(.text(18))
    }
    private var key: String { night.tab.rawValue + (night.tab == .now ? (night.view?.id ?? "") + (night.sheet == nil ? "" : "s") : "") }
    @ViewBuilder private var content: some View {
        switch night.tab {
        case .now: if let s = night.sheet { TroubleView(sheet: s) } else if let v = night.view { NowView(v: v) } else { Text("Le moteur n'a pas démarré. Fermez puis rouvrez l'app.").font(.text(18)) }
        case .spot: SpotView()
        case .home: HomeView()
        case .info: InfoView()
        }
    }
}

/// L'ancien écran s'efface d'un coup, le nouveau glisse : jamais deux textes superposés.
struct Arrive: ViewModifier {
    let still: Bool
    @State private var on = false
    func body(content: Content) -> some View { content.offset(y: on || still ? 0 : 18).opacity(on || still ? 1 : 0).onAppear { withAnimation(.smooth(duration: 0.38)) { on = true } } }
}

struct StatusPill: View {
    @Environment(Night.self) private var night
    var body: some View {
        let live = night.view?.live == true && night.preview == nil
        HStack(spacing: 8) {
            Circle().fill(live ? Color.menthe : Color.or).frame(width: 9, height: 9)
            Text(night.preview != nil ? "Aperçu, horaires prévus" : live ? "Métros en direct" : "Horaires prévus").font(.text(15, .semibold))
        }
        .padding(.horizontal, 14).frame(height: 36).glassy(Capsule())
        .overlay(alignment: .bottomLeading) {
            if night.guiding, night.view?.aboard != true, let m = night.me, m.src != "gps" || m.acc > 35 {        // on dit quand la position est moins sûre
                HStack(spacing: 7) { Image(systemName: m.src == "pas" ? "figure.walk" : "antenna.radiowaves.left.and.right"); Text(m.src == "pas" ? "GPS faible, vos pas prennent le relais" : "Position à \(Int(m.acc)) m près") }
                    .font(.text(14, .semibold)).lineLimit(1).fixedSize().padding(.horizontal, 12).frame(height: 32).glassy(Capsule()).offset(y: 38).transition(.opacity)
            }
        }
    }
}

struct TabRow: View {
    @Environment(Night.self) private var night
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases) { t in
                let on = night.tab == t
                Button { night.tab = t; night.buzz(.light) } label: {
                    VStack(spacing: 4) { Image(systemName: t.icon).font(.system(size: 20, weight: .semibold)).symbolEffect(.bounce, value: on).frame(height: 24); Text(t.title).font(.fixedText(12.5, .semibold)) }
                        .foregroundStyle(on ? Color.or : Color.brume).frame(maxWidth: .infinity).frame(height: 54).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("tab-\(t.rawValue)")
            }
        }
        .padding(.horizontal, 6).glassy(Capsule()).padding(.horizontal, 14).padding(.bottom, 2).padding(.top, 6).background(LinearGradient(colors: [Color.fond.opacity(0), Color.fond], startPoint: .top, endPoint: .center).ignoresSafeArea())
    }
}

extension View {
    /// Verre d'iOS 26 quand il existe, fond plein sinon.
    @ViewBuilder func glassy<S: Shape>(_ s: S) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) { self.glassEffect(.regular.tint(Color.nuit.opacity(0.72)), in: s) } else { self.background(Color.nuit.opacity(0.94), in: s) }
        #else
        self.background(Color.nuit.opacity(0.94), in: s)
        #endif
    }
    func card() -> some View { self.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous)) }
}

struct BigButton: ButtonStyle {
    var ghost = false, tall = false
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.text(18, .bold)).multilineTextAlignment(.center).foregroundStyle(ghost ? Color.craie : Color.or2).padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: tall ? 62 : 54)
            .background(ghost ? Color.carte2 : Color.or, in: Capsule()).scaleEffect(c.isPressed ? 0.955 : 1).animation(.spring(duration: 0.25, bounce: 0.4), value: c.isPressed)
    }
}

struct WelcomeView: View {
    @Environment(Night.self) private var night
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.nuit.ignoresSafeArea()
            FireworksView(mode: .welcome).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                Text("Notre\n31 décembre").font(.display(38)).tracking(-1.6).foregroundStyle(Color.craie).fixedSize(horizontal: false, vertical: true)
                Text("Où aller, où se placer, par où rentrer. L'app suit l'heure, votre position et les métros en direct.").font(.text(18)).foregroundStyle(Color.craie).fixedSize(horizontal: false, vertical: true)
                Button("Activer ma position") { night.location.start(); night.welcomed = true; Notifier.shared.ask() }.buttonStyle(BigButton()).padding(.top, 8)
                Button("Continuer sans") { night.welcomed = true }.buttonStyle(BigButton(ghost: true)).accessibilityIdentifier("skip")
                Text("Votre position reste sur ce téléphone. Elle n'est ni envoyée ni enregistrée.").font(.text(14)).foregroundStyle(Color.brume).frame(maxWidth: .infinity).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 26).padding(.bottom, 16)
        }
    }
}
