import SwiftUI
import UIKit

struct PreviewBar: View {
    @Environment(Night.self) private var night
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) { Text("Aperçu à \(night.view?.now ?? "")").font(.display(26)).contentTransition(.numericText()); Text(caption).font(.text(15)).foregroundStyle(Color.brume) }.lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Button { night.play() } label: { HStack(spacing: 8) { Image(systemName: night.playing ? "pause.fill" : "play.fill").font(.system(size: 13, weight: .bold)); Text(night.playing ? "Pause" : "Jouer la soirée") }.font(.text(16, .bold)).foregroundStyle(Color.email).lineLimit(1).fixedSize().padding(.horizontal, 14).frame(height: 44).background { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.trait, lineWidth: 2) }.contentShape(Rectangle()) }
                .buttonStyle(Press()).accessibilityLabel(night.playing ? "Pause" : "Jouer la soirée")
        }
    }
    private var caption: String {
        if night.isNight { return "Aperçu d'une autre heure" }
        let j = Int(((midnight - 86400 - night.now.timeIntervalSince1970) / 86400).rounded(.up))
        return j == 1 ? "En direct demain dès 17 h" : j > 1 ? "En direct dans \(j) jours" : "En direct ce soir dès 17 h"
    }
}

struct LevelTag: View {
    let n: Int, t: String
    var body: some View {
        HStack(alignment: .bottom, spacing: 8) { HStack(alignment: .bottom, spacing: 3) { ForEach(1..<5) { i in RoundedRectangle(cornerRadius: 2).fill(i <= n ? Color.level(n) : Color.trait).frame(width: 7, height: 4 + CGFloat(i) * 4) } }; Text(t).font(.text(17, .bold)) }
            .fixedSize().accessibilityElement(children: .ignore).accessibilityLabel("Affluence : \(t)")
    }
}
struct RiskNote: View { let r: Risk
    var body: some View { HStack(alignment: .firstTextBaseline, spacing: 9) { Circle().fill([Color.vert, .vert, .jaune, .rouge][max(0, min(3, r.k))]).frame(width: 12, height: 12); VStack(alignment: .leading, spacing: 1) { Text(r.t).font(.text(17, .bold)); Text(r.why).font(.text(17)) }.fixedSize(horizontal: false, vertical: true) } } }
struct WarnNote: View { let t: String
    var body: some View { Text(t).font(.text(17, .semibold)).foregroundStyle(Color.rouge2).padding(.horizontal, 14).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).background(Color.rouge, in: RoundedRectangle(cornerRadius: 10)) } }
struct KPIs: View { let k: [[String]]
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(k.enumerated()), id: \.offset) { i, x in
                VStack(alignment: .leading, spacing: 0) { Text(x.first?.isEmpty == false ? x[0] : "–").font(.display(32)).contentTransition(.numericText()); Text(x.count > 1 ? x[1] : "").font(.text(15.5)).foregroundStyle(Color.brume) }
                    .lineLimit(2).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true).padding(.leading, i == 0 ? 0 : 12).frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .leading) { if i > 0 { Rectangle().fill(Color.trait).frame(width: 1.5) } }
            }
        }.animation(.snappy, value: k)
    }
}
/// Titre de section, avec un filet au-dessus et une info à droite.
struct Section2<T: View>: View {
    let t: String; var line: String?; var rule = true; let trailing: T
    init(_ t: String, line: String? = nil, rule: Bool = true, @ViewBuilder trailing: () -> T = { EmptyView() }) { self.t = t; self.line = line; self.rule = rule; self.trailing = trailing() }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if rule { Rectangle().fill(Color.carte2).frame(height: 1.5) }
            HStack(alignment: .center, spacing: 9) { if let line { LineBadge(line: line, size: 30) }; Text(t).font(.display(26)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader); Spacer(minLength: 6); trailing }
        }.padding(.top, rule ? 28 : 24).padding(.bottom, 10)
    }
}

