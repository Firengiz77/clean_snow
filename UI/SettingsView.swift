import SwiftUI

/// Ayarlar lövhəsi. Menyuda poçt qutusunun yanında, gecənin ortasında fasilənin üstündə açılır.
struct SettingsBoard: View {
    @Bindable var settings: AppSettings

    var body: some View {
        BoardPicker(title: "Kamera", options: [("Gözdən", true), ("Yuxarıdan", false)], selection: $settings.isFirstPerson)
        BoardPicker(title: "Qrafika", options: QualityChoice.allCases.map { ($0.name, $0) }, selection: $settings.quality)
        Text("Avtomatik rejim telefonuna uyğun səviyyəni özü seçir, telefon qızanda isə yüngülləşdirir.")
            .font(.system(.caption, design: .rounded)).foregroundStyle(Color.cream.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
        VStack(spacing: 4) {
            toggle("Musiqi", "music.note", $settings.isMusicOn)
            toggle("Effektlər", "speaker.wave.2.fill", $settings.isSoundOn)
            toggle("Titrəyiş", "iphone.radiowaves.left.and.right", $settings.isHapticsOn)
        }
    }

    private func toggle(_ title: String, _ symbol: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) { Label(title, systemImage: symbol).font(.system(.body, design: .rounded).weight(.semibold)) }
            .tint(.lamplight)
            .frame(minHeight: 42)
    }
}

/// Gecənin ortasında ayarlar.
struct SettingsOverlay: View {
    let settings: AppSettings
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            SectionBar(close: close) { Text("Ayarlar").font(.system(.title2, design: .rounded).bold()).foregroundStyle(Color.cream).accessibilityAddTraits(.isHeader) }
            Spacer(minLength: 0)
            BoardDock(share: 0.75) { SettingsBoard(settings: settings) }
        }
        .background { Color.black.opacity(0.6).ignoresSafeArea() }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}
