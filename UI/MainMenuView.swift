import simd
import SwiftUI

/// 3D menyu ilə SwiftUI arasında ortaq vəziyyət.
@MainActor @Observable
final class MenuState {
    /// Barmaq altında olan əşya.
    var pressed: MenuStage.Spot?
    /// Açıq bölmə: kamera onun yanındadır.
    var section: MenuStage.Section?
    /// Qarajda və qutuda seçilən.
    var tool = Tool.shovel
    var item: LostItemKind?
    /// Səhnənin göstərdiyi hər şey, `MainMenuView` doldurur.
    var shelf = MenuShelf()
    /// Basılan düymələrin sayı: hər artımda səs çıxır.
    var taps = 0

    init() {
        #if DEBUG
        // `-section tools|collection|settings|nights`: şəkil üçün.
        section = UserDefaults.standard.string(forKey: "section").flatMap(MenuStage.Section.init(rawValue:))
        #endif
    }
}

/// Ana menyu: düymələr 3D səhnənin əşyalarıdır, bu görünüş onların üstünə toxunma sahələri və açılan bölmənin panelini qoyur.
struct MainMenuView: View {
    @Bindable var campaign: Campaign
    @Bindable var state: MenuState
    let settings: AppSettings
    let start: () -> Void
    @State private var showsStory = false

    private var progress: Progress { campaign.progress }
    private var isOpen: Bool { progress.gate(campaign.plan) == .open }

    private var shelf: MenuShelf {
        MenuShelf(section: state.section, tool: state.tool, found: Set(LostItemKind.allCases.filter { progress.count($0) > 0 }), item: state.item,
                  nights: campaign.plans.map { .init(number: $0.number, street: $0.street, isDone: progress.isDone($0.number)) }, night: campaign.selected)
    }

    var body: some View {
        ZStack {
            GeometryReader { area in
                ZStack(alignment: .topLeading) {
                    if let section = state.section { exhibits(section, area.size) } else { spots(area.size) }
                }
            }
            .ignoresSafeArea()
            if let section = state.section {
                VStack(spacing: 0) {
                    SectionBar(close: close) { header(section) }
                    Spacer(minLength: 0)
                    panel(section)
                }
                .accessibilityHidden(showsStory)
            }
            if showsStory { StoryOverlay(pages: campaign.pages, total: campaign.plans.count) { showsStory = false } }
        }
        .onChange(of: shelf, initial: true) { _, new in state.shelf = new }
    }

    // MARK: Əsas menyu

