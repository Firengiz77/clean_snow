import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings

    var body: some View {
        NavigationStack {
            Form {
                Toggle("Səs", isOn: $settings.isSoundOn)
                Toggle("Titrəyiş", isOn: $settings.isHapticsOn)
            }
            .navigationTitle("Ayarlar")
        }
        .presentationDetents([.medium])
    }
}
