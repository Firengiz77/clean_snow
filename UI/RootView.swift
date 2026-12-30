import SwiftUI

struct RootView: View {
    @State private var settings = AppSettings()
    @State private var session = GameSession(rules: .launch)
    @State private var campaign = Campaign.launch()
    @State private var meter = PerformanceMeter()
    @State private var menu = MenuState()
    @State private var showsDebug = false
    @State private var showsSettings = false
    @State private var toolButton: CGRect?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            GameView(session: session, settings: settings, meter: meter, isActive: scenePhase == .active, isReachable: isStreetActive, menu: menu, toolButton: toolButton)
                .ignoresSafeArea()
            switch session.phase {
            case .menu:
                MainMenuView(campaign: campaign, state: menu, settings: settings) { menu.section = nil; campaign.start(session) }
                    .onAppear(perform: preview)
                    .onChange(of: campaign.selected, preview)
            case .intro: if !session.isPaused || isHeld { IntroView(plan: session.plan, skip: session.skipIntro) }
            case .playing, .morning: HUDView(session: session, campaign: campaign, meter: meter, toolButton: $toolButton, openSettings: openSettings, openDebug: openDebug)
                    .accessibilityHidden(session.isPaused)
            case .result: if let result = session.result { results(result) }
            }
            if session.isPaused, !isHeld, !showsSettings, !showsDebug {
                PauseView(resume: session.resume, quit: session.quit)
            }
            if showsSettings { SettingsOverlay(settings: settings) { showsSettings = false } }
        }
        .environment(\.chime) { menu.taps += 1 }
        .preferredColorScheme(.dark)
        .tint(.cyan)
        .statusBarHidden()
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { session.pause() }
        }
        .onChange(of: session.phase) { _, phase in
            if phase == .result { campaign.collect(session) }
        }
        .onChange(of: session.tutorial?.step) { old, step in
            if old != nil, step == nil, session.phase == .playing || session.phase == .morning { campaign.learnedBasics() }
        }
        .sheet(isPresented: $showsDebug) { DebugMenuView(settings: settings, meter: meter) }
    }

    private var isStreetActive: Bool { (session.phase == .playing || session.phase == .morning) && !session.isPaused && !session.isChoosingTool }

    private func results(_ result: NightResult) -> some View {
        let next = campaign.next.map { night in
            (gate: campaign.progress.gate(night), go: { campaign.selected = night.number; campaign.start(session) })
        }
        return ResultView(plan: session.plan, result: result, next: next, again: { campaign.start(session, showsIntro: false) }, menu: {
            if let next, next.gate == .open { campaign.selected += 1 }
            session.quit()
        })
    }

    #if DEBUG
    /// `-intro 0.4 -night 2`: xəritənin tanıtımını həmin anda dondurur.
    private let isHeld = UserDefaults.standard.float(forKey: "intro") > 0
    #else
    private let isHeld = false
    #endif

    /// Menyunun arxasında seçilən gecənin küçəsi görünür.
    private func preview() {
        #if DEBUG
        if isHeld, let plan = campaign.plans.first(where: { $0.number == max(UserDefaults.standard.integer(forKey: "night"), 1) }) {
            session.startNight(plan, tool: .shovel, showsIntro: true, seed: 1)
            return session.holdIntro(at: UserDefaults.standard.float(forKey: "intro"))
        }
        #endif
        if campaign.progress.gate(campaign.plan) == .open { session.preview(campaign.plan, tool: campaign.progress.tool) }
    }

    private func openSettings() { session.pause(); showsSettings = true }
    private func openDebug() { session.pause(); showsDebug = true }
}

private extension NightRules {
    /// DEBUG-da `-nightSeconds 10` arqumenti gecəni qısaldır (UI testləri üçün).
    static var launch: NightRules {
        var rules = NightRules()
        #if DEBUG
        let seconds = UserDefaults.standard.float(forKey: "nightSeconds")
        if seconds > 0 { rules.forcedDuration = seconds }
        #endif
        return rules
    }
}

private extension Campaign {
    /// DEBUG: `-progress new` boş, `-progress full` hər şeyi açıq oyunla başlayır. Əsl irəliləyişə toxunmur.
    static func launch() -> Campaign {
        #if DEBUG
        if let mode = UserDefaults.standard.string(forKey: "progress") {
            let campaign = Campaign(store: ProgressStore(url: URL.temporaryDirectory.appending(path: "progress-\(UUID().uuidString).json")))
            if mode == "full" {
                var progress = Progress()
                (progress.money, progress.respect, progress.tools, progress.knowsBasics) = (640, 260, [.shovel, .breaker], true)
                for n in 1...9 { progress.stars[n] = 1 + n % 3 }
                for kind in LostItemKind.allCases.dropLast(2) { progress.found[kind.rawValue] = 1 + kind.price % 3 }
                campaign.replace(progress)
            }
            return campaign
        }
        #endif
        return Campaign()
    }
}
