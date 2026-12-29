import simd

/// VISUAL_STEP 10: kürəyin və düşən qar qatının qaldırdığı hissəciklər. RealityKit-dən asılı deyil.
struct SnowSpray {
    enum Kind: Equatable { case dust, grain, chip, cloud }

    struct Particle {
        var kind: Kind
        var position: SIMD3<Float>
        var velocity: SIMD3<Float>
        /// Başlanğıc radius və saniyədə böyüməsi.
        var radius: Float
        var growth: Float
        var alpha: Float
        var life: Float
        var age: Float = 0
        /// Forma və fırlanma üçün sabit təsadüfi ədəd, 0...1.
        var seed: Float
        /// Qarüfürənin şırnağı: hündürdən gedir, kürəyin qabağını örtmür.
        var isJet = false

        var size: Float { radius + growth * age }
        /// Tez yaranır, yumşaq itir.
        var opacity: Float {
            let t = min(age / life, 1), rise = min(age / 0.06, 1)
            return kind == .chip || kind == .grain ? alpha * min((1 - t) * 4, 1) : alpha * rise * (1 - t * t) * (1 - t)
        }
    }

    static let capacity = 1200
    /// Bundan yavaş hərəkətdə toz qalxmır.
    static let quietSpeed: Float = 0.4

    private(set) var particles: [Particle] = []
    /// Zəif telefonda hissəciklərin payı, 0...1.
    var density: Float = 1
    private var random = SeededRandom(seed: 7)
    private var dustDue: Float = 0
    private var chipDue: Float = 0
    private var slideDue: Float = 0
    private var tossDue: Float = 0

    /// Saniyədə qalxan toz: sürətlə çoxalır, boş kürəkdə azdır.
    static func dustRate(_ contact: ShovelContact) -> Float {
        guard contact.speed > quietSpeed else { return 0 }
        let pace = min((contact.speed - quietSpeed) / 3.2, 1.6)
        return 640 * pace * pace.squareRoot() * (0.45 + 0.55 * min(contact.load / 0.12, 1))
    }

    /// Qar buludunun kürəyin qabağını örtməməsi üçün: oyunçu ilə tiyə arasında hissəcik görünmür, qabaqda yarıdan şəffafdır.
    static func clearing(at p: SIMD3<Float>, shovel: Shovel) -> Float {
        let d = SIMD2(p.x, p.z) - shovel.position, h = shovel.heading
        let along = dot(d, h), across = abs(d.x * h.y - d.y * h.x)
        let aside = smooth(0.7, 1.1, across)
        let ahead = 0.6 * smooth(-0.05, 0.15, along) + 0.4 * smooth(1.2, 2.6, along)
        return aside + (1 - aside) * ahead
    }

