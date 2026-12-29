import simd

/// Maşının üstündəki bütöv qar qatı. Sürüşüb düşəndə həcmi yerdəki qara keçir.
struct RoofSnow {
    enum State: Equatable { case resting, falling(progress: Float), landed }

    let car: GroundRect
    let volume: Float
    private(set) var state = State.resting
    private(set) var direction = SIMD2<Float>(0, 0)

    init(car: GroundRect, rules: NightRules) {
        self.car = car
        volume = car.area * rules.roofSnowDepth
    }

    /// Hələ şəbəkədə olmayan qar.
    var pendingVolume: Float { state == .landed ? 0 : volume }

    /// Barmağın istiqamətinə ən yaxın tərəf seçilir; ora tutuludursa, boş olan başqa tərəf.
    mutating func push(_ swipe: SIMD2<Float>, on grid: SnowGrid, rules: NightRules) -> Bool {
        guard state == .resting else { return false }
        let sides: [SIMD2<Float>] = [[1, 0], [-1, 0], [0, 1], [0, -1]]
        let ranked = sides.sorted { dot($0, swipe) > dot($1, swipe) }
        guard let side = ranked.first(where: { grid.freeIndex(at: car.center + $0 * (car.size / 2 + 0.2)) != nil }) else { return false }
        direction = side
        state = .falling(progress: 0)
        return true
    }

    /// Yerə düşdüyü kadrda true qaytarır.
    mutating func update(dt: Float, on grid: SnowGrid, rules: NightRules) -> Bool {
        guard case .falling(let progress) = state else { return false }
        let next = progress + dt / rules.roofSlideTime
        guard next >= 1 else { state = .falling(progress: next); return false }
        let area = landing(rules)
        grid.add(volume: volume) { area.contains($0) }
        state = .landed
        return true
    }

    func landing(_ rules: NightRules) -> GroundRect {
        var r = car
        let w = rules.roofLandingWidth
        if direction.x > 0 { r.minX = car.maxX; r.maxX = car.maxX + w }
        if direction.x < 0 { r.maxX = car.minX; r.minX = car.minX - w }
        if direction.y > 0 { r.minZ = car.maxZ; r.maxZ = car.maxZ + w }
        if direction.y < 0 { r.maxZ = car.minZ; r.minZ = car.minZ - w }
        return r
    }
}
