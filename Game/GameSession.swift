import Observation
import simd

/// Bir gecənin gedişi. RealityKit-dən asılı deyil: görüntü bu obyekti oxuyur.
@MainActor @Observable
final class GameSession {
    enum Phase: Equatable { case menu, intro, playing, morning, result }

    private(set) var phase = Phase.menu
    private(set) var isPaused = false
    private(set) var clockText = "04:00"
    private(set) var percent = 0
    private(set) var items: [LostItem] = []
    private(set) var result: NightResult?
    private(set) var showsHint = false
    /// Alət siyahısı açıqdır: vaxt yavaşlayır, kürək dayanır.
    private(set) var isChoosingTool = false
    /// Hər yeni gecədə artır ki, görüntü sıfırlansın.
    private(set) var nightID = 0

    /// Hansı gecə, hansı alətlə.
    private(set) var plan: NightPlan
    private(set) var tool: Tool
    private(set) var layout: StreetLayout
    private(set) var rules: NightRules
    /// Xəritənin tanıtımı: kamera küçənin üstündən keçir, saat hələ getmir.
    static let introLength: Float = 6
    @ObservationIgnored private(set) var introTime: Float = 0
    /// Yalnız ilk gecədə.
    private(set) var tutorial: Tutorial?
    @ObservationIgnored private var dumped: Float = 0
    /// Gözdən baxış. Yuxarıdan baxışa keçəndə idarə də dəyişir.
    var isFirstPerson = false { didSet { if oldValue != isFirstPerson { applyMode() } } }
    /// Gözdən baxışda kürəyi qaldırıb qarın üstündən keçmək üçün.
    var isShovelRaised = false { didSet { world.isRaised = isShovelRaised } }
    @ObservationIgnored private(set) var world: SnowWorld
    @ObservationIgnored private(set) var roofs: [RoofSnow] = []
    @ObservationIgnored private(set) var walkers: [Walker] = []
    /// Bu kadrda maşından yerə qar düşdü.
    var didRoofLand: Bool { !landedRoofs.isEmpty }
    @ObservationIgnored private(set) var landedRoofs: [Int] = []
    @ObservationIgnored private var clock: GameClock
    @ObservationIgnored private var coverage: Coverage
    @ObservationIgnored private var sinceCheck: Float = 0
    @ObservationIgnored private var roofTouch: (car: Int, start: SIMD2<Float>)?

    init(plan: NightPlan = .practice, tool: Tool = .shovel, rules: NightRules = NightRules()) {
        let layout = plan.layout, rules = rules.adapted(to: plan)
        self.plan = plan
        self.tool = tool
        self.layout = layout
        self.rules = rules
        world = Self.makeWorld(plan, layout, tool)
        clock = GameClock(rules: rules)
        coverage = Coverage(grid: world.grid, layout: layout, rules: rules)
        roofs = layout.cars.map { RoofSnow(car: $0, rules: rules) }
    }

    /// Tapılıb, amma hələ qərar verilməmiş ilk əşya.
    var pendingItem: LostItem? { items.first { $0.state == .found } }

    /// Yerdəki və hələ maşınların üstündə olan bütün qar.
    var totalSnow: Double { roofs.reduce(world.grid.totalVolume) { $0 + Double($1.pendingVolume) } + world.airborneVolume }

    /// Göyün vəziyyəti: 0 gecə, 1 səhər. Adamlar yola çıxanda artıq işıqlıdır.
    var dawn: Float { phase == .menu || phase == .intro ? 0 : phase == .playing ? clock.dawn : 1 }

    func startNight() { startNight(seed: .random(in: 0 ... .max)) }

    private static func makeWorld(_ plan: NightPlan, _ layout: StreetLayout, _ tool: Tool) -> SnowWorld {
        var config = tool.config
        config.initialThickness = plan.snow
        let world = SnowWorld(layout: layout, config: config)
        for step in plan.prints.flatMap(Footprints.steps) { world.grid.stamp(at: step.position, heading: step.heading) }
        return world
    }

    func startNight(_ plan: NightPlan, tool: Tool, teaches: Bool = false, showsIntro: Bool = false, seed: UInt64 = .random(in: 0 ... .max)) {
        self.plan = plan
        self.tool = tool
        layout = plan.layout
        rules = rules.adapted(to: plan)
        startNight(seed: seed)
        tutorial = teaches ? Tutorial(isFirstPerson: isFirstPerson) : nil
        if showsIntro {
            introTime = 0
            phase = .intro
        }
    }

    func skipIntro() {
        guard phase == .intro else { return }
        isPaused = false
        phase = .playing
    }

