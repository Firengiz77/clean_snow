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
                Section {
                    Picker("Qrafika", selection: $settings.quality) {
                        ForEach(QualityChoice.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                } footer: {
                    Text("Avtomatik rejim telefonuna uyğun səviyyəni özü seçir, telefon qızanda isə yüngülləşdirir.")
                }
                Toggle("Səs", isOn: $settings.isSoundOn)
                Toggle("Titrəyiş", isOn: $settings.isHapticsOn)
            }
            .navigationTitle("Ayarlar")
            .closeButton()
        }
        .presentationDetents([.medium, .large])
    }
}
