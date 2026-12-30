import SwiftUI

extension EnvironmentValues {
    /// Düymənin səsi: qar xırtıltısı və balaca zəng.
    @Entry var chime: @MainActor () -> Void = {}
}

/// Səsli düymə.
struct ChimeButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label
    @Environment(\.chime) private var chime

    var body: some View {
        Button { chime(); action() } label: { label }
    }
}

extension ChimeButton where Label == Text {
    init(_ title: String, action: @escaping () -> Void) { self.init(action: action) { Text(title) } }
}

extension Color {
    /// Menyudakı lövhələrin rəngləri.
    static let cream = Color(red: 1, green: 0.95, blue: 0.84)
    static let board = Color(red: 0.05, green: 0.11, blue: 0.24)
    static let lamplight = Color(red: 1, green: 0.78, blue: 0.42)
}

/// Səhnədəki lövhələrə oxşayan panel: tünd mavi taxta, krem yazı.
struct Board<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .font(.system(.body, design: .rounded))
            .foregroundStyle(Color.cream)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color.board.opacity(0.93), in: .rect(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(Color.cream.opacity(0.22), lineWidth: 1.5) }
    }
}

/// Panel məzmunu qədərdir; iri şriftdə ekranın yarısından çoxunu tutmur, sürüşür.
struct BoardDock<Content: View>: View {
    var share: CGFloat = 0.5
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            Board { content }
            ScrollView { Board { content } }.scrollIndicators(.hidden)
        }
        .containerRelativeFrame(.vertical, alignment: .bottom) { height, _ in height * share }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }
}

struct BoardButton: ButtonStyle {
    var isMain = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 18)
            .frame(minHeight: 46)
            .foregroundStyle(isMain ? Color.board : Color.cream)
            .background(isMain ? Color.lamplight : Color.cream.opacity(0.14), in: .capsule)
            .opacity(isEnabled ? configuration.isPressed ? 0.7 : 1 : 0.4)
            .contentShape(.capsule)
    }
}

/// Bir neçə seçimdən biri.
struct BoardPicker<Value: Hashable>: View {
    let title: String
    let options: [(name: String, value: Value)]
    @Binding var selection: Value

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(Color.cream.opacity(0.75))
            HStack(spacing: 6) {
                ForEach(options, id: \.value) { option in
                    let isOn = option.value == selection
                    ChimeButton { selection = option.value } label: {
                        Text(option.name).font(.system(.subheadline, design: .rounded).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
                            .padding(.horizontal, 4)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(isOn ? Color.board : Color.cream)
                            .background(isOn ? Color.lamplight : Color.cream.opacity(0.12), in: .rect(cornerRadius: 12))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title): \(option.name)")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
    }
}

/// Bölmənin üstü: solda pul və hörmət (lazımdırsa), sağda bağlayan düymə.
struct SectionBar<Leading: View>: View {
    let close: () -> Void
    @ViewBuilder let leading: Leading

    var body: some View {
        HStack {
            leading
            Spacer(minLength: 8)
            ChimeButton(action: close) { Text("Bağla") }.buttonStyle(BoardBarButton())
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }
}

private struct BoardBarButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(Color.cream)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(Color.board.opacity(configuration.isPressed ? 0.7 : 0.9), in: .capsule)
    }
}
