import SwiftUI

/// Qaraj: alət divardan seçilir, alınır və ələ götürülür.
struct ToolsSection: View {
    let campaign: Campaign
    let state: MenuState

    private var tool: Tool { state.tool }

    var body: some View {
        BoardDock(share: 0.4) {
            Label(tool.name, systemImage: tool.symbol).font(.system(.title3, design: .rounded).bold())
            Text(tool.detail).font(.system(.subheadline, design: .rounded)).foregroundStyle(Color.cream.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            action
        }
    }

    @ViewBuilder private var action: some View {
        switch campaign.progress.offer(tool) {
        case .owned where campaign.progress.tool == tool:
            Label("Əlindədir", systemImage: "checkmark").font(.system(.headline, design: .rounded)).foregroundStyle(Color.lamplight).frame(minHeight: 46)
        case .owned:
            ChimeButton("Götür") { campaign.equip(tool) }.buttonStyle(BoardButton(isMain: true)).accessibilityLabel("\(tool.name): götür")
        case .affordable:
            ChimeButton("Al: \(tool.price) ₼") { campaign.buy(tool) }.buttonStyle(BoardButton(isMain: true)).accessibilityLabel("\(tool.name): \(tool.price) manata al")
        case .missing(let amount):
            Text("\(tool.price) ₼ · daha \(amount) ₼ lazımdır").font(.system(.headline, design: .rounded)).foregroundStyle(Color.lamplight).frame(minHeight: 46)
        }
    }

    /// Alətin altındakı yazı: adı, alınmayıbsa qiyməti.
    static func tag(_ tool: Tool, _ progress: Progress) -> String { progress.tools.contains(tool) ? tool.name : "\(tool.name) · \(tool.price) ₼" }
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
        return ChimeButton { pick(tool) } label: {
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

/// Qutu: tapılan əşyanın hekayəsi, tapılmayanın yerində qar topası.
struct CollectionSection: View {
    let progress: Progress
    let state: MenuState

    private var known: Int { LostItemKind.allCases.count { progress.count($0) > 0 } }

    var body: some View {
        BoardDock(share: 0.4) {
            Text("Tapılanlar \(known)/\(LostItemKind.allCases.count)").font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(Color.lamplight)
                .accessibilityAddTraits(.isHeader)
            if let kind = state.item, progress.count(kind) > 0 {
                HStack(alignment: .firstTextBaseline) {
                    Text(kind.name).font(.system(.title3, design: .rounded).bold())
                    Spacer()
                    if progress.count(kind) > 1 { Text("×\(progress.count(kind))").monospacedDigit().foregroundStyle(Color.cream.opacity(0.75)) }
                }
                Text(kind.note).fixedSize(horizontal: false, vertical: true)
            } else if state.item != nil {
                Text("Hələ qarın altındadır").font(.system(.title3, design: .rounded).bold())
                Text("Bu əşya küçələrin birində itib. Qarı kürüyəndə qarşına çıxacaq.").fixedSize(horizontal: false, vertical: true)
            } else {
                Text(known == 0 ? "Qutu hələ boşdur. Qarın altından çıxan əşyalar bura yığılır." : "Hekayəsini oxumaq üçün əşyaya toxun.").fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Ayaq izlərinin hekayəsi, oxunmuş gecələr ardıcıllıqla.
struct StoryOverlay: View {
    let pages: [NightPlan]
    let total: Int
    let close: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            SectionBar(close: close) {
                Text("Ayaq izləri \(pages.count)/\(total)").font(.system(.title2, design: .rounded).bold()).foregroundStyle(Color.cream).accessibilityAddTraits(.isHeader)
            }
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(pages) { PageView(number: $0.number, page: $0.story) }
                    if pages.count < total {
                        Text(pages.isEmpty ? "Qarda kiminsə izləri var. İlk gecəni bitir." : "İzlər davam edir…").foregroundStyle(Color.cream.opacity(0.7)).padding()
                    }
                }
                .font(.system(.body, design: .rounded))
                .foregroundStyle(Color.cream)
                .padding(14)
            }
        }
        .background { Color.board.opacity(0.94).ignoresSafeArea() }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}
