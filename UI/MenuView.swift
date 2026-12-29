import SwiftUI

struct MenuView: View {
    let start: () -> Void
    let openSettings: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Text("Səhərə qədər").font(.largeTitle.bold())
            Text("Saat 04:00. Küçə qar altındadır.").foregroundStyle(.secondary)
            Spacer()
            Button(action: start) { Text("Gecəyə başla").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent)
            Button("Ayarlar", action: openSettings)
        }
        .controlSize(.large)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.55))
    }
}

struct PauseView: View {
    let resume: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text("Fasilə").font(.title.bold())
            Button("Davam et", action: resume).buttonStyle(.borderedProminent).controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.6))
    }
}

struct ResultView: View {
    let result: NightResult
    let again: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text("Səhər açıldı").font(.title.bold())
            HStack {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: i < result.stars ? "star.fill" : "star")
                }
            }
            .font(.largeTitle)
            .foregroundStyle(.yellow)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(result.stars) ulduz")
            VStack(spacing: 10) {
                LabeledContent("Təmizlənib", value: "\(result.percent)%")
                LabeledContent("Pul", value: "\(result.money) ₼")
                LabeledContent("Hörmət", value: "\(result.respect)")
            }
            .font(.title3)
            Text(result.someoneSlipped ? "Qarlı yerdə biri sürüşdü." : "Hamı təmiz yolla rahat keçdi.")
                .foregroundStyle(.secondary)
            Button(action: again) { Text("Yenidən").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .padding(28)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 24))
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.45))
    }
}
