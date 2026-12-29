import SwiftUI

struct RootView: View {
    @State private var settings = AppSettings()
    @State private var showsDebug = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            GameView(visualStep: settings.visualStep).ignoresSafeArea()
            #if DEBUG
            Button { showsDebug = true } label: { Image(systemName: "ladybug").padding() }
                .accessibilityLabel("Sazlama")
            #endif
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showsDebug) { DebugMenuView(settings: settings) }
    }
}