    /// Menyuda seçilən gecənin küçəsi arxada görünür. Gecə başlayanda küçə artıq hazırdır.
    func preview(_ plan: NightPlan, tool: Tool) {
        guard phase == .menu, plan != self.plan || nightID == 0 else { return }
        startNight(plan, tool: tool, seed: 1)
        phase = .menu
    }

    /// Eyni gecəni eyni alətlə yenidən başladır.
    func startNight(seed: UInt64) {
        var random = SeededRandom(seed: seed)
        world = Self.makeWorld(plan, layout, tool)
        coverage = Coverage(grid: world.grid, layout: layout, rules: rules)
        tutorial = nil
        dumped = dumpVolume
        clock = GameClock(rules: rules)
        roofs = layout.cars.map { RoofSnow(car: $0, rules: rules) }
        isShovelRaised = false
        applyMode()
        items = Self.hideItems(plan.items, layout: layout, grid: world.grid, using: &random)
        walkers = []
        result = nil
        roofTouch = nil
        sinceCheck = 0
        percent = 0
        clockText = clock.text
        showsHint = true
        isPaused = false
        isChoosingTool = false
        nightID += 1
        phase = .playing
    }

    func pause() {
        guard phase == .playing || phase == .morning || phase == .intro else { return }
        touchEnded()
        isChoosingTool = false
        isPaused = true
    }

    func resume() { isPaused = false }

    /// Gecəni yarımçıq qoyub menyuya, ya da nəticədən menyuya.
    func quit() {
        touchEnded()
        tutorial = nil
        isPaused = false
        isChoosingTool = false
        phase = .menu
    }

    // MARK: Alət

    /// Siyahı açıq olanda oyun vaxtının sürəti.
    static let choosingPace: Float = 0.12
    var pace: Float { isChoosingTool ? Self.choosingPace : 1 }

    func chooseTool() {
        guard acceptsTouch else { return }
        touchEnded()
        isChoosingTool = true
    }

    func stopChoosing() { isChoosingTool = false }

    /// Gecənin ortasında alət dəyişir. Qar yerində qalır.
    @discardableResult
    func change(to new: Tool) -> Bool {
        guard phase == .playing, !isPaused else { return false }
        guard new != tool else { return true }
        touchEnded()
        guard world.swapTool(to: new.config) else { return false }
        tool = new
        return true
    }

    private var dumpVolume: Float {
        let grid = world.grid
        var sum: Float = 0
        for y in 0..<grid.rows {
            for x in 0..<grid.columns where layout.dumps.contains(where: { $0.contains(grid.center(x, y)) }) { sum += grid.thickness[y * grid.columns + x] }
        }
        return sum * grid.cellArea
    }

    func decide(_ item: LostItem, sell: Bool) {
        guard let i = items.firstIndex(where: { $0.id == item.id && $0.state == .found }) else { return }
        items[i].state = sell ? .sold : .returned
    }

    private func applyMode() {
        world.touchUp()
        world.isDriving = isFirstPerson
        if !isFirstPerson { world.touchUp() }
    }

    // MARK: Toxunuş

    private var acceptsTouch: Bool { phase == .playing && !isPaused && !isChoosingTool }

    /// Gözdən baxışda barmağın sürüşməsi: x dönmə, y irəli/geri.
    func steer(_ input: SIMD2<Float>) {
        guard acceptsTouch else { return }
        world.steer = simd_clamp(input, SIMD2(repeating: -1), SIMD2(repeating: 1))
    }

    /// Yaxındakı maşının qarını göstərilən tərəfə itələyir.
    func pushRoof(car: Int, swipe: SIMD2<Float>) {
        guard acceptsTouch else { return }
        _ = roofs[car].push(swipe, on: world.grid, rules: rules)
    }

    /// `ground` yerdəki, `roof` maşın damı hündürlüyündəki nöqtədir.
    func touchBegan(ground: SIMD2<Float>, roof: SIMD2<Float>) {
        guard acceptsTouch else { return }
        if let car = roofs.firstIndex(where: { $0.state == .resting && $0.car.contains(roof) }) {
            roofTouch = (car, roof)
        } else {
            world.touchDown(at: ground)
        }
    }

    func touchMoved(ground: SIMD2<Float>, roof: SIMD2<Float>) {
        guard acceptsTouch else { return }
        if let touch = roofTouch {
            let swipe = roof - touch.start
            if length(swipe) > 0.4 {
                _ = roofs[touch.car].push(swipe, on: world.grid, rules: rules)
                roofTouch = nil
                touchConsumed = true
            }
        } else if world.shovel.isDown {
            world.target = ground
        } else if !touchConsumed {
            // Barmaq maneənin üstündən başlayıbsa, boş yerə çatanda kürək qoyulur.
            world.touchDown(at: ground)
        }
    }

    @ObservationIgnored private var touchConsumed = false

    func touchEnded() {
        roofTouch = nil
        touchConsumed = false
        world.touchUp()
    }

