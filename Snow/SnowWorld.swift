import simd

/// Qar şəbəkəsi və kürək birlikdə. RealityKit-dən xəbərsizdir.
struct SnowWorld {
    let grid: SnowGrid
    private(set) var shovel: Shovel
    var target: SIMD2<Float>?
    /// Gözdən baxışda oyunçu yeriyir, yuxarıdan baxışda kürək barmağın altına gedir.
    var isDriving = false
    var steer: SIMD2<Float> = .zero
    var isRaised = false

    init(layout: StreetLayout, config: SnowConfig = SnowConfig()) {
        let obstacles = layout.cars + layout.houses
        grid = SnowGrid(config: config) { p in obstacles.contains { $0.contains(p) } }
        grid.fill { layout.snowKind(at: $0) }
        shovel = Shovel(position: layout.shovelStart, config: config)
    }

    /// Kürəyi yerə qoyur. Maneənin üstündədirsə false.
    @discardableResult
    mutating func touchDown(at p: SIMD2<Float>) -> Bool {
        guard shovel.place(at: p, on: grid) else { return false }
        target = p
        return true
    }

    mutating func touchUp() {
        target = nil
        steer = .zero
        if !isDriving { shovel.lift(from: grid) }
    }

    mutating func update(dt: Float) {
        if isDriving {
            shovel.drive(dt: dt, input: steer, isRaised: isRaised, on: grid)
        } else {
            shovel.update(dt: dt, target: target, on: grid)
        }
        grid.slide(passes: grid.config.slidePassesPerFrame, wall: shovel.isDown ? shovel.bladeCells(on: grid) : [])
    }
}
