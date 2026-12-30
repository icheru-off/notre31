import SwiftUI

/// Une grille bento : chaque tuile dit une seule chose, en grand. La grille vient de bento.js, la même que sur le site.
struct RootView: View {
    @Environment(Night.self) private var night
    var body: some View {
        GeometryReader { g in
            let bottom: CGFloat = g.safeAreaInsets.bottom > 0 ? max(12, g.safeAreaInsets.bottom - 10) : 12
            ZStack(alignment: .top) {
                Color.fond.ignoresSafeArea()
                VStack(spacing: 0) {
                    Grid2(width: g.size.width, height: g.size.height + g.safeAreaInsets.bottom - bottom - 76)
                    TabPill().padding(.horizontal, 12).padding(.top, 10).padding(.bottom, bottom)
                }.ignoresSafeArea(edges: .bottom)
                Color.fond.frame(height: g.safeAreaInsets.top).frame(maxHeight: .infinity, alignment: .top).ignoresSafeArea(edges: .top).allowsHitTesting(false)      // rien ne défile sous l'heure
                if night.bigMap { MapPanel(big: true).clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous)).padding(.horizontal, 12).padding(.top, 4).frame(height: g.size.height + g.safeAreaInsets.bottom - bottom - 76).transition(.scale(scale: 0.9).combined(with: .opacity)) }
                if let t = night.toast { Text(t).font(.t(16, .semi)).tracking(-0.2).multilineTextAlignment(.center).foregroundStyle(Color.fond).padding(.horizontal, 20).padding(.vertical, 14).background(.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous)).shadow(color: .black.opacity(0.5), radius: 18, y: 10).padding(.horizontal, 20).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 66).transition(.move(edge: .bottom).combined(with: .opacity)).id(t).allowsHitTesting(false) }
            }
            .animation(.spring(duration: 0.4, bounce: 0.25), value: night.toast).animation(.spring(duration: 0.38, bounce: 0.14), value: night.bigMap)
        }
        .foregroundStyle(.white).dynamicTypeSize(.xSmall ... .xLarge)
        .sheet(isPresented: Binding(get: { night.duoOpen }, set: { night.duoOpen = $0; if !$0, !night.guiding { Duo.shared.stop() } })) { DuoView().environment(night).preferredColorScheme(.dark).presentationDragIndicator(.visible) }
        .overlay { if !night.welcomed { WelcomeView().transition(.scale(scale: 0.96).combined(with: .opacity)) } }
        .animation(.smooth(duration: 0.35), value: night.welcomed)
    }
}

struct Grid2: View {
    @Environment(Night.self) private var night
    let width: CGFloat, height: CGFloat
    private let gap: CGFloat = 10
    private var key: String { night.tab.rawValue + (night.tab == .now ? (night.view?.id ?? "") + (night.guiding || night.preview != nil ? "g" : "") + night.sheetKey : "") }
    var body: some View {
        let rows = night.rows, k: CGFloat = height < 560 ? 0.88 : 1, hero = heroHeight(rows, k)
        ScrollViewReader { sc in
            ScrollView {
                VStack(spacing: gap) {
                    Color.clear.frame(height: 0).id("top").padding(.bottom, -gap)
                    if night.preview != nil { PreviewTile() }
                    if !night.online { HStack(spacing: 8) { Circle().fill(Color.feu).frame(width: 8, height: 8); Text("Sans réseau, le guidage continue") }.font(.n(14, .semi)).frame(maxWidth: .infinity, minHeight: 38).background(Color.tuile, in: Capsule()) }
                    VStack(spacing: gap) { ForEach(Array(rows.enumerated()), id: \.offset) { i, r in line(r, i, k, hero) } }.id(key)
                    if rows.isEmpty { Text("Le moteur n'a pas démarré. Fermez puis rouvrez l'app.").font(.t(18)).padding(20) }
                }
                .padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 14)
            }
            .scrollIndicators(.hidden).onChange(of: key) { sc.scrollTo("top", anchor: .top) }
        }.frame(height: height)
    }
    /// La grande tuile prend toute la place restante, en laissant dépasser la suite.
    private func heroHeight(_ rows: [Row], _ k: CGFloat) -> CGFloat {
        guard let a = rows.firstIndex(where: { $0.h == -1 }) else { return 0 }
        var used: CGFloat = (night.preview != nil ? 94 : 0) + 4
        for (i, r) in rows.enumerated() { if i > a, !r.f { break }; if i != a { used += (r.h == 68 ? 68 : CGFloat(r.h) * k) + gap } }
        return max(height < 560 ? 168 : 190, min(620, height - used - gap - 26))
    }
    private func line(_ r: Row, _ i: Int, _ k: CGFloat, _ hero: CGFloat) -> some View {
        let unit: CGFloat = (width - 24 - gap * 5) / 6, h: CGFloat? = r.h == -1 ? hero : r.h == 0 ? nil : r.h == 68 ? 68 : CGFloat(r.h) * k
        return HStack(alignment: .top, spacing: gap) { ForEach(Array(r.t.enumerated()), id: \.offset) { j, t in TileView(t: t, index: i + j).frame(width: unit * CGFloat(t.w) + gap * CGFloat(t.w - 1)).frame(maxHeight: .infinity) } }
            .frame(height: h).fixedSize(horizontal: false, vertical: h == nil)
    }
}

