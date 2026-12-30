import SwiftUI

/// 3D menyu ilə SwiftUI arasında ortaq vəziyyət.
@MainActor @Observable
final class MenuState {
    /// Barmaq altında olan əşya.
    var pressed: MenuStage.Spot?
    /// Gecə siyahısı açıqdır.
    var showsNights = false
}

/// Ana menyu: düymələr 3D səhnənin əşyalarıdır, bu görünüş yalnız onların üstünə görünməz toxunma sahələri qoyur.
struct MainMenuView: View {
    @Bindable var campaign: Campaign
    @Bindable var state: MenuState
    let start: () -> Void
    let openSettings: () -> Void
    @State private var sheet: Sheet?

    private enum Sheet: Identifiable { case tools, collection; var id: Self { self } }

    private var isOpen: Bool { campaign.progress.gate(campaign.plan) == .open }

    var body: some View {
        if state.showsNights {
            NightsView(campaign: campaign, start: start) { state.showsNights = false }
        } else {
            GeometryReader { area in
                let aspect = Float(area.size.width / max(area.size.height, 1))
                ZStack(alignment: .topLeading) {
                    Text("Clean Snow").foregroundStyle(.clear).accessibilityAddTraits(.isHeader).allowsHitTesting(false)
                        .frame(width: area.size.width, height: area.size.height * 0.3)
                    ForEach(MenuStage.Spot.allCases, id: \.self) { spot in
                        let r = MenuStage.frame(of: spot, aspect: aspect)
                        Button { choose(spot) } label: { Color.clear.contentShape(.rect) }
                            .buttonStyle(SpotStyle(spot: spot, state: state))
                            .accessibilityLabel(spot.label)
                            .frame(width: CGFloat(r.max.x - r.min.x) * area.size.width, height: CGFloat(r.max.y - r.min.y) * area.size.height)
                            .offset(x: CGFloat(r.min.x) * area.size.width, y: CGFloat(r.min.y) * area.size.height)
                    }
                    nightButton.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).padding(.bottom, 26)
                }
            }
            .ignoresSafeArea()
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .tools: ToolsView(campaign: campaign)
                case .collection: CollectionView(progress: campaign.progress)
                }
            }
        }
    }

    /// Hansı gecənin başlayacağı görünür, toxunanda başqası seçilir.
    private var nightButton: some View {
        Button { state.showsNights = true } label: {
            HStack(spacing: 8) {
                Image(systemName: isOpen ? "moon.stars.fill" : "lock.fill")
                Text("Gecə \(campaign.plan.number) · \(campaign.plan.street.name)").lineLimit(1).minimumScaleFactor(0.7)
                Image(systemName: "chevron.right").font(.footnote.bold())
            }
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .foregroundStyle(Color(red: 1, green: 0.93, blue: 0.8))
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(Color(red: 0.03, green: 0.07, blue: 0.16).opacity(0.72), in: .capsule)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityIdentifier("nights")
    }

    private func choose(_ spot: MenuStage.Spot) {
        switch spot {
        case .play: if isOpen { start() } else { state.showsNights = true }
        case .tools: sheet = .tools
        case .collection: sheet = .collection
        case .settings: openSettings()
        }
    }
}

private struct SpotStyle: ButtonStyle {
    let spot: MenuStage.Spot
    let state: MenuState

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onChange(of: configuration.isPressed) { _, isPressed in
            if isPressed { state.pressed = spot } else if state.pressed == spot { state.pressed = nil }
        }
    }
}

/// Gecədən əvvəl: xəritənin adı və çətinliyi, arxada kamera küçənin üstündən keçir.
struct IntroView: View {
    let plan: NightPlan
    let skip: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            VStack(spacing: 4) {
                Text("Gecə \(plan.number) · \(plan.title)").font(.system(.headline, design: .rounded)).foregroundStyle(Color(red: 1, green: 0.80, blue: 0.5))
                Text(plan.street.name).font(.system(.largeTitle, design: .rounded).weight(.heavy)).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("mapName")
            }
            .minimumScaleFactor(0.6)
            .shadow(color: .black.opacity(0.8), radius: 8)
            .padding(.top, 24)
            Spacer()
            if let challenge = plan.street.challenge {
                Text(challenge).font(.callout).multilineTextAlignment(.center).padding(14)
                    .background(Color(red: 0.03, green: 0.07, blue: 0.16).opacity(0.75), in: .rect(cornerRadius: 16))
            }
            Button(action: skip) { Text("Başla").font(.headline).frame(maxWidth: .infinity, minHeight: 32) }.buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }
}
