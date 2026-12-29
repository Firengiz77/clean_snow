import SwiftUI

struct RootView: View {
    @State private var settings = AppSettings()
    @State private var showsDebug = false
    @State private var showsSettings = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack(alignment: .topTrailing) {
            GameView(settings: settings, isActive: scenePhase == .active).ignoresSafeArea()
            VStack {
                Button { showsSettings = true } label: { Image(systemName: "gearshape.fill").padding() }
                    .accessibilityLabel("Ayarlar")
                #if DEBUG
                Button { showsDebug = true } label: { Image(systemName: "ladybug").padding() }
                    .accessibilityLabel("Sazlama")
                #endif
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showsSettings) { SettingsView(settings: settings) }
        .sheet(isPresented: $showsDebug) { DebugMenuView(settings: settings) }
    }
}
