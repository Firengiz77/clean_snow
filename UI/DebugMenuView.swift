import SwiftUI

struct DebugMenuView: View {
    @Bindable var settings: AppSettings

    var body: some View {
        NavigationStack {
            Form {
                Section("Vizual addım") {
                    Stepper("VISUAL_STEP: \(settings.visualStep)", value: $settings.visualStep, in: AppSettings.visualStepRange)
                        .accessibilityIdentifier("visualStep")
                }
            }
            .navigationTitle("Sazlama")
        }
        .presentationDetents([.medium])
    }
}
