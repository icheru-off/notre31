import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main struct Notre31LiveBundle: WidgetBundle { var body: some Widget { NightLiveActivity() } }

typealias NightState = NightAttributes.ContentState
extension NightState { var look: Skin { Skin.of(skin) } }

struct NightLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NightAttributes.self) { c in
            LockView(s: c.state).activityBackgroundTint(c.state.look.fond).activitySystemActionForegroundColor(Color.email)
        } dynamicIsland: { c in
            let s = c.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 9) {
                        MiniPlate(s: s, size: 44)
                        Text(s.dist ?? s.over).font(.fixedDisplay(24)).foregroundStyle(Color.email).lineLimit(1).minimumScaleFactor(0.5).contentTransition(.numericText())
                    }.padding(.leading, 3).padding(.top, 1)
                }
                DynamicIslandExpandedRegion(.trailing) { TimeBlock(s: s, size: 26, align: .trailing).frame(maxWidth: 108, alignment: .trailing).padding(.trailing, 5).padding(.top, 1) }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 9) {
                        HStack(spacing: 8) { NamePlate(s: s, height: 48).frame(maxWidth: .infinity); NextButton(s: s, tick: true) }
                        Ribbon(at: s.at, index: s.index, height: 8, dot: 15, round: true).padding(.horizontal, 6)
                    }.padding(.horizontal, 2).padding(.top, 2)
                }
            } compactLeading: {
                MiniPlate(s: s, size: 25).padding(.leading, 1)
            } compactTrailing: {
                CompactTime(s: s)
            } minimal: {
                MiniPlate(s: s, size: 25)
            }
            .keylineTint(s.look.plaque)
        }
    }
}

/// La plaque de gauche, en petit : la flèche, la ligne ou le pictogramme.
struct MiniPlate: View {
    let s: NightState; let size: CGFloat
    var body: some View {
        if let l = s.line { LineBadge(line: l, size: size) }
        else {
            Image(systemName: s.symbol).font(.system(size: size * 0.54, weight: .heavy)).rotationEffect(.degrees(s.angle ?? 0)).foregroundStyle(s.look.encre).frame(width: size, height: size)
                .background { RoundedRectangle(cornerRadius: size * 0.24).fill(s.look.plaque).overlay(RoundedRectangle(cornerRadius: size * 0.24).strokeBorder(s.look.encre.opacity(0.9), lineWidth: max(1, size * 0.045))) }
        }
    }
}

/// La plaque de droite : le nom à chercher des yeux.
struct NamePlate: View {
    let s: NightState; let height: CGFloat
    var body: some View {
        let k = s.look, warn = s.warn != nil
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Enamel(face: warn ? .rouge : k.plaque, ink: warn ? .rouge2 : k.encre, edge: warn ? Color(hex: "#B4231A") : k.bord, radius: 10, edgeWidth: 3)
                VStack(alignment: .leading, spacing: 0) {
                    if let w = s.warn { Text(w).font(.fixedText(15, .bold)).lineLimit(2).minimumScaleFactor(0.7) }
                    else {
                        Text(s.top).font(.fixedText(height > 54 ? 14 : 12, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        PlaqueName(name: s.name, caps: s.caps, width: g.size.width - 26, height: height - (height > 54 ? 32 : 25), top: height > 54 ? 32 : 26)
                    }
                }
                .foregroundStyle(warn ? Color.rouge2 : k.encre).padding(.horizontal, 13)
            }
        }.frame(height: height)
    }
}

/// Un compte à rebours vivant est dessiné par le système, pas par l'app : il lui faut une police du système.
extension Font { static func live(_ s: CGFloat) -> Font { .system(size: s, weight: .heavy).width(.compressed) } }

struct Countdown: View {
    let s: NightState
    var body: some View {
        if let c = s.clock { Text(c) }
        else if let e = s.end, e > Date.now { Text(timerInterval: Date.now...e, countsDown: true).monospacedDigit() }
        else { Text(s.short) }
    }
}

