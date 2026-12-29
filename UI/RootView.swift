import SwiftUI

struct RootView: View {
    @State private var settings = AppSettings()
    @State private var session = GameSession(rules: .launch)
    @State private var showsDebug = false
    @State private var showsSettings = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            GameView(session: session, settings: settings, isActive: scenePhase == .active).ignoresSafeArea()
            switch session.phase {
            case .menu: MenuView(start: session.startNight, openSettings: { showsSettings = true })
            case .playing, .morning: HUDView(session: session, openSettings: openSettings, openDebug: openDebug)
            case .result: if let result = session.result { ResultView(result: result, again: session.startNight) }
            }
            if session.isPaused, !showsSettings, !showsDebug {
                PauseView(resume: session.resume)
            }
        }
        .preferredColorScheme(.dark)
        .tint(.cyan)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { session.pause() }
        }
        .sheet(isPresented: $showsSettings) { SettingsView(settings: settings) }
        .sheet(isPresented: $showsDebug) { DebugMenuView(settings: settings) }
    }

    private func openSettings() { session.pause(); showsSettings = true }
    private func openDebug() { session.pause(); showsDebug = true }
}

private extension NightRules {
    /// DEBUG-da `-nightSeconds 10` arqumenti gecəni qısaldır (UI testləri üçün).
    static var launch: NightRules {
        var rules = NightRules()
        #if DEBUG
        let seconds = UserDefaults.standard.float(forKey: "nightSeconds")
        if seconds > 0 { rules.duration = seconds }
        #endif
        return rules
    }
}