    // MARK: Kadr

    func update(dt rawDt: Float) {
        landedRoofs = []
        if phase == .intro, !isPaused {
            introTime += min(max(rawDt, 0), 0.25)
            if introTime >= Self.introLength { skipIntro() }
            return
        }
        guard !isPaused, phase == .playing || phase == .morning else { return }
        let dt = min(max(rawDt, 0), 0.25) * pace
        let before = world.shovel
        world.snowRate = phase == .playing ? plan.fall / rules.duration : 0
        world.update(dt: dt)
        for i in roofs.indices where roofs[i].update(dt: dt, on: world.grid, rules: rules) { landedRoofs.append(i) }

        if phase == .playing {
            clock.advance(dt)
            if clockText != clock.text { clockText = clock.text }
            teach(from: before, dt: dt)
            if showsHint, clock.elapsed > min(9, rules.duration / 4) { showsHint = false }
            sinceCheck += dt
            if sinceCheck > 0.2 { sinceCheck = 0; check() }
            if clock.isOver { startMorning() }
        } else {
            for i in walkers.indices { walkers[i].advance(dt) }
            if pendingItem == nil, walkers.allSatisfy({ $0.isDone(rules) }) { finish() }
        }
    }

    private func teach(from before: Shovel, dt: Float) {
        guard let step = tutorial?.step else { return }
        let now = world.shovel
        var frame = Tutorial.Frame()
        if now.isDown { frame.pushed = distance(before.position, now.position) }
        frame.turned = abs(atan2(before.heading.x * now.heading.y - before.heading.y * now.heading.x, dot(before.heading, now.heading)))
        if step == .dump, sinceCheck == 0 {
            let volume = dumpVolume
            frame.dumped = max(volume - dumped, 0)
            dumped = volume
        }
        frame.didPushRoof = roofs.contains { $0.state != .resting }
        tutorial?.advance(frame, dt: dt)
        if tutorial?.step == .dump, step != .dump { dumped = dumpVolume }
        if tutorial?.step == nil { tutorial = nil }
    }

    private func check() {
        let value = coverage.percent(of: world.grid)
        if value != percent { percent = value }
        for i in items.indices where items[i].state == .hidden
            && world.grid.thickness(at: items[i].position) < world.grid.config.clearThickness {
            items[i].state = .found
        }
    }

    #if DEBUG
    /// Şəkil üçün tanıtımı bir anda dondurur.
    func holdIntro(at share: Float) { introTime = share * Self.introLength; isPaused = true }

    /// Şəkil üçün: əşyalar kürəyin yolunda gizlənir.
    func hideItemsAhead() {
        items = plan.items.enumerated().map { i, kind in
            LostItem(kind: kind, position: layout.shovelStart + [Float(i % 2) * 0.7 - 0.35, -0.5 - Float(i) * 0.3])
        }
        nightID += 1
    }
    #endif

    private func startMorning() {
        touchEnded()
        isChoosingTool = false
        world.landAll()
        check()
        showsHint = false
        tutorial = nil
        walkers = MorningPlan.walkers(grid: world.grid, layout: layout, rules: rules)
        phase = .morning
    }

    private func finish() {
        var rules = rules
        if isFirstPerson { rules.starPercents = rules.walkingStarPercents }
        result = NightResult(percent: percent, items: items, someoneSlipped: walkers.contains { $0.slipAt != nil }, rules: rules)
        phase = .result
    }

    /// Əşyalar təmizlənən yerlərdə, bir-birindən və divarlardan aralı gizlənir.
    static func hideItems(_ kinds: [LostItemKind], layout: StreetLayout, grid: SnowGrid, using random: inout SeededRandom) -> [LostItem] {
        let area = GroundRect(minX: min(layout.sidewalk.minX, layout.road.minX), maxX: layout.road.maxX - 0.3,
                              minZ: layout.bounds.minZ + 1, maxZ: layout.bounds.maxZ - 1)
        let reach = Reach(grid: grid, from: layout.shovelStart)
        var items: [LostItem] = []
        for kind in kinds {
            // Yer tapılmırsa, aralıq azalır: dövr həmişə bitir.
            var gap: Float = 2
            while true {
                gap = max(gap - 0.002, 0)
                let p = SIMD2<Float>(.random(in: area.minX..<area.maxX, using: &random), .random(in: area.minZ..<area.maxZ, using: &random))
                let isFree = reach.contains(p) && (layout.isRoad(p) || layout.isSidewalk(p))
                    && distance(p, layout.shovelStart) > 1.5
                    && items.allSatisfy { distance($0.position, p) > gap }
                if isFree { items.append(LostItem(kind: kind, position: p)); break }
            }
        }
        return items
    }
}

/// Eyni toxumla eyni gecə: testlər üçün.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
