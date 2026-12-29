import SwiftUI
import UIKit

struct PreviewBar: View {
    @Environment(Night.self) private var night
    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text("Aperçu à ").font(.text(16)).foregroundStyle(Color.brume) + Text(night.view?.now ?? "").font(.display(16, false))
                Spacer()
                Button(night.playing ? "Pause" : "Jouer la soirée") { night.play() }.font(.text(15, .bold)).foregroundStyle(Color.or2).padding(.horizontal, 17).frame(height: 40).background(Color.or, in: Capsule()).buttonStyle(.plain)
            }
            Slider(value: Binding(get: { night.preview ?? 0 }, set: { night.setPreview($0) }), in: -300...110).accessibilityLabel("Heure simulée")
            Text(caption).font(.text(14)).foregroundStyle(Color.brume).frame(maxWidth: .infinity, alignment: .leading)
        }.card()
    }
    private var caption: String {
        if night.isNight { return "Vous regardez une autre heure que maintenant." }
        let j = Int(((midnight - 86400 - night.now.timeIntervalSince1970) / 86400).rounded(.up))
        return (j == 1 ? "C'est demain. " : j > 1 ? "C'est dans \(j) jours. " : "") + "En direct dès le 31 à 17 h."
    }
}

struct LevelTag: View {
    let n: Int, t: String
    var body: some View {
        HStack(spacing: 7) { HStack(spacing: 2.5) { ForEach(1..<5) { i in RoundedRectangle(cornerRadius: 2.5).fill(i <= n ? Color.level(n) : Color.trait).frame(width: 8, height: 15) } }; Text(t).font(.text(17, .semibold)) }
            .fixedSize().accessibilityElement(children: .ignore).accessibilityLabel("Affluence : \(t)")
    }
}
struct RiskNote: View { let r: Risk
    var body: some View { VStack(alignment: .leading, spacing: 0) { Text(r.t).font(.text(17, .bold)); Text(r.why).font(.text(17)) }.padding(.leading, 12).overlay(alignment: .leading) { Rectangle().fill([Color.menthe, .menthe, .or, .lanterne][max(0, min(3, r.k))]).frame(width: 4) } } }
struct WarnNote: View { let t: String
    var body: some View { Text(t).font(.text(17, .semibold)).foregroundStyle(Color(hex: "#3B0D06")).padding(14).frame(maxWidth: .infinity, alignment: .leading).background(Color.lanterne, in: RoundedRectangle(cornerRadius: 16)) } }
struct KPIs: View { let k: [[String]]
    var body: some View { HStack(alignment: .top, spacing: 10) { ForEach(Array(k.enumerated()), id: \.offset) { _, x in VStack(alignment: .leading, spacing: 1) { Text(x.first?.isEmpty == false ? x[0] : "–").font(.display(18)).contentTransition(.numericText()); Text(x.count > 1 ? x[1] : "").font(.text(15)).foregroundStyle(Color.brume) }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading) } }.animation(.snappy, value: k) } }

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
            HStack(spacing: 7) {
                ForEach(Array(["Ça passe", "Chargé", "Dense", "Bloqué"].enumerated()), id: \.offset) { i, t in
                    let on = night.reports[id] == i + 1
                    Button { night.report(id, i + 1) } label: { Text(t).font(.text(15, .bold)).lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(on ? Color.nuit : Color.craie).frame(maxWidth: .infinity, minHeight: 46).background(on ? Color.level(i + 1) : Color.carte2, in: RoundedRectangle(cornerRadius: 14)).overlay(alignment: .bottom) { Capsule().fill(Color.level(i + 1)).frame(height: 3).padding(.horizontal, 14).padding(.bottom, 5).opacity(on ? 0 : 1) } }.buttonStyle(.plain)
                }
            }
        }
    }
}
struct TrainsRow: View {
    let t: Trains
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) { LineBadge(line: t.line, size: 30); Text(t.at).font(.display(20)) }
            Text("Direction \(t.dir)").font(.text(15)).foregroundStyle(Color.brume)
            if t.list.isEmpty { Text("Plus de départ prévu ici.").foregroundStyle(Color.brume) }
            else {
                HStack(spacing: 8) {
                    ForEach(Array(t.list.prefix(4).enumerated()), id: \.element.id) { i, x in
                        VStack(spacing: 1) { Text(x.w < 1 ? "À quai" : x.w < 60 ? "\(x.w) min" : x.t).font(.display(16)).contentTransition(.numericText()); Text(x.w < 60 ? x.t : "prévu").font(.text(14)).foregroundStyle(Color.brume) }
                            .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).padding(.vertical, 9).padding(.horizontal, 4).background(i == 0 ? Color.carte2 : Color.carte, in: RoundedRectangle(cornerRadius: 14)).transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
                    }
                }.animation(.spring(duration: 0.5), value: t.list)
                let rt = t.list.contains { $0.rt }
                HStack(spacing: 7) { Circle().fill(rt ? Color.menthe : Color.or).frame(width: 8, height: 8); Text(rt ? "En direct" : "Horaires prévus").font(.text(15)).foregroundStyle(Color.brume) }
            }
        }
    }
}
struct BigCount: View {
    @Environment(Night.self) private var night
    let c: Count; var size: CGFloat = 46; var stacked = false
    var body: some View {
        let time = Group {
            if night.preview == nil, c.to > night.minute { Text(timerInterval: Date.now...night.date(c.to), countsDown: true).monospacedDigit() }
            else { Text(plain).contentTransition(.numericText(countsDown: true)) }
        }.font(.display(size)).tracking(-size * 0.03).lineLimit(1).minimumScaleFactor(0.6)
        if stacked { VStack(spacing: 0) { time; Text(c.label).font(.text(18)).foregroundStyle(Color.brume) } }
        else { HStack(alignment: .bottom, spacing: 14) { time; VStack(alignment: .leading, spacing: 0) { Text(c.label).foregroundStyle(Color.brume); Text(c.at).font(.text(18, .bold)) }.padding(.bottom, 6) } }
    }
    private var plain: String { let s = max(0, Int(((c.to - night.minute) * 60).rounded())); return s < 3600 ? String(format: "%02d:%02d", s / 60, s % 60) : String(format: "%d h %02d", s / 3600, s % 3600 / 60) }
}
struct Head: View { let t: String; init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.display(27)).tracking(-0.9).lineSpacing(-2).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader) } }
struct Sub: View { let t: String; init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.display(20)).tracking(-0.4).padding(.top, 30).padding(.bottom, 10).accessibilityAddTraits(.isHeader) } }
struct Soft: View { let t: String; init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.text(18)).foregroundStyle(Color.brume).fixedSize(horizontal: false, vertical: true) } }

struct Fold<L: View, B: View>: View {
    @State private var open = false
    @ViewBuilder let label: L; @ViewBuilder let content: B
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { withAnimation(.spring(duration: 0.4, bounce: 0.15)) { open.toggle() } } label: { HStack(spacing: 10) { label.frame(maxWidth: .infinity, alignment: .leading); Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.brume).rotationEffect(.degrees(open ? 180 : 0)) }.contentShape(Rectangle()) }.buttonStyle(.plain)
            if open { content.transition(.opacity) }
        }.card().clipped()
    }
}
