import Combine
import RealityKit
import SwiftUI

struct GameView: UIViewRepresentable {
    let session: GameSession
    let settings: AppSettings
    let meter: PerformanceMeter
    let isActive: Bool
    /// Menyu və nəticə açıqkən VoiceOver arxadakı küçəyə düşmür.
    let isReachable: Bool
    /// Ana menyuda basılan əşya; gecə siyahısı açıqdırsa, başlıq silinmir.
    let menu: MenuState
    /// Alət düyməsinin ekrandakı yeri, görünmürsə nil.
    let toolButton: CGRect?

    func makeUIView(context: Context) -> StreetARView { StreetARView(game: session, meter: meter, menu: menu) }

    func updateUIView(_ view: StreetARView, context: Context) {
        session.isFirstPerson = settings.isFirstPerson
        view.apply(visualStep: settings.visualStep, choice: settings.quality)
        view.toolButton = toolButton
        view.isAccessibilityElement = isReachable
        view.accessibilityElementsHidden = !isReachable
        view.setFeedback(sound: settings.isSoundOn, music: settings.isMusicOn, haptics: settings.isHapticsOn, isActive: isActive)
    }
}

final class StreetARView: ARView {
    let street: StreetScene
    private(set) var rig: CameraRig
    private let game: GameSession
    private let actors = NightActors()
    private let menu: MenuState
    private let menuScene = MenuScene()
    private var menuTime: Float = 0
    /// Başlığı silən barmağın son yeri.
    private var wipePoint: SIMD2<Float>?
    /// Mərhələ dəyişəndə kamera köhnə yerindən yumşaq keçir.
    private var glideFrom: ViewPose?
    private var glide: Float = 1
    private var shownPhase = GameSession.Phase.menu
    private var shownSection: MenuStage.Section?
    private var heardTaps = 0
    private var snowMap: SnowColorMap?
    private let sound = SoundEngine()
    private let haptics = HapticEngine()
    /// VISUAL_STEP 11 və 12.
    private let post = PostEffects()
    private var hasPost = false
    private var ticks = 0
    private var updates: (any Cancellable)?
    private var touch: UITouch?
    private var stickOrigin = CGPoint.zero
    /// Gözdən baxışda maşının qarına toxunan barmaq.
    private var roofTouch: (car: Int, start: CGPoint)?
    /// Düyməni SwiftUI yox, küçə tutur: üstündən başlayan sürüşdürmə kürüməyə keçir, yalnız qısa və tərpənməz toxunuş siyahını açır.
    var toolButton: CGRect?
    private var tap: CGPoint?
    private var tapStart: CFTimeInterval?
    private let together = TogetherDelegate()
    private static let tapSlop: CGFloat = 10, tapTime: TimeInterval = 0.4
    private var pose: ViewPose?
    private var appliedStep: Int?
    private var appliedQuality: GraphicsQuality?
    private var visualStep = 0
    private var choice = QualityChoice.automatic
    private var governor = QualityGovernor(base: .suited(toAppleFamily: StreetARView.appleFamily))
    private let meter: PerformanceMeter
    private var lastTick: CFTimeInterval?
    #if DEBUG
    private let demo = DemoScript()
    #endif
    /// 0 yuxarıdan, 1 gözdən.
    private var eyeBlend: Float = 0
    private var stride: Float = 0
    private var bobAmount: Float = 0
    /// Əvvəlki kadrda kürəyin yükü, 0 qalxıbsa.
    private var carried: Float = 0