/// Avant le 31 : l'heure se règle au doigt, sur les couleurs de la soirée.
struct PreviewTile: View {
    @Environment(Night.self) private var night
    @State private var held = false
    private static let steps: [(Double, Color)] = [(38, "#A8743A"), (4, "#A8743A"), (3, "#2F7BE0"), (22, "#2F7BE0"), (103, "#E2362B"), (25, "#F4F6F8"), (25, "#FF7A1A"), (68, "#8A5BFF"), (23, "#8A5BFF"), (39, "#F4F6F8"), (34, "#2F7BE0"), (6, "#FFCE00"), (20, "#4C7BF0")].map { (Double($0.0), Color(hex: $0.1)) }
    var body: some View {
        let v = night.view, idx = v?.index ?? 0
        VStack(spacing: 5) {
            HStack(spacing: 9) {
                Text(v?.now ?? "").gros(25).monospacedDigit().contentTransition(.numericText()).animation(.snappy(duration: 0.2), value: v?.now)
                Text(caption).font(.n(14, .medium)).foregroundStyle(Color.doux).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Button { night.play() } label: { Image(systemName: night.playing ? "pause.fill" : "play.fill").font(.system(size: 17, weight: .bold)).foregroundStyle(Color.fond).frame(width: 46, height: 46).background(.white, in: Circle()) }.buttonStyle(Press()).accessibilityLabel(night.playing ? "Pause" : "Jouer la soirée")
            }
            GeometryReader { g in
                let w = g.size.width, x = w * CGFloat(min(1, max(0, v?.at ?? 0)))
                ZStack(alignment: .leading) {
                    HStack(spacing: 2) { ForEach(0..<Self.steps.count, id: \.self) { i in RoundedRectangle(cornerRadius: 4).fill(Self.steps[i].1).opacity(i <= idx ? 1 : 0.38).frame(width: max(2, (w - 24) * CGFloat(Self.steps[i].0 / 410))) } }.frame(height: 10)
                    Circle().fill(.white).frame(width: 24, height: 24).background(Circle().fill(Color.tuile).padding(-4)).offset(x: max(0, min(w - 24, x - 12)))
                }.frame(height: 24).contentShape(Rectangle().inset(by: -10))
                .gesture(DragGesture(minimumDistance: 0).onChanged { d in held = true; night.setPreview((min(1, max(0, Double(d.location.x / max(1, w)))) * 410 - 300).rounded()) }.onEnded { _ in held = false })
            }.frame(height: 24).padding(.trailing, 8)
            .accessibilityElement().accessibilityLabel("Heure simulée").accessibilityValue(v?.now ?? "").accessibilityIdentifier("ribbon")
            .accessibilityAdjustableAction { d in guard let p = night.preview else { return }; night.setPreview(min(110, max(-300, p + (d == .increment ? 10 : -10)))) }
        }
        .padding(.leading, 17).padding(.trailing, 9).padding(.top, 9).frame(height: 84, alignment: .top).background(Color.tuile, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
    private var caption: String {
        if night.isNight { return "Aperçu d'une autre heure" }
        let j = Int(((midnight - 86400 - night.now.timeIntervalSince1970) / 86400).rounded(.up))
        return j == 1 ? "Aperçu, en direct demain" : j > 1 ? "Aperçu, en direct dans \(j) jours" : "Aperçu, en direct dès 17 h"
    }
}

/// La carte, dans sa tuile ou en grand.
struct MapPanel: View {
    @Environment(Night.self) private var night
    var mini = false, big = false
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .top) {
                NightMap(size: g.size, mini: mini)
                HStack(alignment: .top) {
                    if !mini { StatusPill() }
                    Spacer(minLength: 0)
                    VStack(spacing: 8) {
                        if !mini { key(night.follow == .me ? "location.fill" : night.follow == .compass ? "location.north.line.fill" : "location", "Me recentrer", .white, night.follow == .me || night.follow == .compass ? .bleu : .fond) { night.recenter() }.accessibilityIdentifier("recenter") }
                        key(big ? "xmark" : "arrow.up.left.and.arrow.down.right", big ? "Fermer la carte" : "Agrandir la carte", .fond, .white) { night.focus = nil; night.follow = .trip; night.bigMap.toggle(); night.buzz(.light) }.accessibilityIdentifier(big ? "mapClose" : "mapBig")
                    }
                }.padding(mini ? 10 : 12)
            }
        }
    }
    private func key(_ i: String, _ l: String, _ bg: Color, _ ink: Color, _ go: @escaping () -> Void) -> some View { Button(action: go) { Image(systemName: i).font(.system(size: 18, weight: .bold)).foregroundStyle(ink).frame(width: mini ? 44 : 48, height: mini ? 44 : 48).background(bg, in: Circle()).contentShape(Circle()) }.buttonStyle(Press()).accessibilityLabel(l) }
}

