import Testing
import simd
@testable import SehereQeder

/// VISUAL_STEP 10: hissəciklər yalnız təmasdan çıxır, sürətlə çoxalır və kürəyin qabağını örtmür.
struct ParticleTests {
    private func run(kind: SnowKind = .fresh, frames: Int = 60, input: SIMD2<Float> = [0, 1], raised: Bool = false,
                     each: (SnowSpray, Shovel) -> Void = { _, _ in }) -> (spray: SnowSpray, shovel: Shovel, grid: SnowGrid) {
        let grid = SnowGrid()
        grid.fill { _ in kind }
        var shovel = Shovel(position: [0, 8], config: grid.config), spray = SnowSpray()
        for _ in 0..<frames {
            shovel.drive(dt: 1 / 60, input: input, isRaised: raised, on: grid)
            grid.slide(passes: 3, wall: shovel.bladeCells(on: grid))
            spray.update(dt: 1 / 60, on: grid)
            spray.dig(shovel, on: grid, dt: 1 / 60)
            each(spray, shovel)
        }
        return (spray, shovel, grid)
    }

    @Test func dustNeedsContactAndSpeed() {
        #expect(!run().spray.particles.isEmpty)
        #expect(run(raised: true).spray.particles.isEmpty)
        #expect(run(input: .zero).spray.particles.isEmpty)
        // Təmiz yerdə toz yoxdur.
        let empty = SnowGrid()
        var shovel = Shovel(position: [0, 8], config: empty.config), spray = SnowSpray()
        for _ in 0..<60 {
            shovel.drive(dt: 1 / 60, input: [0, 1], isRaised: false, on: empty)
            spray.dig(shovel, on: empty, dt: 1 / 60)
        }
        #expect(shovel.contact.speed > 1 && spray.particles.isEmpty)
    }

    @Test func dustGrowsWithSpeed() {
        let rates = [Float(0), 0.4, 1, 2, 3, 4].map { SnowSpray.dustRate(ShovelContact(speed: $0, load: 0.1)) }
        #expect(rates[0] == 0 && rates[1] == 0)
        for i in 2..<rates.count { #expect(rates[i] > rates[i - 1]) }
    }

    /// Yeni hissəcik tiyənin enindən kənarda yaranmır.
    @Test func dustStartsAtBlade() {
        _ = run { spray, shovel in
            for p in spray.particles where p.age == 0 {
                let d = SIMD2(p.position.x, p.position.z) - shovel.position
                #expect(abs(d.x) <= 0.81 && -d.y > 0 && -d.y < 1.6)
            }
        }
    }

    @Test func onlyIceBreaksIntoChips() {
        #expect(run(kind: .ice).spray.particles.contains { $0.kind == .chip })
        #expect(!run(kind: .fresh).spray.particles.contains { $0.kind == .chip })
        #expect(!run(kind: .hard).spray.particles.contains { $0.kind == .chip })
    }

    /// Oyunçu ilə tiyə arasında heç nə yoxdur, qabaqda isə ən çoxu yarıdan bir az artıqdır.
    @Test func dustKeepsViewClear() {
        let shovel = Shovel(position: .zero, config: SnowConfig())
        #expect(SnowSpray.clearing(at: [0, 1, 0.5], shovel: shovel) == 0)
        #expect(SnowSpray.clearing(at: [0.3, 1, -0.6], shovel: shovel) <= 0.61)
        #expect(SnowSpray.clearing(at: [1.3, 1, 0.5], shovel: shovel) == 1)
    }

    @Test func everythingFadesAndStaysBounded() {
        var (spray, _, grid) = run(frames: 200)
        #expect(spray.particles.count <= SnowSpray.capacity)
        for p in spray.particles {
            var end = p
            end.age = p.life * 0.99
            #expect(end.opacity < 0.05 && p.position.y >= 0)
        }
        for _ in 0..<180 { spray.update(dt: 1 / 60, on: grid) }
        #expect(spray.particles.isEmpty)
    }

    /// Bulud qatın düşdüyü yerdədir və hissəciklər maşının içindən yox, kənarından başlayır.
    @Test func roofLandingMakesCloud() throws {
        let layout = StreetLayout.first, rules = NightRules(), world = SnowWorld(layout: layout)
        var roof = RoofSnow(car: layout.cars[1], rules: rules), spray = SnowSpray()
        let didPush = roof.push([-1, 0], on: world.grid, rules: rules)
        try #require(didPush)
        while !roof.update(dt: 1 / 60, on: world.grid, rules: rules) {}
        spray.land(roof, rules: rules)
        #expect(spray.particles.filter { $0.kind == .cloud }.count >= 80)
        #expect(spray.particles.allSatisfy { $0.position.x <= roof.car.minX && $0.velocity.x < 0 })
    }

    /// Kamera tərpənəndə dənələr dünyada yerində qalır, kənarda isə görünməz olur.
    @Test func snowfallIsAnchoredToWorld() {
        let fall = SnowFall(), size = SIMD3<Float>(13, 5, 13)
        for i in 0..<SnowFall.count {
            let a = fall.flake(i, time: 3, center: [0, 0], size: size), b = fall.flake(i, time: 3, center: [0.1, 0], size: size)
            #expect(distance(a.position, b.position) < 0.001 || min(a.alpha, b.alpha) < 0.2)
            #expect(fall.flake(i, time: 3.01, center: [0, 0], size: size).position.y < a.position.y || a.position.y < 0.05)
        }
    }

    /// Qarüfürənin dənələri hesabdakı qarın düşdüyü yerə enir.
    @Test func jetLandsWhereSnowLands() {
        let grid = SnowGrid(), snow = ThrownSnow(from: [0, 0], to: [4.8, 0.5], volume: 0.01, left: 0.8)
        var spray = SnowSpray(), last: [SIMD3<Float>] = []
        for _ in 0..<6 { spray.toss(snow, mouth: [0.2, 0.97, 0], dt: 1 / 60) }
        #expect(spray.particles.count > 20 && spray.particles.allSatisfy(\.isJet))
        while !spray.particles.isEmpty { last = spray.particles.map(\.position); spray.update(dt: 1 / 60, on: grid) }
        #expect(!last.isEmpty && last.allSatisfy { distance(SIMD2($0.x, $0.z), snow.to) < 1.2 })
    }

    /// Qarüfürən işləyəndə şırnaq kəsilmir.
    @Test func jetIsDenseWhileBlowing() {
        var world = SnowWorld(layout: .first, config: Tool.blower.config), spray = SnowSpray()
        world.isDriving = true
        world.steer = [0, 1]
        for _ in 0..<80 {
            world.update(dt: 1 / 60)
            spray.update(dt: 1 / 60, on: world.grid)
            if let snow = world.thrown { spray.toss(snow, mouth: [world.shovel.position.x + 0.2, 0.97, world.shovel.position.y], dt: 1 / 60) }
        }
        #expect(spray.particles.count > 200)
    }
}
