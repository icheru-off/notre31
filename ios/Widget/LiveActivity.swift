import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main struct Notre31LiveBundle: WidgetBundle { var body: some Widget { NightLiveActivity() } }

typealias NightState = NightAttributes.ContentState
extension NightState {
    var tint: Tint { Tint.mood(skin) }
    var walking: Bool { angle != nil || symbol == "mappin" }
    /// L'objet 3D du moment, quand il n'y a ni flèche ni ligne.
    var object: String? { angle != nil || line != nil ? nil : ["resto": "bol", "gate": "portique", "place": "repere", "show": "arc", "home": "immeuble", "go": "repere", "back": "repere", "rdv": "metro", "corr": "metro"][step] }
}

struct NightLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NightAttributes.self) { c in
            LockView(s: c.state).activityBackgroundTint(Color.fond).activitySystemActionForegroundColor(.white)
        } dynamicIsland: { c in
            let s = c.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 9) {
                        Mark(s: s, size: 46)
                        Text(s.dist ?? (s.line == nil ? "" : s.over)).font(.n(s.dist == nil ? 17 : 22)).tracking(-0.6).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.5).contentTransition(.numericText())
                    }.padding(.leading, 2)
                }
                DynamicIslandExpandedRegion(.trailing) { TimeBlock(s: s, size: 26, align: .trailing).frame(maxWidth: 112, alignment: .trailing).padding(.trailing, 4) }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 8) { NameTile(s: s).frame(height: 62); NextButton(s: s) }.padding(.top, 4)
                }
            } compactLeading: {
                Mark(s: s, size: 25).padding(.leading, 1)
            } compactTrailing: {
                CompactTime(s: s)
            } minimal: {
                Mark(s: s, size: 25)
            }
            .keylineTint(s.tint.bg)
        }
    }
}

/// Petite tuile de couleur : la flèche, la ligne ou l'objet du moment.
struct Mark: View {
    let s: NightState; let size: CGFloat
    var body: some View {
        let r = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        if let l = s.line { LineBadge(line: l, size: size) }
        else if let o = s.object, size > 30 { Image(o).resizable().scaledToFit().padding(size * 0.05).frame(width: size, height: size).background(s.tint.bg, in: r) }
        else { Image(systemName: s.symbol).font(.system(size: size * 0.54, weight: .heavy)).rotationEffect(.degrees(s.angle ?? 0)).foregroundStyle(s.tint.ink).frame(width: size, height: size).background(s.tint.bg, in: r) }
    }
}

/// La tuile du nom : la rue, la station ou l'endroit à chercher.
struct NameTile: View {
    let s: NightState
    var body: some View {
        let warn = s.warn != nil, k = warn ? Tint.of("coral") : s.tint
        VStack(alignment: .leading, spacing: 1) {
            if let w = s.warn { Text(w).font(.n(15, .semi)).lineLimit(2).minimumScaleFactor(0.75) }
            else { Text(s.top).font(.n(13, .semi)).foregroundStyle(k.soft).lineLimit(1).minimumScaleFactor(0.75); Text(s.name).font(.n(21)).tracking(-0.8).lineLimit(1).minimumScaleFactor(0.55) }
        }
        .foregroundStyle(k.ink).padding(.horizontal, 15).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).background(k.bg, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// Un compte à rebours vivant est dessiné par le système, pas par l'app : il lui faut une police du système.
extension Font { static func live(_ s: CGFloat) -> Font { .system(size: s, weight: .heavy) } }

struct Remaining: View {
    let s: NightState
    var body: some View {
        if let c = s.clock { Text(c) }
        else if let e = s.end, e > Date.now { Text(timerInterval: Date.now...e, countsDown: true).monospacedDigit() }
        else { Text(s.short) }
    }
}
struct TimeBlock: View {
    let s: NightState; let size: CGFloat; var align: HorizontalAlignment = .trailing; var ink: Color = .white; var soft: Color = .doux
    var body: some View {
        VStack(alignment: align, spacing: 0) {
            Remaining(s: s).font(.live(size)).foregroundStyle(ink).multilineTextAlignment(align == .trailing ? .trailing : .leading).lineLimit(1).minimumScaleFactor(0.5)
            Text(s.endLabel).font(.n(13, .medium)).foregroundStyle(soft).lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}
struct CompactTime: View {
    let s: NightState
    var body: some View {
        Group {
            if s.walking { Text(s.short).frame(maxWidth: 62) }
            else if s.clock == nil, let e = s.end, e > Date.now, e.timeIntervalSinceNow < 3540 { Text(timerInterval: Date.now...e, countsDown: true).monospacedDigit().multilineTextAlignment(.trailing).frame(width: 52) }
            else { Text(s.clock ?? s.short).frame(maxWidth: 62) }
        }
        .font(.live(15)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
    }
}
struct FactTile: View {
    let f: NightAttributes.Fact
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { Text(f.v).font(.n(19)).tracking(-0.7).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.5); Text(f.l).font(.n(12, .medium)).foregroundStyle(Color.doux).lineLimit(1).minimumScaleFactor(0.65) }
            .padding(.horizontal, 11).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).background(Color.tuile, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
struct NextButton: View {
    let s: NightState; var size: CGFloat = 62
    var body: some View {
        if !s.action.isEmpty {
            Button(intent: NextStepIntent()) { Image(systemName: "checkmark").font(.system(size: 21, weight: .heavy)).foregroundStyle(Color.fond).frame(width: size, height: size).background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous)) }.buttonStyle(.plain).accessibilityLabel(s.action)
        }
    }
}

/// Écran verrouillé : deux rangées de tuiles.
struct LockView: View {
    let s: NightState
    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous).fill(s.line == nil ? s.tint.bg : Color.tuile)
                    if let l = s.line { LineBadge(line: l, size: 44) }
                    else if let o = s.object { Image(o).resizable().scaledToFit().padding(4) }
                    else { VStack(spacing: 0) { Image(systemName: s.symbol).font(.system(size: s.dist == nil ? 30 : 25, weight: .heavy)).rotationEffect(.degrees(s.angle ?? 0)).frame(height: 30); if let d = s.dist, !d.isEmpty { Text(d).font(.n(17)).tracking(-0.5).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText()).padding(.horizontal, 5) } }.foregroundStyle(s.tint.ink) }
                }.frame(width: 70)
                NameTile(s: s)
            }.frame(height: 66)
            HStack(spacing: 7) {
                TimeBlock(s: s, size: s.walking ? 24 : 27, align: .leading, ink: .fond, soft: Color(hex: "#3B3C4C")).padding(.horizontal, 12).frame(maxHeight: .infinity, alignment: .leading).frame(width: s.walking ? 96 : 126, alignment: .leading).background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                ForEach(Array(s.facts.prefix(s.walking ? 2 : 1).enumerated()), id: \.offset) { _, f in FactTile(f: f) }
                NextButton(s: s, size: 54).fixedSize()
            }.frame(height: 54)
        }.padding(12)
    }
}