struct TimeBlock: View {
    let s: NightState; let size: CGFloat; var align: HorizontalAlignment = .trailing
    var body: some View {
        VStack(alignment: align, spacing: 0) {
            Countdown(s: s).font(.live(size)).foregroundStyle(Color.email).multilineTextAlignment(align == .trailing ? .trailing : .leading).lineLimit(1).minimumScaleFactor(0.6)
            Text(s.endLabel).font(.fixedText(13)).foregroundStyle(s.look.brume).lineLimit(1).minimumScaleFactor(0.75)
        }
    }
}

struct CompactTime: View {
    let s: NightState
    var body: some View {
        Group {
            if s.angle != nil || s.symbol == "mappin" { Text(s.short).frame(maxWidth: 62) }
            else if s.clock == nil, let e = s.end, e > Date.now, e.timeIntervalSinceNow < 3540 { Text(timerInterval: Date.now...e, countsDown: true).monospacedDigit().multilineTextAlignment(.center).frame(width: 48) }
            else { Text(s.clock ?? s.short).frame(maxWidth: 62) }
        }
        .font(.live(17)).foregroundStyle(Color.email).lineLimit(1).minimumScaleFactor(0.65)
    }
}

struct Facts: View {
    let s: NightState; var max = 3
    var body: some View {
        HStack(alignment: .top, spacing: 15) {
            ForEach(Array(s.facts.prefix(max).enumerated()), id: \.offset) { _, f in
                VStack(alignment: .leading, spacing: 0) {
                    Text(f.v).font(.fixedDisplay(22)).foregroundStyle(Color.email).lineLimit(1)
                    Text(f.l).font(.fixedText(12.5)).foregroundStyle(s.look.brume).lineLimit(1)
                }.minimumScaleFactor(0.7)
            }
        }
    }
}

struct NextButton: View {
    let s: NightState; var tick = false
    var body: some View {
        if !s.action.isEmpty {
            Button(intent: NextStepIntent()) {
                Group {
                    if tick { Image(systemName: "checkmark").font(.system(size: 18, weight: .heavy)).frame(width: 48, height: 48) }
                    else { Text(s.action).font(.fixedText(15.5, .bold)).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 14).frame(height: 40) }
                }.foregroundStyle(Color.noir).background(Color.email, in: RoundedRectangle(cornerRadius: 10))
            }.buttonStyle(.plain).accessibilityLabel(s.action)
        }
    }
}

struct LockView: View {
    let s: NightState
    private var walking: Bool { s.angle != nil || s.symbol == "mappin" }
    private var long: Bool { s.action.count > 13 }
    /// En marchant, l'heure d'arrivée rejoint les autres chiffres.
    private var row: NightState {
        guard walking, let c = s.clock else { return s }
        var x = s; x.facts = [.init(v: c, l: s.endLabel)] + s.facts.prefix(1); return x
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) { left.frame(width: 62, height: 62); NamePlate(s: s, height: 62) }
            Ribbon(at: s.at, index: s.index, height: 8, dot: 16, round: true).padding(.horizontal, 4)
            HStack(spacing: 14) {
                if walking { Facts(s: row, max: 2) } else { TimeBlock(s: s, size: 30, align: .leading).frame(width: 106, alignment: .leading); Facts(s: row, max: long ? 1 : 2) }
                Spacer(minLength: 0); NextButton(s: s).fixedSize()
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 13)
    }
    private var left: some View {
        ZStack {
            Enamel(face: .email, ink: .noir, edge: s.look.bord, radius: 10, edgeWidth: 3, gloss: false)
            if let l = s.line { LineBadge(line: l, size: 41) }
            else {
                VStack(spacing: 0) {
                    Image(systemName: s.symbol).font(.system(size: s.dist == nil ? 26 : 23, weight: .heavy)).rotationEffect(.degrees(s.angle ?? 0)).foregroundStyle(s.angle == nil ? Color.noir : s.look.plaque).frame(height: 28)
                    if let d = s.dist, !d.isEmpty { Text(d).font(.fixedDisplay(17)).foregroundStyle(Color.noir).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText()).padding(.horizontal, 7) }
                }
            }
        }
    }
}