struct StatusPill: View {
    @Environment(Night.self) private var night
    var body: some View {
        let live = night.view?.live == true && night.preview == nil
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) { Circle().fill(live ? Color.menthe : Color(hex: "#8A8CA3")).frame(width: 8, height: 8); Text(live ? "Métros en direct" : "Horaires prévus") }.modifier(Chip())
            if night.guiding, night.view?.aboard != true, let m = night.me, m.src != "gps" || m.acc > 35 {        // on dit quand la position est moins sûre
                HStack(spacing: 7) { Image(systemName: m.src == "pas" ? "figure.walk" : "antenna.radiowaves.left.and.right"); Text(m.src == "pas" ? "GPS faible, vos pas prennent le relais" : "Position à \(Int(m.acc)) m près") }.modifier(Chip()).transition(.opacity)
            }
        }
    }
    private struct Chip: ViewModifier { func body(content: Content) -> some View { content.font(.n(14, .semi)).foregroundStyle(.white).lineLimit(1).fixedSize().padding(.horizontal, 13).frame(height: 34).background(Color.fond, in: Capsule()) } }
}

struct TabPill: View {
    @Environment(Night.self) private var night
    @Namespace private var ns
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Tab.allCases) { t in
                let on = night.tab == t
                Button { night.tab = t; night.buzz(.light) } label: {
                    Text(t.title).font(.n(14, .semi)).tracking(-0.3).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(on ? Color.fond : Color(hex: "#C5C7D6")).frame(maxWidth: .infinity, maxHeight: .infinity).background { if on { Capsule().fill(.white).matchedGeometryEffect(id: "on", in: ns) } }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("tab-\(t.rawValue)")
            }
        }.padding(5).frame(height: 66).background(Color.tuile, in: Capsule()).animation(.spring(duration: 0.3, bounce: 0.2), value: night.tab)
    }
}

struct WelcomeView: View {
    @Environment(Night.self) private var night
    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { g in
                ZStack(alignment: .topLeading) {
                    Color.violet; FireworksView(mode: .fire)
                    Image("arc").resizable().scaledToFit().frame(width: g.size.width * 0.94, height: g.size.height * 0.66, alignment: .bottom).offset(x: g.size.width * 0.03, y: g.size.height * 0.37).allowsHitTesting(false).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) { Text("Notre 31 décembre").font(.n(16, .semi)); Text("À deux, sans se perdre").gros(54, 0.055).lineSpacing(-7).lineLimit(3).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader) }.padding(20).allowsHitTesting(false)
                }
            }.clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            HStack(spacing: 10) {
                Text("L'app vous guide de Jourdain à la maison, en direct.").font(.n(18, .semi)).tracking(-0.3).fixedSize(horizontal: false, vertical: true).padding(17).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading).background(Color.tuile, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                Image("coupes").resizable().scaledToFit().padding(6).frame(width: 116).frame(maxHeight: .infinity).background(Color.ambre, in: RoundedRectangle(cornerRadius: 28, style: .continuous)).accessibilityHidden(true)
            }.frame(height: 118)
            Button { night.location.start(); night.welcomed = true; Notifier.shared.ask() } label: { Text("Activer ma position").font(.n(19)).tracking(-0.5).foregroundStyle(Color.fond).frame(maxWidth: .infinity, minHeight: 64).background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous)) }.buttonStyle(Press())
            Button { night.welcomed = true } label: { Text("Continuer sans").font(.n(16, .semi)).frame(maxWidth: .infinity, minHeight: 54).background(Color.tuile, in: RoundedRectangle(cornerRadius: 27, style: .continuous)) }.buttonStyle(Press()).accessibilityIdentifier("skip")
            Text("Votre position reste sur ce téléphone. Elle n'est ni envoyée ni enregistrée.").font(.n(13, .medium)).foregroundStyle(Color.doux).multilineTextAlignment(.center).padding(.horizontal, 14).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white).padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 8).background(Color.fond.ignoresSafeArea())
    }
}
