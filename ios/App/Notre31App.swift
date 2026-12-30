import SwiftUI

@main struct Notre31App: App {
    @State private var night = Night.shared
    @Environment(\.scenePhase) private var phase
    init() { IntentBridge.next = { Night.shared.main() } }
    var body: some Scene {
        WindowGroup { RootView().environment(night).preferredColorScheme(.dark).tint(.email).onAppear { night.begin() } }
            .onChange(of: phase) { _, p in night.phase(p) }
    }
}
