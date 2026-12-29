import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings

    var body: some View {
        NavigationStack {
            Form {
                Picker("Kamera", selection: $settings.isFirstPerson) {
                    Text("Gözdən").tag(true)
                    Text("Yuxarıdan").tag(false)
                }
                Toggle("Səs", isOn: $settings.isSoundOn)
                Toggle("Titrəyiş", isOn: $settings.isHapticsOn)
            }
            .navigationTitle("Ayarlar")
            .closeButton()
        }
        .presentationDetents([.medium])
    }
}
