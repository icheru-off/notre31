import ActivityKit
import Foundation

/// Une seule Live Activity à la fois, mise à jour seulement quand quelque chose change.
@MainActor final class LiveCenter {
    static let shared = LiveCenter()
    private var activity: Activity<NightAttributes>?
    private var last: NightAttributes.ContentState?, lastAt = Date.distantPast
    private var muted = false              // retirée à la main : on ne la remet pas
    var available: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }
    var running: Bool { activity.map { $0.activityState == .active || $0.activityState == .stale } ?? false }

    /// Au lancement : reprend l'activité en cours ou nettoie celles qui traînent.
    func adopt(guiding: Bool) {
        let all = Activity<NightAttributes>.activities
        if guiding { activity = activity ?? all.first; for a in all where a.id != activity?.id { Task { await a.end(nil, dismissalPolicy: .immediate) } } }
        else { for a in all { Task { await a.end(nil, dismissalPolicy: .immediate) } } }
    }
    func start(_ s: NightAttributes.ContentState, asked: Bool = false) {
        if asked { muted = false }
        guard available, !muted else { return }
        if running { update(s, alert: false); return }
        for a in Activity<NightAttributes>.activities { Task { await a.end(nil, dismissalPolicy: .immediate) } }
        do { activity = try Activity.request(attributes: NightAttributes(name: "31 décembre"), content: .init(state: s, staleDate: nil), pushType: nil); last = s; lastAt = .now } catch { NSLog("N31 activité : %@", error.localizedDescription) }
    }
    func update(_ s: NightAttributes.ContentState, alert: Bool) {
        guard let a = activity else { start(s); return }
        if a.activityState == .dismissed { muted = true; activity = nil; return }
        guard running else { activity = nil; start(s); return }
        if !alert, let l = last, same(l, s), Date.now.timeIntervalSince(lastAt) < 60 { return }
        last = s; lastAt = .now
        let cfg = alert ? AlertConfiguration(title: LocalizedStringResource(stringLiteral: s.title), body: LocalizedStringResource(stringLiteral: s.over.isEmpty ? s.endLabel : s.over), sound: .default) : nil
        Task { await a.update(.init(state: s, staleDate: nil), alertConfiguration: cfg) }
    }
    func end() { guard let a = activity else { return }; activity = nil; last = nil; Task { await a.end(nil, dismissalPolicy: .immediate) } }

    /// Une date qui bouge de moins de 20 s ne mérite pas une mise à jour.
    private func same(_ a: NightAttributes.ContentState, _ b: NightAttributes.ContentState) -> Bool {
        var x = a, y = b; let d = abs((a.end ?? .distantPast).timeIntervalSince(b.end ?? .distantPast)); if (a.end == nil) == (b.end == nil), d < 20 { x.end = nil; y.end = nil }
        x.start = nil; y.start = nil; if abs(x.progress - y.progress) < 0.04 { x.progress = 0; y.progress = 0 }; if abs(x.at - y.at) < 0.008 { x.at = 0; y.at = 0 }
        return x == y
    }
}
