import SwiftUI

/// Gecələrin xəritəsi: seçilən evin gecəsi, qıfılı və hekayə. Evlərin özü səhnədədir.
struct NightsSection: View {
    @Bindable var campaign: Campaign
    let start: () -> Void
    let openStory: () -> Void

    private var plan: NightPlan { campaign.plan }
    private var gate: Progress.Gate { campaign.progress.gate(plan) }

    var body: some View {
        // Kiçik ekranda alətlər yığışır ki, evlər panelin altında qalmasın.
        ViewThatFits(in: .vertical) {
            Board { content(showsTools: true) }
            Board { content(showsTools: false) }
            ScrollView { Board { content(showsTools: false) } }.scrollIndicators(.hidden)
        }
        .containerRelativeFrame(.vertical, alignment: .bottom) { height, _ in height * 0.46 }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }

    @ViewBuilder private func content(showsTools: Bool) -> some View {
        summary
        if showsTools, gate == .open { ToolRow(progress: campaign.progress, current: campaign.progress.tool, pick: campaign.equip).tint(.lamplight) }
        HStack(spacing: 10) {
            ChimeButton(action: start) { Text("Gecəyə başla").frame(maxWidth: .infinity) }.buttonStyle(BoardButton(isMain: true)).disabled(gate != .open)
            ChimeButton("Hekayə", action: openStory).buttonStyle(BoardButton())
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Gecə \(plan.number) · \(plan.title)").font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(Color.lamplight)
            Text(plan.street.name).font(.system(.title3, design: .rounded).bold())
            switch gate {
            case .open: Text(plan.news).font(.system(.subheadline, design: .rounded)).foregroundStyle(Color.cream.opacity(0.85))
            case .needsNight(let number):
                Label("Əvvəl \(number)-ci gecəni ən azı bir ulduzla bitir", systemImage: "lock.fill")
            case .needsRespect(let amount):
                Label("Bu küçə \(amount) hörmətlə açılır, səndə \(campaign.progress.respect) var. Tapdığın əşyaları sahibinə qaytar.", systemImage: "lock.fill")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Evin altındakı nişan: nömrə, ulduzlar və ya qıfıl.
struct NightTag: View {
    let plan: NightPlan
    let stars: Int
    let isOpen: Bool
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 3) {
            Text("\(plan.number)").font(.system(size: 15, weight: .heavy, design: .rounded))
            if isOpen {
                ForEach(0..<3, id: \.self) { Image(systemName: $0 < stars ? "star.fill" : "star").font(.system(size: 9)) }
            } else {
                Image(systemName: "lock.fill").font(.system(size: 11))
            }
        }
        .foregroundStyle(isSelected ? Color.board : stars > 0 ? Color.lamplight : Color.cream.opacity(isOpen ? 1 : 0.7))
        .padding(.horizontal, 9)
        .frame(height: 25)
        .background(isSelected ? Color.lamplight : Color.board.opacity(0.88), in: .capsule)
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

struct PauseView: View {
    let resume: () -> Void
    let quit: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text("Fasilə").font(.title.bold()).accessibilityAddTraits(.isHeader)
            ChimeButton("Davam et", action: resume).buttonStyle(.borderedProminent)
            ChimeButton("Gecəni burax və menyuya qayıt", action: quit)
        }
        .controlSize(.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.6))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}
