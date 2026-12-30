import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main struct Notre31LiveBundle: WidgetBundle { var body: some Widget { NightLiveActivity() } }

typealias NightState = NightAttributes.ContentState

struct NightLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NightAttributes.self) { c in
            LockView(s: c.state).activityBackgroundTint(Color.nuit).activitySystemActionForegroundColor(Color.or)
        } dynamicIsland: { c in
            let s = c.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 9) {
                        StepIcon(s: s, size: 40)
                        if !s.over.isEmpty { Text(s.over).font(.fixedText(15, .bold)).foregroundStyle(Color.or).lineLimit(2).minimumScaleFactor(0.7).contentTransition(.numericText()) }
                    }.padding(.leading, 4).padding(.top, 2)
                }
                DynamicIslandExpandedRegion(.trailing) { TimeBlock(s: s, size: 20, align: .trailing).frame(maxWidth: 104, alignment: .trailing).padding(.trailing, 5).padding(.top, 3) }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(alignment: .center, spacing: 10) {
                            Text(s.warn ?? s.title).font(.fixedDisplay(17)).foregroundStyle(s.warn == nil ? Color.craie : Color.lanterne).lineLimit(2).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
                            NextButton(s: s, tick: s.title.count > 14).fixedSize()
                        }
                        NightLine(index: s.index, total: s.total, progress: s.progress).padding(.horizontal, -8)
                    }.padding(.horizontal, 5).padding(.top, 3)
                }
            } compactLeading: {
                StepIcon(s: s, size: 25, flat: true).padding(.leading, 1)
            } compactTrailing: {
                CompactTime(s: s)
            } minimal: {
                StepIcon(s: s, size: 25, flat: true)
            }
            .keylineTint(s.mood == "fire" ? Color.lanterne : Color.or)
        }
    }
}

struct StepIcon: View {
    let s: NightState; let size: CGFloat; var flat = false
    var body: some View {
        if let l = s.line { LineBadge(line: l, size: flat ? size * 0.92 : size) }
        else {
            Image(systemName: s.symbol).font(.system(size: size * (flat ? 0.64 : 0.46), weight: .bold)).rotationEffect(.degrees(s.angle ?? 0))
                .foregroundStyle(flat ? tint : Color.or2).frame(width: size, height: size).background { if !flat { Circle().fill(tint) } }
        }
    }
    var tint: Color { s.mood == "fire" ? .lanterne : s.mood == "home" ? .menthe : .or }
}

struct TitleBlock: View {
    let s: NightState; let size: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let w = s.warn { Text(w).font(.fixedText(14, .bold)).foregroundStyle(Color.lanterne).lineLimit(1) }
            else if !s.over.isEmpty { Text(s.over).font(.fixedText(15, .bold)).foregroundStyle(Color.or).lineLimit(1).contentTransition(.numericText()) }
            Text(s.title).font(.fixedDisplay(size)).foregroundStyle(Color.craie).lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
        }
    }
}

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
            Countdown(s: s).font(.fixedDisplay(size)).foregroundStyle(Color.craie).multilineTextAlignment(align == .trailing ? .trailing : .leading).lineLimit(1).minimumScaleFactor(0.6)
            Text(s.endLabel).font(.fixedText(13)).foregroundStyle(Color.brume).lineLimit(1).minimumScaleFactor(0.75)
        }
    }
}

struct CompactTime: View {
    let s: NightState
    var body: some View {
        Group {
            if s.angle != nil || s.symbol == "mappin" { Text(s.short).frame(maxWidth: 62) }
            else if s.clock == nil, let e = s.end, e > Date.now, e.timeIntervalSinceNow < 3540 { Text(timerInterval: Date.now...e, countsDown: true).monospacedDigit().multilineTextAlignment(.center).frame(width: 54) }
            else { Text(s.clock ?? s.short).frame(maxWidth: 62) }
        }
        .font(.fixedDisplay(13)).foregroundStyle(s.mood == "fire" ? Color.lanterne : Color.or).lineLimit(1).minimumScaleFactor(0.65)
    }
}

struct Facts: View {
    let s: NightState; var max = 3
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            ForEach(Array(s.facts.prefix(max).enumerated()), id: \.offset) { _, f in
                VStack(alignment: .leading, spacing: 0) {
                    Text(f.v).font(.fixedDisplay(14, false)).foregroundStyle(Color.craie).lineLimit(1)
                    Text(f.l).font(.fixedText(12)).foregroundStyle(Color.brume).lineLimit(1)
                }.minimumScaleFactor(0.75)
            }
        }
    }
}

struct NextButton: View {
    let s: NightState; var tick = false
    var body: some View {
        if !s.action.isEmpty {
            if tick {
                Button(intent: NextStepIntent()) { Image(systemName: "checkmark").font(.system(size: 16, weight: .heavy)).foregroundStyle(Color.or2).frame(width: 40, height: 40).background(Color.or, in: Circle()) }.buttonStyle(.plain).accessibilityLabel(s.action)
            } else { Button(intent: NextStepIntent()) { Text(s.action).font(.fixedText(15, .bold)).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(Color.or2).padding(.horizontal, 15).frame(height: 36).background(Color.or, in: Capsule()) }.buttonStyle(.plain) }
        }
    }
}

struct LockView: View {
    let s: NightState
    private var walking: Bool { s.angle != nil || s.symbol == "mappin" }
    /// En marchant, la consigne prend toute la largeur ; l'heure d'arrivée descend avec les autres chiffres.
    private var row: NightState {
        guard walking, let c = s.clock else { return s }
        var x = s; x.facts = [.init(v: c, l: s.endLabel)] + s.facts.prefix(s.action.count > 12 ? 1 : 2); return x
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                StepIcon(s: s, size: 46)
                TitleBlock(s: s, size: 17).frame(maxWidth: .infinity, alignment: .leading)
                if !walking { TimeBlock(s: s, size: 21).frame(width: 88, alignment: .trailing) }
            }
            NightLine(index: s.index, total: s.total, progress: s.progress).padding(.horizontal, -8)
            HStack(spacing: 10) { Facts(s: row, max: s.action.count > 12 ? 2 : 3); Spacer(minLength: 0); NextButton(s: s).fixedSize() }
        }
        .padding(.horizontal, 15).padding(.vertical, 13)
    }
}