struct PlansButton: View {
    let p: [Double]; var label = "Dans Plans"
    @Environment(\.openURL) private var open
    var body: some View { Button(label) { if let u = URL(string: "https://maps.apple.com/?daddr=\(p[0]),\(p[1])&dirflg=w") { open(u) } }.buttonStyle(BigButton(ghost: true)) }
}
struct ReportRow: View {
    @Environment(Night.self) private var night
    let id: String, label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.text(16)).foregroundStyle(Color.brume)
            HStack(spacing: 6) {
                ForEach(Array(["Ça passe", "Chargé", "Dense", "Bloqué"].enumerated()), id: \.offset) { i, t in
                    let on = night.reports[id] == i + 1, c = Color.level(i + 1)
                    Button { night.report(id, i + 1) } label: { Text(t).font(.text(15.5, on ? .bold : .semibold)).lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(on ? Color.noir : Color.email).padding(.horizontal, 3).frame(maxWidth: .infinity, minHeight: 48).background { RoundedRectangle(cornerRadius: 9).fill(c).overlay { if !on { RoundedRectangle(cornerRadius: 9).fill(Color.carte2).padding(.bottom, 4).clipShape(RoundedRectangle(cornerRadius: 9)) } } } }.buttonStyle(Press())
                }
            }
        }
    }
}
/// L'afficheur du quai : le prochain métro en grand.
struct TrainsRow: View {
    let t: Trains
    var body: some View {
        let rt = t.list.contains { $0.rt }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                LineBadge(line: t.line, size: 32)
                VStack(alignment: .leading, spacing: 0) { Text(t.at).font(.text(17, .bold)); Text("Direction \(t.dir)").font(.text(14.5)).foregroundStyle(Color.gris) }.lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                HStack(spacing: 6) { Circle().fill(rt ? Color.vert : Color.jaune).frame(width: 8, height: 8); Text(rt ? "En direct" : "Prévu") }.font(.text(14, .semibold)).foregroundStyle(Color.gris).fixedSize()
            }
            if t.list.isEmpty { Text("Plus de départ prévu ici.").foregroundStyle(Color.gris) }
            else {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(Array(t.list.prefix(4).enumerated()), id: \.element.id) { i, x in
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 3) { Text(x.w < 1 ? "À quai" : x.w < 60 ? "\(x.w)" : x.t).font(.display(i == 0 ? (x.w < 1 ? 38 : 48) : x.w < 1 ? 25 : 31)).contentTransition(.numericText()); if x.w >= 1, x.w < 60 { Text("min").font(.text(15, .semibold)) } }.foregroundStyle(Color.led)
                            Text(x.w < 60 ? x.t : "prévu").font(.text(14.5)).foregroundStyle(Color.gris)
                        }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading).layoutPriority(i == 0 ? 1 : 0).transition(.opacity)
                    }
                }.animation(.spring(duration: 0.5), value: t.list)
            }
        }
        .foregroundStyle(Color.email).padding(.horizontal, 15).padding(.top, 13).padding(.bottom, 14).background(Color(hex: "#08080B"), in: RoundedRectangle(cornerRadius: 12))
    }
}
struct BigCount: View {
    @Environment(Night.self) private var night
    let c: Count; var size: CGFloat = 84
    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 13) {
            Group {
                if night.preview == nil, c.to > night.minute { Text(timerInterval: Date.now...night.date(c.to), countsDown: true).monospacedDigit() }
                else { Text(plain).contentTransition(.numericText(countsDown: true)) }
            }.font(.display(size)).lineLimit(1).minimumScaleFactor(0.6).padding(.vertical, -size * 0.09)
            VStack(alignment: .leading, spacing: 0) { Text(c.label).foregroundStyle(Color.brume); Text(c.at).font(.display(28)) }.lineLimit(1).minimumScaleFactor(0.7)
        }
    }
    private var plain: String { let s = max(0, Int(((c.to - night.minute) * 60).rounded())); return s < 3600 ? String(format: "%02d:%02d", s / 60, s % 60) : String(format: "%d h %02d", s / 3600, s % 3600 / 60) }
}
/// La rame avance sur sa ligne.
struct RideBar: View {
    let p: Double, line: String
    var body: some View {
        GeometryReader { g in
            let x: CGFloat = max(46, g.size.width * CGFloat(p))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.carte2).frame(height: 8); Capsule().fill(Color.line(line)).frame(width: x - 8, height: 8)
                HStack(spacing: 3) { ForEach(0..<3, id: \.self) { _ in Rectangle().fill(Color.noir).frame(width: 8, height: 7) }; Circle().fill(Color.led).frame(width: 5, height: 5) }.frame(width: 50, height: 20).background(Color.email, in: RoundedRectangle(cornerRadius: 8)).offset(x: x - 46)
            }.frame(height: g.size.height)
        }.frame(height: 24).animation(.linear(duration: 1), value: p).accessibilityHidden(true)
    }
}
struct Head: View { let t: String; init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.display(34)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader) } }
struct Lede: View { let t: String; init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.text(18)).lineSpacing(2).fixedSize(horizontal: false, vertical: true) } }
struct Soft: View { let t: String; init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.text(17)).foregroundStyle(Color.brume).fixedSize(horizontal: false, vertical: true) } }
struct Small: View { let t: String; init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.text(15)).foregroundStyle(Color.brume).fixedSize(horizontal: false, vertical: true) } }
struct LinkButton: View { let t: String; let go: () -> Void; init(_ t: String, _ go: @escaping () -> Void) { self.t = t; self.go = go }
    var body: some View { Button(action: go) { Text(t).font(.text(16.5, .semibold)).underline(true, color: Color.trait).foregroundStyle(Color.brume).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 46).contentShape(Rectangle()) }.buttonStyle(Press()) } }

struct Fold<L: View, B: View>: View {
    @State private var open = false
    @ViewBuilder let label: L; @ViewBuilder let content: B
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle().fill(Color.carte2).frame(height: 1.5)
            Button { withAnimation(.spring(duration: 0.4, bounce: 0.1)) { open.toggle() } } label: { HStack(spacing: 12) { label.frame(maxWidth: .infinity, alignment: .leading); Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.brume).rotationEffect(.degrees(open ? 180 : 0)) }.padding(.vertical, 13).contentShape(Rectangle()) }.buttonStyle(.plain)
            if open { content.padding(.bottom, 20).transition(.opacity) }
        }.clipped()
    }
}