    private static func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }

    mutating func clear() { particles.removeAll(keepingCapacity: true) }

    mutating func update(dt: Float, on grid: SnowGrid) {
        guard dt > 0 else { return }
        for i in particles.indices {
            var p = particles[i]
            p.age += dt
            let isSolid = p.kind == .chip || p.kind == .grain
            p.velocity *= exp(-dt * (isSolid ? 0.6 : p.kind == .cloud ? 2.4 : 1.3))
            p.velocity.y -= dt * (isSolid ? 9.8 : 0.25)
            p.position += p.velocity * dt
            let floor = grid.thickness(at: [p.position.x, p.position.z])
            if p.position.y < floor {
                p.position.y = floor
                // Qırıntı bir-iki dəfə atılıb qarda qalır, qar dənəsi dərhal itir.
                if p.velocity.y > 0 {
                    // Qalxan hissəcik yığının dik üzü ilə yuxarı sürüşür.
                } else if p.kind == .chip { p.velocity *= SIMD3(0.45, -0.3, 0.45) } else if p.kind == .grain { p.age = p.life } else { p.velocity.y = 0 }
            }
            particles[i] = p
        }
        particles.removeAll { $0.age >= $0.life }
    }

    // MARK: Kürək

    /// Hissəcik yalnız tiyənin qara həqiqətən dəydiyi nöqtələrdən çıxır.
    mutating func dig(_ shovel: Shovel, on grid: SnowGrid, dt: Float) {
        guard shovel.isDown, dt > 0 else { return }
        let contact = shovel.contact, h = shovel.heading, side = SIMD2<Float>(-h.y, h.x)
        let half = grid.config.bladeWidth / 2, forward = h * contact.speed
        // Qarüfürən qarı içəri udur, ağzından az toz çıxır.
        dustDue += Self.dustRate(contact) * dt * (grid.config.throwReach > 0 ? 0.3 : 1)
        while dustDue >= 1 {
            dustDue -= 1
            // Yarısı tiyənin ağzından, yarısı yığının təzə qara girdiyi ön kənardan. Ortada az, yanlarda çoxdur.
            let r = value(-1, 1), across = (r < 0 ? -1 : 1) * abs(r).squareRoot() * half
            var p = shovel.position + side * across + h * value(0.05, 0.18)
            if value(0, 1) < 0.5 { p = toe(from: p, h, on: grid) }
            let depth = grid.thickness(at: p)
            guard depth > grid.config.clearThickness else { continue }
            let out = side * (across / half) * value(0.4, 1.5), start = SIMD3(p.x, depth + 0.02, p.y)
            if value(0, 1) < 0.55 {
                // Dənələr yığının üstündən aşıb düşür.
                let v = forward * value(0.95, 1.3) + out
                add(Particle(kind: .grain, position: start, velocity: [v.x, value(1.2, 3.2), v.y],
                             radius: value(0.005, 0.015), growth: 0, alpha: 0.95, life: value(0.4, 0.9), seed: value(0, 1)))
            } else {
                let v = forward * value(1.0, 1.3) + out
                add(Particle(kind: .dust, position: start, velocity: [v.x, value(0.6, 1.5), v.y],
                             radius: value(0.05, 0.12), growth: value(0.3, 0.6), alpha: value(0.45, 0.8),
                             life: value(0.5, 1.1), seed: value(0, 1)))
            }
        }

        guard contact.speed > Self.quietSpeed else { return }
        chipDue += 170 * min(contact.speed / 3, 1.5) * dt
        while chipDue >= 1 {
            chipDue -= 1
            let across = value(-half, half), p = shovel.position + side * across + h * value(0.05, 0.12)
            // Buz bir dəfə qırılır: kürək keçmiş yerdə qırıntı yoxdur.
            guard let i = grid.freeIndex(at: p), grid.kind[i] == .ice, grid.bonded[i] > 0 else { continue }
            let v = forward * value(0.95, 1.5) + side * (across / half * 0.9 + value(-0.6, 0.6))
            add(Particle(kind: .chip, position: [p.x, grid.thickness[i] + 0.02, p.y], velocity: [v.x, value(1.6, 3.4), v.y],
                         radius: value(0.008, 0.024), growth: 0, alpha: 1, life: value(0.7, 1.5), seed: value(0, 1)))
        }
    }

    /// Yığının qabaqda bitdiyi yer.
    private func toe(from p: SIMD2<Float>, _ h: SIMD2<Float>, on grid: SnowGrid) -> SIMD2<Float> {
        var q = p
        for _ in 0..<14 where grid.thickness(at: q) > grid.config.initialThickness * 1.6 { q += h * grid.config.cellSize }
        return grid.freeIndex(at: q) == nil ? p : q
    }

    // MARK: Qarüfürən

    /// Borunun ağzından çıxan şırnaq. Dənələr hesabdakı qarla eyni anda, eyni yerə çatır.
    mutating func toss(_ snow: ThrownSnow, mouth: SIMD3<Float>, dt: Float) {
        tossDue += min(500 + snow.volume / max(dt, 0.001) * 2500, 1000) * dt
        while tossDue >= 1 {
            tossDue -= 1
            let isGrain = value(0, 1) < 0.45, time = snow.left * value(0.85, 1.05)
            let end = SIMD3(snow.to.x + value(-0.3, 0.3), 0.3, snow.to.y + value(-0.3, 0.3))
            // Hava müqaviməti və ağırlıq update-dəki kimidir, sürət oradan tərsinə hesablanır.
            let drag: Float = isGrain ? 0.6 : 1.3, gravity: Float = isGrain ? 9.8 : 0.25
            let reach = (1 - exp(-drag * time)) / drag
            var v = (end - mouth) / reach
            v.y += (gravity * time / drag - gravity / drag * reach) / reach
            v += SIMD3(value(-0.35, 0.35), value(-0.3, 0.3), value(-0.35, 0.35))
            // Eyni kadrın dənələri borunun ağzında topalanmasın: hərəsi bir az əvvəl çıxıb.
            let start = mouth + v * value(0, 0.05) + SIMD3(value(-0.04, 0.04), value(-0.04, 0.04), value(-0.04, 0.04))
            add(Particle(kind: isGrain ? .grain : .dust, position: start, velocity: v,
                         radius: isGrain ? value(0.007, 0.02) : value(0.08, 0.13), growth: isGrain ? 0 : value(0.2, 0.4),
                         alpha: isGrain ? 0.95 : value(0.7, 1.0), life: isGrain ? time * 1.2 : time, age: 0.05, seed: value(0, 1), isJet: true))
        }
    }

    // MARK: Maşının qarı

    /// Sürüşən qatın kənarından toz tökülür.
    mutating func slide(_ roof: RoofSnow, dt: Float) {
        guard case .falling(let t) = roof.state, t > 0.25 else { return }
        slideDue += 90 * t * dt
        while slideDue >= 1 {
            slideDue -= 1
            let edge = rim(of: roof), v = roof.direction * value(0.2, 0.8)
            add(Particle(kind: .dust, position: [edge.x, value(0.7, 1.3) - max(0, t - 0.65) * 1.5, edge.y], velocity: [v.x, value(-0.9, 0), v.y],
                         radius: value(0.05, 0.12), growth: 0.3, alpha: value(0.2, 0.35), life: value(0.6, 1.1), seed: value(0, 1)))
        }
    }

    /// Qat yerə dəyəndə qalxan bulud: maşından kənara yayılır.
    mutating func land(_ roof: RoofSnow, rules: NightRules) {
        let area = roof.landing(rules), out = roof.direction, along = SIMD2<Float>(-out.y, out.x)
        for i in 0..<150 {
            let p = SIMD2(value(area.minX, area.maxX), value(area.minZ, area.maxZ))
            let v = out * value(0.4, 3.0) + along * value(-0.9, 0.9)
            if i % 3 == 0 {
                add(Particle(kind: .grain, position: [p.x, 0.35, p.y], velocity: [v.x, value(1, 3), v.y],
                             radius: value(0.006, 0.014), growth: 0, alpha: 0.9, life: value(0.5, 1.0), seed: value(0, 1)))
            } else {
                add(Particle(kind: .cloud, position: [p.x, value(0.2, 0.5), p.y], velocity: [v.x, value(0.3, 1.5), v.y],
                             radius: value(0.14, 0.28), growth: value(0.25, 0.5), alpha: value(0.18, 0.34), life: value(1.0, 2.4), seed: value(0, 1)))
            }
        }
    }

    private mutating func rim(of roof: RoofSnow) -> SIMD2<Float> {
        let c = roof.car, out = roof.direction, s = value(-0.45, 0.45)
        return out.x != 0 ? [c.center.x + out.x * (c.size.x / 2 + 0.1), c.center.y + s * c.size.y]
            : [c.center.x + s * c.size.x, c.center.y + out.y * (c.size.y / 2 + 0.1)]
    }

    private mutating func value(_ a: Float, _ b: Float) -> Float { .random(in: a...b, using: &random) }

    private mutating func add(_ p: Particle) {
        if density < 1, value(0, 1) > density { return }
        if particles.count < Self.capacity { particles.append(p) }
    }
}