    @ViewBuilder private func spots(_ size: CGSize) -> some View {
        let aspect = Float(size.width / max(size.height, 1))
        Text("Clean Snow").foregroundStyle(.clear).accessibilityAddTraits(.isHeader).allowsHitTesting(false)
            .frame(width: size.width, height: size.height * 0.3)
        ForEach(MenuStage.Spot.allCases, id: \.self) { spot in
            let r = MenuStage.frame(of: spot, aspect: aspect)
            ChimeButton { choose(spot) } label: { Color.clear.contentShape(.rect) }
                .buttonStyle(SpotStyle(spot: spot, state: state))
                .accessibilityLabel(spot.label)
                .frame(width: CGFloat(r.max.x - r.min.x) * size.width, height: CGFloat(r.max.y - r.min.y) * size.height)
                .offset(x: CGFloat(r.min.x) * size.width, y: CGFloat(r.min.y) * size.height)
        }
        nightButton.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).padding(.bottom, 26)
    }

    /// Hansı gecənin başlayacağı görünür, toxunanda evlərin xəritəsi açılır.
    private var nightButton: some View {
        ChimeButton { open(.nights) } label: {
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
        case .play: if isOpen { start() } else { open(.nights) }
        case .tools: open(.tools)
        case .collection: open(.collection)
        case .settings: open(.settings)
        }
    }

    private func open(_ section: MenuStage.Section) {
        (state.pressed, state.tool, state.item) = (nil, progress.tool, nil)
        state.section = section
    }

    private func close() { state.section = nil }

    // MARK: Bölmələr

    /// Kamera çatana qədər nişanlar görünmür: onlar əşyaların son yerinə bağlıdır.
    @ViewBuilder private func exhibits(_ section: MenuStage.Section, _ size: CGSize) -> some View {
        let aspect = Float(size.width / max(size.height, 1))
        ZStack {
            switch section {
            case .tools:
                ForEach(Tool.allCases) { tool in
                    let c = MenuStage.world(MenuStage.hook(tool) - [0, 0.03, 0], of: .tools), isOn = tool == state.tool
                    spot(c, half: [0.38, 0.30], section, aspect, size) { state.tool = tool } label: {
                        Text(ToolsSection.tag(tool, progress)).font(.system(size: 13, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
                            .foregroundStyle(isOn ? Color.board : Color.cream).padding(.horizontal, 9).frame(height: 24)
                            .background(isOn ? Color.lamplight : Color.board.opacity(0.88), in: .capsule)
                    }
                    .accessibilityLabel(tool.name)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            case .collection:
                ForEach(LostItemKind.allCases, id: \.self) { kind in
                    spot(MenuStage.world(MenuStage.cell(kind), of: .collection), half: [0.085, 0.10], section, aspect, size) { state.item = kind } label: { EmptyView() }
                        .accessibilityLabel(progress.count(kind) > 0 ? kind.name : "Tapılmayıb")
                        .accessibilityAddTraits(kind == state.item ? .isSelected : [])
                }
            case .settings: EmptyView()
            case .nights:
                ForEach(campaign.plans) { night in
                    let isOpen = progress.gate(night) == .open, stars = progress.stars[night.number, default: 0]
                    spot(MenuStage.house(night.number) + [0, 0.12, 0.1], half: [0.32, 0.24], section, aspect, size) { campaign.selected = night.number } label: {
                        NightTag(plan: night, stars: stars, isOpen: isOpen, isSelected: night.number == campaign.selected)
                    }
                    .accessibilityLabel("Gecə \(night.number), \(night.street.name), \(isOpen ? "\(stars) ulduz" : "bağlıdır")")
                    .accessibilityAddTraits(night.number == campaign.selected ? .isSelected : [])
                }
            }
        }
        .dynamicTypeSize(.large)
        .modifier(ArrivesLater(id: section))
    }

    /// Əşyanın üstündəki toxunma sahəsi; nişan onun aşağı kənarındadır.
    private func spot(_ p: SIMD3<Float>, half: SIMD2<Float>, _ section: MenuStage.Section, _ aspect: Float, _ size: CGSize,
                      action: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
        let pose = MenuStage.pose(of: section), c = MenuStage.project(p, pose: pose, aspect: aspect)
        let unit = CGFloat(1 / (dot(p - pose.eye, pose.forward) * tan(pose.fovDegrees * .pi / 360) * 2)) * size.height
        return ChimeButton(action: action) { [label = label()] in
            Color.clear.overlay(alignment: .bottom) { label }.contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(width: max(CGFloat(half.x) * 2 * unit, 44), height: max(CGFloat(half.y) * 2 * unit, 44))
        .position(x: CGFloat(c.x) * size.width, y: CGFloat(c.y) * size.height)
    }

    @ViewBuilder private func header(_ section: MenuStage.Section) -> some View {
        switch section {
        case .tools: BalanceView(progress: progress)
        case .collection, .settings: EmptyView()
        case .nights:
            Text("Gecələr").font(.system(.title2, design: .rounded).bold()).foregroundStyle(Color.cream).shadow(color: .black, radius: 6).accessibilityAddTraits(.isHeader)
        }
    }

    @ViewBuilder private func panel(_ section: MenuStage.Section) -> some View {
        switch section {
        case .tools: ToolsSection(campaign: campaign, state: state)
        case .collection: CollectionSection(progress: progress, state: state)
        case .settings: BoardDock(share: 0.62) { SettingsBoard(settings: settings) }
        case .nights: NightsSection(campaign: campaign, start: start) { showsStory = true }
        }
    }
}

/// Kamera yerinə çatanda görünür. "Hərəkəti azalt" açıqdırsa, dərhal.
private struct ArrivesLater: ViewModifier {
    let id: MenuStage.Section
    @State private var isHere = false
    @Environment(\.accessibilityReduceMotion) private var isStill

    func body(content: Content) -> some View {
        content.opacity(isHere ? 1 : 0).allowsHitTesting(isHere).task(id: id) {
            if !isStill { try? await Task.sleep(for: .seconds(0.95)) }
            withAnimation(.easeOut(duration: isStill ? 0 : 0.25)) { isHere = true }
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
            ChimeButton(action: skip) { Text("Başla").font(.headline).frame(maxWidth: .infinity, minHeight: 32) }.buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .background(alignment: .top) {
            LinearGradient(colors: [Color(red: 0.02, green: 0.05, blue: 0.12).opacity(0.85), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 260).ignoresSafeArea().allowsHitTesting(false)
        }
    }
}
