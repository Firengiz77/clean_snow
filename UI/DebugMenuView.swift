import SwiftUI

struct DebugMenuView: View {
    @Bindable var settings: AppSettings
    @Bindable var meter: PerformanceMeter

    var body: some View {
        NavigationStack {
            Form {
                Section("Vizual addım") {
                    Stepper("VISUAL_STEP: \(settings.visualStep)", value: $settings.visualStep, in: AppSettings.visualStepRange)
                        .accessibilityIdentifier("visualStep")
                }
                Section {
                    Toggle("Ölçü ekranda", isOn: $meter.isOn)
                    if meter.isOn {
                        Text(meter.report).font(.footnote.monospaced())
                        Button("Nəticəni kopyala") { UIPasteboard.general.string = meter.report }
                        Button("Ölçünü sıfırla", role: .destructive) { meter.restart() }
                    }
                } header: {
                    Text("Ölçü")
                } footer: {
                    Text("Yalnız oyun gedərkən ölçülür. Dəqiq nəticə üçün tətbiqi Release build ilə işə sal.")
                }
            }
            .navigationTitle("Sazlama")
        }
        .presentationDetents([.medium, .large])
    }
}