/// Yüngül yağan qar: yeri yalnız vaxtdan asılıdır, qutu kamera ilə gedir, dənələr isə dünyada qalır.
struct SnowFall {
    static let count = 560
    /// Çovğunda dənə sayı.
    static let stormCount = 1500
    private let seeds: [SIMD4<Float>]

    init() {
        var random = SeededRandom(seed: 11)
        seeds = (0..<Self.stormCount).map { _ in
            SIMD4(.random(in: 0..<1, using: &random), .random(in: 0..<1, using: &random), .random(in: 0..<1, using: &random), .random(in: 0..<1, using: &random))
        }
    }

    /// Küləyin gücünə görə neçə dənə görünür.
    static func visible(wind: Float) -> Int { count + Int(Float(stormCount - count) * min(max(wind, 0), 1)) }

    /// Küləyin apardığı istiqamət, m/s.
    static func drift(_ wind: Float) -> SIMD2<Float> { [5.5 * wind, 2.2 * wind] }

    /// `alpha` qutunun kənarında sıfıra enir ki, dənə birdən yaranmasın.
    func flake(_ i: Int, time: Float, center: SIMD2<Float>, size: SIMD3<Float>, wind: Float = 0) -> (position: SIMD3<Float>, radius: Float, alpha: Float) {
        let s = seeds[i], phase = s.w * 40, push = Self.drift(wind) * (0.75 + 0.5 * s.w)
        let fall = (0.55 + 0.5 * s.w) * (1 + 1.2 * wind)
        var p = SIMD3(s.x * size.x + time * (0.22 + push.x) + sin(time * 0.9 + phase) * 0.14,
                      s.y * size.y - time * fall,
                      s.z * size.z + time * (0.10 + push.y) + cos(time * 0.7 + phase) * 0.14)
        func wrap(_ v: Float, _ around: Float, _ n: Float) -> Float {
            let d = v - around + n / 2
            return around - n / 2 + d - (d / n).rounded(.down) * n
        }
        p = [wrap(p.x, center.x, size.x), wrap(p.y, size.y / 2, size.y), wrap(p.z, center.y, size.z)]
        let inset = min(size.x / 2 - abs(p.x - center.x), size.z / 2 - abs(p.z - center.y), size.y - p.y, p.y + 0.2)
        return (p, 0.004 + 0.005 * s.w, min(max(inset / 0.6, 0), 1))
    }
}
