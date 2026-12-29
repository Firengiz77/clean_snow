import Observation
import simd

/// Bir gecənin gedişi. RealityKit-dən asılı deyil: görüntü bu obyekti oxuyur.
@MainActor @Observable
final class GameSession {
    enum Phase: Equatable { case menu, playing, morning, result }

    private(set) var phase = Phase.menu
    private(set) var isPaused = false
    private(set) var clockText = "04:00"
    private(set) var percent = 0
    private(set) var items: [LostItem] = []
    private(set) var result: NightResult?
    private(set) var showsHint = false
    /// Hər yeni gecədə artır ki, görüntü sıfırlansın.
    private(set) var nightID = 0

    let layout: StreetLayout
    let rules: NightRules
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

    init(layout: StreetLayout = .first, rules: NightRules = NightRules()) {
        self.layout = layout
        self.rules = rules
        world = SnowWorld(layout: layout)
        clock = GameClock(rules: rules)
        coverage = Coverage(grid: world.grid, layout: layout, rules: rules)
        roofs = layout.cars.map { RoofSnow(car: $0, rules: rules) }
    }

    /// Tapılıb, amma hələ qərar verilməmiş ilk əşya.
    var pendingItem: LostItem? { items.first { $0.state == .found } }

    /// Yerdəki və hələ maşınların üstündə olan bütün qar.
    var totalSnow: Double { roofs.reduce(world.grid.totalVolume) { $0 + Double($1.pendingVolume) } }

    /// Göyün vəziyyəti: 0 gecə, 1 səhər. Adamlar yola çıxanda artıq işıqlıdır.
    var dawn: Float { phase == .menu ? 0 : phase == .playing ? clock.dawn : 1 }

    func startNight() { startNight(seed: .random(in: 0 ... .max)) }

    func startNight(seed: UInt64) {
        var random = SeededRandom(seed: seed)
        world = SnowWorld(layout: layout)
        clock = GameClock(rules: rules)
        roofs = layout.cars.map { RoofSnow(car: $0, rules: rules) }
        isShovelRaised = false
        applyMode()
        items = Self.hideItems(layout: layout, grid: world.grid, using: &random)
        walkers = []
        result = nil
        roofTouch = nil
        sinceCheck = 0
        percent = 0
        clockText = clock.text
        showsHint = true
        isPaused = false
        nightID += 1
        phase = .playing
    }

    func pause() {
        guard phase == .playing || phase == .morning else { return }
        touchEnded()
        isPaused = true
    }

    func resume() { isPaused = false }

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

    /// Gözdən baxışda barmağın sürüşməsi: x dönmə, y irəli/geri.
    func steer(_ input: SIMD2<Float>) {
        guard phase == .playing, !isPaused else { return }
        world.steer = simd_clamp(input, SIMD2(repeating: -1), SIMD2(repeating: 1))
    }

    /// Yaxındakı maşının qarını göstərilən tərəfə itələyir.
    func pushRoof(car: Int, swipe: SIMD2<Float>) {
        guard phase == .playing, !isPaused else { return }
        _ = roofs[car].push(swipe, on: world.grid, rules: rules)
    }

    /// `ground` yerdəki, `roof` maşın damı hündürlüyündəki nöqtədir.
    func touchBegan(ground: SIMD2<Float>, roof: SIMD2<Float>) {
        guard phase == .playing, !isPaused else { return }
        if let car = roofs.firstIndex(where: { $0.state == .resting && $0.car.contains(roof) }) {
            roofTouch = (car, roof)
        } else {
            world.touchDown(at: ground)
        }
    }

    func touchMoved(ground: SIMD2<Float>, roof: SIMD2<Float>) {
        guard phase == .playing, !isPaused else { return }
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
        guard !isPaused, phase == .playing || phase == .morning else { return }
        let dt = min(max(rawDt, 0), 0.25)
        world.update(dt: dt)
        for i in roofs.indices where roofs[i].update(dt: dt, on: world.grid, rules: rules) { landedRoofs.append(i) }

        if phase == .playing {
            clock.advance(dt)
            if clockText != clock.text { clockText = clock.text }
            if showsHint, clock.elapsed > min(7, rules.duration / 4) { showsHint = false }
            sinceCheck += dt
            if sinceCheck > 0.2 { sinceCheck = 0; check() }
            if clock.isOver { startMorning() }
        } else {
            for i in walkers.indices { walkers[i].advance(dt) }
            if pendingItem == nil, walkers.allSatisfy({ $0.isDone(rules) }) { finish() }
        }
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
    /// Şəkil üçün: əşyalar kürəyin yolunda gizlənir.
    func hideItemsAhead() {
        items = LostItemKind.allCases.enumerated().map { i, kind in
            LostItem(kind: kind, position: layout.shovelStart + [Float(i % 2) * 0.7 - 0.35, -0.5 - Float(i) * 0.3])
        }
        nightID += 1
    }
    #endif

    private func startMorning() {
        touchEnded()
        check()
        showsHint = false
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
    static func hideItems(layout: StreetLayout, grid: SnowGrid, using random: inout SeededRandom) -> [LostItem] {
        let area = GroundRect(minX: layout.sidewalk.minX + 0.6, maxX: layout.road.maxX - 0.3,
                              minZ: layout.bounds.minZ + 1, maxZ: layout.bounds.maxZ - 1)
        var items: [LostItem] = []
        for kind in LostItemKind.allCases {
            while true {
                let p = SIMD2<Float>(.random(in: area.minX..<area.maxX, using: &random), .random(in: area.minZ..<area.maxZ, using: &random))
                let isFree = !(layout.cars + layout.furniture.map(\.area)).contains { $0.expanded(by: 0.45).contains(p) }
                    && distance(p, layout.shovelStart) > 1.5
                    && items.allSatisfy { distance($0.position, p) > 2 }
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
