import simd

/// Qarüfürənin atdığı, hələ havada olan qar.
struct ThrownSnow: Sendable {
    let from: SIMD2<Float>
    let to: SIMD2<Float>
    /// m³
    let volume: Float
    var left: Float
}

/// Qar şəbəkəsi və kürək birlikdə. RealityKit-dən xəbərsizdir.
struct SnowWorld {
    let grid: SnowGrid
    private(set) var shovel: Shovel
    var target: SIMD2<Float>?
    /// Gözdən baxışda oyunçu yeriyir, yuxarıdan baxışda kürək barmağın altına gedir.
    var isDriving = false
    var steer: SIMD2<Float> = .zero
    var isRaised = false
    /// Gecə boyu yağan qar, m/s.
    var snowRate: Float = 0
    private(set) var airborne: [ThrownSnow] = []
    /// Bu kadrda atılan qar.
    private(set) var thrown: ThrownSnow?
    private let dumps: [GroundRect]
    private var random = SeededRandom(seed: 17)

    init(layout: StreetLayout, config: SnowConfig = SnowConfig()) {
        var config = config
        config.downhill = layout.pull
        grid = SnowGrid(config: config, isBlocked: layout.isBlocked, isSlick: layout.isSlick)
        grid.fill(kind: layout.snowKind, depth: layout.depth, stuck: layout.stuck)
        dumps = layout.dumps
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

    /// Əldəki aləti dəyişir. Tiyənin saxladığı qar olduğu yerdə tökülür, havadakı qar uçmağa davam edir.
    mutating func swapTool(to config: SnowConfig) -> Bool {
        guard let new = shovel.swapped(to: config, isWalking: isDriving, on: grid) else { return false }
        target = nil
        steer = .zero
        shovel.lift(from: grid)
        grid.adopt(config)
        shovel = new
        return true
    }

    mutating func update(dt: Float) {
        if isDriving {
            shovel.drive(dt: dt, input: steer, isRaised: isRaised, on: grid)
        } else {
            shovel.update(dt: dt, target: target, on: grid)
        }
        grid.snow(rate: snowRate, dt: dt)
        fly(dt: dt)
        grid.slide(passes: grid.config.slidePassesPerFrame, wall: shovel.isDown ? shovel.bladeCells(on: grid) : [])
    }

    // MARK: Qarüfürən

    var airborneVolume: Double { airborne.reduce(0) { $0 + Double($1.volume) } }

    /// Borunun baxdığı yer: ən yaxın qar yeri, çatmırsa ona tərəf ən uzaq nöqtə.
    var throwTarget: SIMD2<Float> {
        let p = shovel.position
        func nearest(_ r: GroundRect) -> SIMD2<Float> {
            let inset = min(0.8, r.size.min() / 2)
            return simd_clamp(p, [r.minX + inset, r.minZ + inset], [r.maxX - inset, r.maxZ - inset])
        }
        guard let goal = dumps.map(nearest).min(by: { distance($0, p) < distance($1, p) }) else { return p + shovel.heading * 2 }
        let d = goal - p, far = length(d)
        // Qar yerinin içində boru irəli baxır.
        guard far > 1.2 else { return p + shovel.heading * 1.8 }
        return p + d / far * min(far, grid.config.throwReach)
    }

    private mutating func fly(dt: Float) {
        thrown = nil
        if shovel.contact.thrown > 0 {
            let spread = SIMD2<Float>(.random(in: -0.35...0.35, using: &random), .random(in: -0.35...0.35, using: &random))
            let snow = ThrownSnow(from: shovel.position, to: throwTarget + spread, volume: shovel.contact.thrown, left: grid.config.throwTime)
            airborne.append(snow)
            thrown = snow
        }
        for i in airborne.indices { airborne[i].left -= dt }
        for snow in airborne where snow.left <= 0 { grid.drop(volume: snow.volume, at: snow.to, radius: 0.32) }
        airborne.removeAll { $0.left <= 0 }
    }

    /// Gecə bitəndə havadakı qar da yerə düşür.
    mutating func landAll() {
        for snow in airborne { grid.drop(volume: snow.volume, at: snow.to, radius: 0.32) }
        airborne = []
    }
}
