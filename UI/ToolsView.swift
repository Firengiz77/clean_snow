import SwiftUI

/// Mağaza: alət alınır və ələ götürülür.
struct ToolsView: View {
    let campaign: Campaign

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    BalanceView(progress: campaign.progress)
                    ForEach(Tool.allCases) { row($0) }
                }
                .padding()
            }
            .navigationTitle("Alətlər")
            .navigationBarTitleDisplayMode(.inline)
            .closeButton()
        }
    }

    private func row(_ tool: Tool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(tool.name, systemImage: tool.symbol).font(.headline)
            Text(tool.detail).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            action(tool)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 16))
        .overlay { if campaign.progress.tool == tool { RoundedRectangle(cornerRadius: 16).stroke(.tint, lineWidth: 2) } }
    }

    @ViewBuilder private func action(_ tool: Tool) -> some View {
        switch campaign.progress.offer(tool) {
        case .owned where campaign.progress.tool == tool:
            Label("Əlindədir", systemImage: "checkmark").foregroundStyle(.tint).frame(minHeight: 34)
        case .owned:
            Button("Götür") { campaign.equip(tool) }.buttonStyle(.bordered).accessibilityLabel("\(tool.name): götür")
        case .affordable:
            Button("Al: \(tool.price) ₼") { campaign.buy(tool) }.buttonStyle(.borderedProminent).accessibilityLabel("\(tool.name): \(tool.price) manata al")
        case .missing(let amount):
            Text("\(tool.price) ₼ · daha \(amount) ₼ lazımdır").foregroundStyle(.orange).frame(minHeight: 34)
        }
    }
}

/// Dörd alət yan-yana: menyuda və gecənin ortasında eyni görünür. Alınmamış alət kilidlidir.
struct ToolRow: View {
    let progress: Progress
    let current: Tool
    let pick: (Tool) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Tool.allCases) { tile($0) }
        }
        .fixedSize(horizontal: false, vertical: true)
        // Dörd xana bir sıradadır: bundan iri yazı sığmır, adları VoiceOver oxuyur.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func tile(_ tool: Tool) -> some View {
        let isOwned = progress.tools.contains(tool), isCurrent = tool == current
        return Button { pick(tool) } label: {
            VStack(spacing: 4) {
                Image(systemName: isOwned ? tool.symbol : "lock.fill").font(.title3).frame(height: 26)
                Text(tool.name).font(.caption.bold())
                Text(isOwned ? tool.strength : "\(tool.price) ₼").font(.caption2).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 4)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 84, maxHeight: .infinity)
            .background(isCurrent ? AnyShapeStyle(.tint.opacity(0.45)) : AnyShapeStyle(.white.opacity(0.1)), in: .rect(cornerRadius: 12))
            .opacity(isOwned ? 1 : 0.85)
        }
        .buttonStyle(.plain)
        .disabled(!isOwned)
        .accessibilityLabel(isOwned ? "\(tool.name), \(tool.strength)" : "\(tool.name), kilidlidir, \(tool.price) manat")
        .accessibilityIdentifier("pick-\(tool.rawValue)")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

struct CollectionView: View {
    let progress: Progress

    private var known: Int { LostItemKind.allCases.count { progress.count($0) > 0 } }

    var body: some View {
        NavigationStack {
            List(LostItemKind.allCases, id: \.self) { kind in
                let count = progress.count(kind)
                HStack(spacing: 14) {
                    Image(systemName: count > 0 ? kind.symbol : "questionmark").font(.title2).frame(width: 36)
                        .foregroundStyle(count > 0 ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(count > 0 ? kind.name : "Hələ qarın altındadır").font(.headline).foregroundStyle(count > 0 ? .primary : .secondary)
                        if count > 0 { Text(kind.note).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 0)
                    if count > 1 { Text("×\(count)").monospacedDigit().foregroundStyle(.secondary) }
                }
                .accessibilityElement(children: .combine)
            }
            .navigationTitle("Tapılanlar \(known)/\(LostItemKind.allCases.count)")
            .navigationBarTitleDisplayMode(.inline)
            .closeButton()
        }
    }
}

struct StoryView: View {
    let pages: [NightPlan]
    let total: Int

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(pages) { PageView(number: $0.number, page: $0.story) }
                    if pages.count < total {
                        Text(pages.isEmpty ? "Qarda kiminsə izləri var. İlk gecəni bitir." : "İzlər davam edir…").foregroundStyle(.secondary).padding()
                    }
                }
                .padding()
            }
            .navigationTitle("Ayaq izləri \(pages.count)/\(total)")
            .navigationBarTitleDisplayMode(.inline)
            .closeButton()
        }
    }
}

/// Vərəqi bağlayan düymə: sürüşdürmə jesti olmadan da çıxmaq olur.
private struct CloseButton: ViewModifier {
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content.toolbar { ToolbarItem(placement: .confirmationAction) { Button("Bağla") { dismiss() } } }
    }
}

extension View {
    func closeButton() -> some View { modifier(CloseButton()) }
}
