import SwiftUI

struct MenuView: View {
    @Bindable var campaign: Campaign
    let start: () -> Void
    let openSettings: () -> Void
    @State private var sheet: Sheet?

    private enum Sheet: Identifiable { case tools, collection, story; var id: Self { self } }

    private var plan: NightPlan { campaign.plan }
    private var gate: Progress.Gate { campaign.progress.gate(plan) }

    var body: some View {
        FittingScroll {
            VStack(spacing: 14) {
                BalanceView(progress: campaign.progress)
                Spacer(minLength: 0)
                Text("Clean Snow").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                nights
                card
                Button(action: start) { Text("Gecəyə başla").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                    .disabled(gate != .open)
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    tile("Alətlər", campaign.progress.tool.symbol) { sheet = .tools }
                    tile("Tapılanlar", "shippingbox.fill") { sheet = .collection }
                    tile("Hekayə", "book.fill") { sheet = .story }
                    tile("Ayarlar", "gearshape.fill", action: openSettings)
                }
                // Dörd düymə bir sıradadır: bundan iri yazı sığmır, adları VoiceOver oxuyur.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
            .controlSize(.large)
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.55))
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .tools: ToolsView(campaign: campaign)
            case .collection: CollectionView(progress: campaign.progress)
            case .story: StoryView(pages: campaign.pages, total: campaign.plans.count)
            }
        }
    }

    private var nights: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(campaign.plans) { night in
                        NightChip(plan: night, stars: campaign.progress.stars[night.number, default: 0],
                                  isOpen: campaign.progress.gate(night) == .open, isSelected: night.number == campaign.selected) { campaign.selected = night.number }
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .onAppear { reader.scrollTo(campaign.selected, anchor: .center) }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            summary
            if gate == .open { ToolRow(progress: campaign.progress, current: campaign.progress.tool, pick: campaign.equip) }
        }
        .padding(16)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 18))
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Gecə \(plan.number) · \(plan.street.name)").font(.subheadline).foregroundStyle(.secondary)
            Text(plan.title).font(.title2.bold())
            Text(plan.news)
            switch gate {
            case .open: EmptyView()
            case .needsNight(let number):
                Label("Əvvəl \(number)-ci gecəni ən azı bir ulduzla bitir", systemImage: "lock.fill").foregroundStyle(.orange)
            case .needsRespect(let amount):
                Label("Bu küçə \(amount) hörmətlə açılır, səndə \(campaign.progress.respect) var. Tapdığın əşyaları sahibinə qaytar.", systemImage: "lock.fill")
                    .foregroundStyle(.orange)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func tile(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.title3).frame(height: 24)
                Text(title).font(.caption).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

struct BalanceView: View {
    let progress: Progress

    var body: some View {
        HStack(spacing: 18) {
            Label("\(progress.money) ₼", systemImage: "banknote.fill").accessibilityLabel("Pul: \(progress.money) manat").accessibilityIdentifier("money")
            Label("\(progress.respect)", systemImage: "heart.fill").accessibilityLabel("Hörmət: \(progress.respect)").accessibilityIdentifier("respect")
        }
        .font(.headline.monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.black.opacity(0.45), in: .capsule)
    }
}

private struct NightChip: View {
    let plan: NightPlan
    let stars: Int
    let isOpen: Bool
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(spacing: 4) {
                if isOpen { Text("\(plan.number)").font(.title3.bold()) } else { Image(systemName: "lock.fill") }
                HStack(spacing: 1) {
                    ForEach(0..<3, id: \.self) { Image(systemName: $0 < stars ? "star.fill" : "star") }
                }
                .font(.system(size: 9))
                .foregroundStyle(.yellow.opacity(isOpen ? 1 : 0.3))
            }
            .frame(width: 52, height: 54)
            .background(isSelected ? AnyShapeStyle(.tint.opacity(0.45)) : AnyShapeStyle(.ultraThinMaterial), in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .id(plan.number)
        .accessibilityLabel("Gecə \(plan.number), \(plan.title), \(isOpen ? "\(stars) ulduz" : "bağlıdır")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct PauseView: View {
    let resume: () -> Void
    let quit: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text("Fasilə").font(.title.bold()).accessibilityAddTraits(.isHeader)
            Button("Davam et", action: resume).buttonStyle(.borderedProminent)
            Button("Gecəni burax və menyuya qayıt", action: quit)
        }
        .controlSize(.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.6))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}