    init(game: GameSession, meter: PerformanceMeter, menu: MenuState) {
        self.game = game
        self.menu = menu
        self.meter = meter
        let layout = game.layout
        street = StreetScene(layout: layout, street: game.plan.street)
        rig = CameraRig(aspect: 0.46, bounds: layout.bounds)
        snowMap = SnowColorMap(grid: game.world.grid, layout: layout)
        super.init(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        environment.background = .color(UIColor(red: 0.03, green: 0.05, blue: 0.11, alpha: 1))
        scene.addAnchor(street.root)
        street.root.addChild(actors.root)
        street.root.addChild(menuScene.root)
        accessibilityIdentifier = "street"
        // VoiceOver açıq olanda da barmaq birbaşa oyuna çatır.
        accessibilityLabel = "Küçə"
        accessibilityTraits = .allowsDirectInteraction
        let recognizer = UITapGestureRecognizer(target: self, action: #selector(tapped))
        recognizer.cancelsTouchesInView = false
        recognizer.delegate = together
        addGestureRecognizer(recognizer)
        if let snowMap { street.showSnow(snowMap, grid: game.world.grid) }
        Task { [street] in
            await street.loadSky()
            await street.warmTools()
        }
        updates = scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.tick(Float(event.deltaTime))
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    @available(*, unavailable) required init(frame: CGRect) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.height > 0 else { return }
        rig = CameraRig(aspect: Float(bounds.width / bounds.height), bounds: street.layout.bounds)
    }

    /// Qrafika prosessorunun nəsli. Simulyator Mac-ın prosessorunu göstərir, ona görə sayılmır.
    private static var appleFamily: Int? {
        #if targetEnvironment(simulator)
        return nil
        #else
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        return (5...12).last { n in MTLGPUFamily(rawValue: 1000 + n).map(device.supportsFamily) ?? false }
        #endif
    }

    func apply(visualStep: Int, choice: QualityChoice) {
        self.visualStep = visualStep
        self.choice = choice
        refresh()
    }

    private var quality: GraphicsQuality { choice.fixed ?? governor.quality }

    /// Tez-tez çağırılır, materiallar isə yalnız addım və ya səviyyə dəyişəndə qurulur.
    private func refresh() {
        let quality = quality, isStill = UIAccessibility.isReduceMotionEnabled
        post?.apply(visualStep: visualStep, quality: quality, isStill: isStill)
        fitPixels(quality)
        guard visualStep != appliedStep || quality != appliedQuality else { return }
        appliedStep = visualStep
        appliedQuality = quality
        street.apply(visualStep: visualStep, quality: quality)
        actors.visualStep = visualStep
        menuScene.apply(visualStep: visualStep)
        environment.lighting.intensityExponent = visualStep >= 6 ? MoonShadow.ambientExponent : 0
    }

    private func fitPixels(_ quality: GraphicsQuality) {
        guard let screen = window?.screen else { return }
        let scale = screen.nativeScale * quality.renderScale
        if abs(contentScaleFactor - scale) > 0.01 { contentScaleFactor = scale }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        refresh()
    }

    /// Avtomatik rejimdə səviyyə oyunun gedişinə və telefonun istiliyinə baxır.
    private func watchSpeed() {
        let now = CACurrentMediaTime(), isPlaying = game.phase == .playing && !game.isPaused
        meter.tick(isPlaying: isPlaying, quality: quality)
        if isPlaying, Self.appleFamily != nil, let lastTick { governor.frame(Float(now - lastTick)) } else { governor.rest() }
        lastTick = now
        governor.heat(ProcessInfo.processInfo.thermalState)
        if quality != appliedQuality { refresh() }
    }

    func setFeedback(sound isSoundOn: Bool, music isMusicOn: Bool, haptics isHapticsOn: Bool, isActive: Bool) {
        sound.setEnabled(effects: isSoundOn && isActive, music: isMusicOn && isActive)
        haptics.setEnabled(isHapticsOn && isActive)
        if isActive {
            sound.resume()
            haptics.resume()
        }
    }

    /// RealityKit bunu yalnız səhnədə aktiv kamera olandan sonra qəbul edir (əvvəl yazılsa çökür), ona görə ilk kadrlardan sonra qoşulur.
    private func connectPost() {
        ticks += 1
        let wants = (appliedStep ?? 0) >= 11
        guard ticks > 2, wants != hasPost, let post else { return }
        hasPost = wants
        renderCallbacks.postProcess = wants ? { post.render($0) } : nil
    }

    /// Yeni gecə başqa küçədə və ya başqa alətlə başlaya bilər.
    private func followNight() {
        street.hold(game.tool)
        guard street.street != game.plan.street else { return }
        guard let map = SnowColorMap(grid: game.world.grid, layout: game.layout) else { return }
        snowMap = map
        street.change(to: game.plan.street, layout: game.layout, map: map, grid: game.world.grid)
        rig = CameraRig(aspect: Float(bounds.width / max(bounds.height, 1)), bounds: game.layout.bounds)
    }

    private func tick(_ frameTime: Float) {
        connectPost()
        watchSpeed()
        #if DEBUG
        let dt = demo?.step(game) ?? frameTime
        #else
        let dt = frameTime
        #endif
        followNight()
        game.update(dt: dt)
        let shovel = game.world.shovel
        let isPlaying = game.phase == .playing && !game.isPaused
        let feel = isPlaying ? ShovelFeel(shovel.contact, tool: game.tool, isDown: shovel.isDown, storm: game.plan.wind) : ShovelFeel()
        sound.update(feel)
        haptics.update(feel, dt: dt)
        if isPlaying, !shovel.isDown, carried > 0.12 { sound.settle(carried) }
        carried = isPlaying && shovel.isDown ? feel.load : 0
        sound.playMusic(game.phase == .menu, dt: frameTime)
        if menu.taps != heardTaps {
            heardTaps = menu.taps
            sound.tap()
            haptics.tap(intensity: 0.4, sharpness: 0.5)
        }
        if game.didRoofLand {
            sound.thud()
            haptics.tap(intensity: 0.9, sharpness: 0.1)
        }
        if let changed = game.world.grid.takeChanges() {
            snowMap?.update(from: game.world.grid, rect: changed)
            street.updateSnow(game.world.grid, changed: changed)
        }
        if let snowed = game.world.grid.takeSnowed() {
            snowMap?.update(from: game.world.grid, rect: snowed)
            street.updateSnow(game.world.grid, changed: snowed)
        }
        moveView(shovel, speed: isPlaying ? shovel.contact.speed : 0, dt: dt)
        if actors.update(from: game) { street.sky.light(actors.root) }
        #if DEBUG
        street.show(dawn: Self.fixedDawn ?? game.dawn)
        #else
        street.show(dawn: game.dawn)
        #endif
    }

    #if DEBUG
    /// Göyün keçidini şəkil üçün dondurur: `-dawn 0.5`.
    private static let fixedDawn = UserDefaults.standard.object(forKey: "dawn") == nil ? nil : UserDefaults.standard.float(forKey: "dawn")
    /// Oyunun kamerasından görünməyən yerə baxmaq üçün: `-look x,y,z,dx,dy,dz`.
    private static let fixedLook: ViewPose? = {
        let n = (UserDefaults.standard.string(forKey: "look") ?? "").split(separator: ",").compactMap { Float($0) }
        return n.count == 6 ? ViewPose(eye: [n[0], n[1], n[2]], forward: normalize([n[3], n[4], n[5]]), fovDegrees: 70) : nil
    }()
    #endif

    private var showsEyes: Bool { game.isFirstPerson && game.phase != .morning && game.phase != .result }

    /// Səhər və nəticədə kamera yuxarı qalxır ki, bütün küçə görünsün.
    private func moveView(_ shovel: Shovel, speed: Float, dt: Float) {
        let goalBob: Float = UIAccessibility.isReduceMotionEnabled ? 0 : min(speed / 2, 1)
        bobAmount += (goalBob - bobAmount) * (1 - exp(-dt / 0.15))
        stride += dt * (4 + 3 * min(speed / 3, 1))
        let bob = sin(stride) * 0.018 * bobAmount

        let eyes = ViewPose.eyes(body: shovel.body, heading: shovel.heading, bob: bob)
        let overhead = ViewPose(eye: rig.eye, forward: normalize(rig.target - rig.eye), fovDegrees: CameraRig.fovDegrees)
        let blendGoal: Float = showsEyes ? 1 : 0
        if pose == nil { eyeBlend = blendGoal }
        // "Hərəkəti azalt": kamera uçmur, dərhal yerini dəyişir.
        let move = UIAccessibility.isReduceMotionEnabled ? 1 : dt / 0.9
        eyeBlend += min(max(blendGoal - eyeBlend, -move), move)
        let t = eyeBlend * eyeBlend * (3 - 2 * eyeBlend)
        var now = ViewPose.mix(overhead, eyes, t)
        // Oyunun öz kamerası əvəzinə menyu və ya xəritənin tanıtımı.
        let isStill = UIAccessibility.isReduceMotionEnabled
        if game.phase == .menu {
            menuTime += isStill ? 0 : dt
            now = menu.shelf.section.map(MenuStage.pose(of:)) ?? MenuStage.pose(time: menuTime)
        } else if game.phase == .intro {
            let share = game.introTime / GameSession.introLength
            now = isStill ? MapTour.pose(0.5, layout: game.layout) : ViewPose.mix(MapTour.pose(min(share / 0.8, 1), layout: game.layout), now, MapTour.landing(share))
        }
        if game.phase != shownPhase {
            // Tanıtımı kəsən oyunçu gözləmir, səhər və nəticə isə `eyeBlend` ilə qalxır.
            let isMenuMove = game.phase == .menu || shownPhase == .menu || shownPhase == .intro
            glide = isMenuMove && !isStill ? 0 : 1
            glideFrom = pose
            shownPhase = game.phase
        }
        if game.phase == .menu, shownSection != menu.shelf.section {
            (glide, glideFrom, shownSection) = (isStill ? 1 : 0, pose, menu.shelf.section)
        }
        if glide < 1, let from = glideFrom {
            glide = min(glide + dt / (game.phase == .playing ? 0.7 : game.phase == .menu ? 1.1 : 1.7), 1)
            now = ViewPose.mix(from, now, glide * glide * (3 - 2 * glide))
        }
        // Menyunun əşyaları kamera onların üstündən keçəndən sonra yox olur.
        menuScene.root.isEnabled = game.phase == .menu || (game.phase == .intro && glide < 0.5)
        street.hideBehind(menuScene.root.isEnabled)
        if menuScene.root.isEnabled {
            menuScene.pressed = menu.pressed
            menuScene.shelf = menu.shelf
            let isTownVisible = menu.shelf.section == .nights || (glide < 1 && menuScene.isTownVisible)
            if menuScene.update(dt: dt, isStill: isStill, isTownVisible: isTownVisible) { street.sky.light(menuScene.root) }
        }
        pose = now
        street.lowerWalls(game.phase == .menu ? 1 : game.phase == .intro ? max(t, 1 - MapTour.landing(game.introTime / GameSession.introLength)) : t)
        street.apply(now)
        #if DEBUG
        if let look = Self.fixedLook { street.apply(look) }
        let seen = Self.fixedLook ?? now
        #else
        let seen = now
        #endif
        street.particles?.update(from: game, pose: seen, mouth: street.shovel.mouth, dt: dt * game.pace)
        let found = game.items.filter { $0.state == .found }.map { SIMD3($0.position.x, 0.08, $0.position.y) }
        post?.show(items: PostEffects.marks(found, pose: seen, aspect: Float(bounds.width / max(bounds.height, 1))))
        street.shovel.root.isEnabled = game.phase != .menu
        street.shovel.arms.isEnabled = game.isFirstPerson && eyeBlend > 0.6 && game.phase != .menu && (game.phase != .intro || MapTour.landing(game.introTime / GameSession.introLength) > 0.8)
        street.moveShovel(to: shovel.position, heading: shovel.heading, isDown: shovel.isDown,
                          sway: sin(stride * 0.5) * 0.012 * bobAmount, dt: dt)
        if game.tool == .blower { street.shovel.aim(at: game.world.throwTarget, from: shovel.position, heading: shovel.heading, dt: dt) }
    }

    // MARK: Toxunuş

    /// Barmaq altında, əl çatan məsafədə, qarı hələ düşməmiş maşın.
    private func roof(at p: CGPoint) -> Int? {
        guard let pose else { return nil }
        let ndc = SIMD2<Float>(Float(p.x / bounds.width) * 2 - 1, 1 - Float(p.y / bounds.height) * 2)
        let ray = pose.ray(ndc: ndc, aspect: Float(bounds.width / bounds.height))
        let hits = game.roofs.enumerated().compactMap { i, roof -> (Int, Float)? in
            rayHit(origin: pose.eye, direction: ray, box: roof.car, height: StreetLayout.carHeight + 0.14).map { (i, $0) }
        }
        guard let near = hits.min(by: { $0.1 < $1.1 }), near.1 < 4.5, game.roofs[near.0].state == .resting else { return nil }
        return near.0
    }

    private func dragged(to p: CGPoint) {
        if let roofTouch {
            let dx = Float(p.x - roofTouch.start.x), dy = Float(roofTouch.start.y - p.y)
            guard dx * dx + dy * dy > 30 * 30 else { return }
            let ahead = game.world.shovel.heading, right = SIMD2<Float>(-ahead.y, ahead.x)
            game.pushRoof(car: roofTouch.car, swipe: right * dx + ahead * dy)
            return
        }
        // Üzən çubuq: mərkəz barmaqdan `reach` nöqtədən artıq geri qalmır, istiqamət dərhal dəyişir.
        let reach: CGFloat = 80
        stickOrigin.x = min(max(stickOrigin.x, p.x - reach), p.x + reach)
        stickOrigin.y = min(max(stickOrigin.y, p.y - reach), p.y + reach)
        func axis(_ d: CGFloat) -> Float {
            let v = Float(d / reach), dead: Float = 0.12
            return abs(v) < dead ? 0 : (abs(v) - dead) / (1 - dead) * (v < 0 ? -1 : 1)
        }
        let turn = axis(p.x - stickOrigin.x)
        game.steer([turn * abs(turn), axis(stickOrigin.y - p.y)])
    }

    private func points(under touch: UITouch) -> (ground: SIMD2<Float>, roof: SIMD2<Float>)? {
        let p = touch.location(in: self)
        let ndc = SIMD2<Float>(Float(p.x / bounds.width) * 2 - 1, 1 - Float(p.y / bounds.height) * 2)
        guard let ground = rig.ground(atNDC: ndc), let roof = rig.ground(atNDC: ndc, height: StreetLayout.carHeight) else { return nil }
        return (ground, roof)
    }

    /// Başlıq lövhəsində barmağın yeri.
    private func title(under touch: UITouch) -> SIMD2<Float>? {
        guard let pose, bounds.height > 0 else { return nil }
        let p = touch.location(in: self)
        return MenuStage.titlePoint(ndc: [Float(p.x / bounds.width) * 2 - 1, 1 - Float(p.y / bounds.height) * 2], pose: pose, aspect: Float(bounds.width / bounds.height))
    }

    private func wipeTitle(_ touch: UITouch) {
        guard menu.shelf.section == nil, let p = title(under: touch) else { wipePoint = nil; return }
        if menuScene.wipe(from: wipePoint ?? p, to: p) { haptics.tap(intensity: 0.35, sharpness: 0.2) }
        wipePoint = p
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard touch == nil, let first = touches.first else { return }
        if game.phase == .menu {
            touch = first
            return wipeTitle(first)
        }
        if game.phase == .intro { return game.skipIntro() }
        let start = first.location(in: self)
        tap = game.phase == .playing && toolButton?.contains(start) == true ? start : nil
        tapStart = tap == nil ? nil : CACurrentMediaTime()
        if game.isFirstPerson {
            touch = first
            stickOrigin = start
            roofTouch = tap == nil ? roof(at: start).map { ($0, start) } : nil
            return
        }
        // Düymənin üstündə kürək hələ yerə qoyulmur: bəlkə bu, sadəcə toxunuşdur.
        if tap != nil { touch = first; return }
        guard let p = points(under: first) else { return }
        touch = first
        game.touchBegan(ground: p.ground, roof: p.roof)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch, touches.contains(touch) else { return }
        if game.phase == .menu { return wipeTitle(touch) }
        if let tap {
            let p = touch.location(in: self)
            guard hypot(p.x - tap.x, p.y - tap.y) > Self.tapSlop else { return }
            self.tap = nil
            tapStart = nil
        }
        if game.isFirstPerson { return dragged(to: touch.location(in: self)) }
        guard let p = points(under: touch) else { return }
        game.touchMoved(ground: p.ground, roof: p.roof)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch, touches.contains(touch) else { return }
        release()
    }

    /// Tərpənməz toxunuşu sistem çox vaxt `touchesCancelled` ilə bitirir, ona görə onu ayrıca tanıyıcı tutur.
    @objc private func tapped(_ recognizer: UITapGestureRecognizer) {
        guard let start = tapStart, toolButton?.contains(recognizer.location(in: self)) == true else { return }
        tapStart = nil
        if CACurrentMediaTime() - start < Self.tapTime { game.chooseTool() }
    }

    private func release() {
        touch = nil
        tap = nil
        wipePoint = nil
        roofTouch = nil
        game.touchEnded()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let touch, touches.contains(touch) { release() }
    }
}

/// Tanıyıcı başqalarına mane olmur və onlardan asılı qalmır. `ARView` özü delegat olduğu üçün ayrıca obyektdir.
private final class TogetherDelegate: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}
