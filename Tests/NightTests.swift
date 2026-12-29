import simd
import Testing
@testable import SehereQeder

@MainActor
struct NightTests {
    private let layout = StreetLayout.first
    private let rules = NightRules()

    private func run(_ s: GameSession, _ seconds: Float, dt: Float = 1 / 60) {
        for _ in 0..<Int((seconds / dt).rounded()) { s.update(dt: dt) }
    }

    // MARK: Saat

    @Test func clockRunsFourToSevenInFourMinutes() {
        var clock = GameClock(rules: rules)
        #expect(clock.text == "04:00")
        for _ in 0..<(120 * 60) { clock.advance(1 / 60) }
        #expect(["05:29", "05:30"].contains(clock.text))
        #expect(!clock.isOver)
        clock.advance(121)
        #expect(clock.text == "07:00" && clock.isOver)
        clock.advance(50)
        #expect(clock.text == "07:00")
    }

    @Test func pauseStopsTimeAndSnow() {
        let s = GameSession()
        s.startNight(seed: 1)
        run(s, 20)
        s.touchBegan(ground: [0, 8], roof: [0, 8])
        s.touchMoved(ground: [0, 0], roof: [0, 0])
        run(s, 0.2)
        s.pause()
        let clock = s.clockText, snow = s.world.grid.thickness, shovel = s.world.shovel.position
        run(s, 30)
        #expect(s.isPaused && s.clockText == clock && s.world.grid.thickness == snow && s.world.shovel.position == shovel)
        s.resume()
        run(s, 20)
        #expect(s.clockText > clock)
    }

    // MARK: Faiz

    @Test func percentCountsOnlyRoadDoorsAndCarSurroundings() {
        let world = SnowWorld(layout: layout), grid = world.grid
        let coverage = Coverage(grid: grid, layout: layout, rules: rules)
        #expect(coverage.percent(of: grid) == 0)

        func clear(where test: (SIMD2<Float>) -> Bool) {
            for y in 0..<grid.rows { for x in 0..<grid.columns where test(grid.center(x, y)) { grid.set(0, x: x, y: y) } }
        }
        let counted = [layout.road] + layout.doors + layout.cars.map { $0.expanded(by: rules.carMargin) }
        clear { p in !counted.contains { $0.contains(p) } }
        #expect(coverage.percent(of: grid) == 0)          // səki və qar yerləri sayılmır
        clear { layout.road.contains($0) && $0.y < 0 }
        #expect((40...55).contains(coverage.percent(of: grid)))
        clear { p in counted.contains { $0.contains(p) } }
        #expect(coverage.percent(of: grid) == 100)
    }

    // MARK: Qar yerləri

    /// Bütün küçənin və damların qarı ayrılmış yerlərə sığır və oradan geri sürüşmür.
    @Test func allSnowFitsInDumps() {
        let world = SnowWorld(layout: layout), grid = world.grid
        let roofs = layout.cars.reduce(Float(0)) { $0 + $1.area * rules.roofSnowDepth }
        let total = Float(grid.totalVolume) + roofs
        // Küçəyə açılan kənardan arxaya doğru qalxan yığın.
        func depth(_ p: SIMD2<Float>) -> Float? {
            guard let dump = layout.dumps.first(where: { $0.contains(p) }) else { return nil }
            return dump.center.x > 0 ? p.x - dump.minX : dump.maxX - p.x
        }
        var moment: Float = 0
        for y in 0..<grid.rows { for x in 0..<grid.columns { moment += (depth(grid.center(x, y)) ?? 0) * grid.cellArea } }
        let slope = total / moment
        #expect(slope < grid.config.stableSlope)
        for y in 0..<grid.rows {
            for x in 0..<grid.columns { grid.set((depth(grid.center(x, y)) ?? 0) * slope, x: x, y: y) }
        }
        #expect(abs(Float(grid.totalVolume) - total) / total < 0.01)
        grid.slide(passes: 500)
        var outside: Float = 0
        for y in 0..<grid.rows {
            for x in 0..<grid.columns where depth(grid.center(x, y)) == nil { outside += grid.thickness[y * grid.columns + x] * grid.cellArea }
        }
        #expect(outside / total < 0.01)
    }

    // MARK: Dam qarı

    @Test(arguments: [SIMD2<Float>(1, 0), [-1, 0.2], [0, 1], [0.1, -1]])
    func roofSnowFallsWholeAndJoinsGround(swipe: SIMD2<Float>) {
        let s = GameSession()
        s.startNight(seed: 3)
        let total = s.totalSnow, ground = s.world.grid.totalVolume
        let car = layout.cars[1].center
        s.touchBegan(ground: car, roof: car)
        s.touchMoved(ground: car + swipe, roof: car + swipe)
        s.touchMoved(ground: car + swipe * 3, roof: car + swipe * 3)
        #expect(!s.world.shovel.isDown)   // qarı itələyən barmaq kürəyi yerə qoymur
        s.touchEnded()
        run(s, 0.5)
        #expect(s.world.grid.totalVolume == ground)
        run(s, 1)
        #expect(s.roofs[1].state == .landed && s.roofs[0].state == .resting)
        #expect(abs(s.world.grid.totalVolume - ground - Double(s.roofs[1].volume)) < 0.005)
        #expect(abs(s.totalSnow - total) < 0.005)
    }

    // MARK: Əşyalar

    @Test func itemsAreHiddenThenFoundOnceAndChosen() throws {
        let s = GameSession()
        s.startNight(seed: 5)
        #expect(Set(s.items.map(\.kind)).count == 5)
        #expect(s.items.allSatisfy { s.world.grid.thickness(at: $0.position) > 0.05 })
        run(s, 1)
        #expect(s.pendingItem == nil)
        for item in s.items {
            let c = s.world.grid.cell(at: item.position)
            for y in c.y - 1...c.y + 1 { for x in c.x - 1...c.x + 1 { s.world.grid.set(0, x: x, y: y) } }
        }
        run(s, 0.5)
        #expect(s.items.allSatisfy { $0.state == .found })
        for kind in NightPlan.practice.items {
            let item = try #require(s.items.first { $0.kind == kind })
            s.decide(item, sell: kind == .ring)
            s.decide(item, sell: true)   // ikinci dəfə dəyişmir
        }
        let result = NightResult(percent: 80, items: s.items, someoneSlipped: false, rules: rules)
        #expect(result.stars == 2)
        #expect(result.money == 80 + 200)
        #expect(result.respect == 15 + 5 + 20 + 15 + 10)
    }

    @Test func itemsAreReachableForManySeeds() {
        let grid = SnowWorld(layout: layout).grid
        for seed in 0..<200 as Range<UInt64> {
            var random = SeededRandom(seed: seed)
            let items = GameSession.hideItems(NightPlan.practice.items, layout: layout, grid: grid, using: &random)
            #expect(items.count == 5 && items.allSatisfy { grid.freeIndex(at: $0.position) != nil })
        }
    }

    // MARK: Səhər

    @Test func peopleUseClearPathAndOneSlipsOnSnow() {
        let snowy = SnowWorld(layout: layout).grid
        let inSnow = MorningPlan.walkers(grid: snowy, layout: layout, rules: rules)
        #expect(inSnow.count == 3)
        #expect(inSnow.count { $0.slipAt != nil } == 1)

        // Yalnız dolama bir cığır təmizdir: adam onu seçir və sürüşmür.
        let grid = SnowWorld(layout: layout).grid
        let trail = [GroundRect(minX: -4.2, maxX: 1.2, minZ: -8, maxZ: -6), GroundRect(minX: -0.6, maxX: 1.2, minZ: -8, maxZ: 12)]
        for y in 0..<grid.rows {
            for x in 0..<grid.columns where trail.contains(where: { $0.contains(grid.center(x, y)) }) { grid.set(0, x: x, y: y) }
        }
        let walk = layout.walks[0]
        let path = MorningPlan.path(from: walk.from, to: walk.to, grid: grid) ?? []
        #expect(path.count > 10)
        #expect(MorningPlan.firstSnow(on: path, grid: grid, limit: rules.slipThickness) == nil)
        #expect(path.allSatisfy { !layout.isBlocked($0) })
    }

    @Test func fullNightEndsWithResultAndRestarts() {
        let s = GameSession()
        s.startNight(seed: 9)
        run(s, 239, dt: 1 / 30)
        #expect(s.phase == .playing)
        run(s, 2, dt: 1 / 30)
        #expect(s.phase == .morning)
        run(s, 9, dt: 1 / 30)
        #expect(s.phase == .result)
        #expect(s.result?.stars == 0 && s.result?.someoneSlipped == true)
        s.startNight(seed: 10)
        #expect(s.phase == .playing && s.percent == 0 && s.clockText == "04:00" && s.result == nil)
    }

    /// Barmağı insan sürəti ilə (4 m/s) hərəkət etdirən bot bir gecədə yaxşı nəticə ala bilir.
    @Test func nightIsWinnable() {
        let s = GameSession()
        s.startNight(seed: 11)
        let before = s.totalSnow
        func stroke(_ a: SIMD2<Float>, _ b: SIMD2<Float>) {
            guard s.phase == .playing else { return }
            s.touchBegan(ground: a, roof: a)
            let steps = Int(distance(a, b) / 4 * 30)
            for i in 1...max(steps, 1) {
                s.touchMoved(ground: a + (b - a) * Float(i) / Float(max(steps, 1)), roof: [99, 99])
                s.update(dt: 1 / 30)
            }
            for _ in 0..<120 where distance(s.world.shovel.position, b) > 0.25 { s.update(dt: 1 / 30) }
            s.touchEnded()
            for _ in 0..<9 { s.update(dt: 1 / 30) }   // barmağı qaldırıb yerini dəyişir
        }
        var passes = 0
        while s.phase == .playing, passes < 4 {
            passes += 1
            // Maşın aralarından sağdakı qar yerinə, qalan sıralarda sola.
            for z in stride(from: Float(-11.1), through: 11.1, by: 1.35) {
                let byCar = layout.cars.contains { $0.expanded(by: 0.85).contains([2.5, z]) }
                if byCar { stroke([0.4, z], [-3.3, z]) } else { stroke([-2.1, z], [5.6, z]) }
            }
            stroke([0.7, 11], [0.7, -11])
        }
        print("BOT faiz: \(s.percent), dövrə: \(passes), saat: \(s.clockText)")
        #expect(s.percent >= 60)
        #expect(abs(s.totalSnow - before) / before < 0.001)
    }

    // MARK: Gözdən baxış

    private func firstPerson(seed: UInt64 = 21) -> GameSession {
        let s = GameSession()
        s.isFirstPerson = true
        s.startNight(seed: seed)
        return s
    }

    @Test func walkingForwardClearsPathAndTurns() {
        let s = firstPerson()
        let start = s.world.shovel.position
        s.steer([0, 1])
        run(s, 2)
        let straight = s.world.shovel
        #expect(straight.position.y < start.y - 2 && abs(straight.position.x - start.x) < 0.01)
        #expect(s.world.grid.thickness(at: straight.position + [0, 1]) < 0.02)
        #expect(s.world.grid.thickness(at: straight.position + [0, -0.25]) > 0.2)
        #expect(abs(distance(straight.body, straight.position) - 1.75) < 0.001)
        s.steer([1, 0])
        run(s, 0.4)
        #expect(s.world.shovel.heading.x > 0.2)   // sağa çəkəndə sağa dönür
        s.touchEnded()
        run(s, 1)
        let p = s.world.shovel.position
        run(s, 1)
        #expect(distance(p, s.world.shovel.position) < 0.01)
    }

    @Test func backingUpAndRaisedShovelLeaveSnowAlone() {
        let s = firstPerson()
        s.isShovelRaised = true
        let before = s.world.grid.thickness
        s.steer([0, 1])
        run(s, 1.5)
        s.isShovelRaised = false
        s.steer([0.3, -1])
        run(s, 1)
        #expect(!s.world.shovel.isDown)
        #expect(s.world.grid.thickness == before)
    }

    /// Təsadüfi gəzinti: qar itmir, bədən maşına girmir, oyunçu heç yerdə ilişib qalmır.
    @Test func walkerNeverClipsOrGetsStuck() {
        let s = firstPerson()
        let total = s.totalSnow
        var random = SeededRandom(seed: 4)
        // Şəbəkə xanası qədər (yarısı 5 sm) dəqiqlik.
        func isInside(_ p: SIMD2<Float>) -> Bool {
            [SIMD2<Float>(0.07, 0), [-0.07, 0], [0, 0.07], [0, -0.07]].allSatisfy { layout.isBlocked(p + $0) }
        }
        for _ in 0..<60 {
            s.steer([.random(in: -1...1, using: &random), .random(in: -0.6...1, using: &random)])
            for _ in 0..<60 {
                s.update(dt: 1 / 60)
                let shovel = s.world.shovel
                #expect(!isInside(shovel.position) && !isInside(shovel.body))
            }
            let p = s.world.shovel.position
            s.steer([0.4, -1])
            run(s, 0.7)
            // Arxası divardırsa, irəli yol açıqdır.
            if distance(p, s.world.shovel.position) < 0.1 { s.steer([-0.4, 1]); run(s, 0.7) }
            #expect(distance(p, s.world.shovel.position) > 0.1)
        }
        #expect(abs(s.totalSnow - total) / total < 0.001)
    }

    /// Yeriyən bot da gecəni ulduzla bitirə bilir.
    @Test func firstPersonNightIsWinnable() {
        let s = firstPerson()
        func go(_ to: SIMD2<Float>, raised: Bool, limit: Float) {
            s.isShovelRaised = raised
            var time: Float = 0
            while s.phase == .playing, time < limit, distance(s.world.shovel.position, to) > 0.45 {
                let shovel = s.world.shovel, d = to - shovel.body, h = shovel.heading
                let angle = atan2(h.x * d.y - h.y * d.x, dot(h, d))
                s.steer([angle * 2, abs(angle) < 0.5 ? 1 : 0])
                s.update(dt: 1 / 30)
                time += 1 / 30
            }
            s.steer([0, -1])
            for _ in 0..<12 { s.update(dt: 1 / 30) }
        }
        // Maşınların yanını uzununa, sonra qalan yolu sıra-sıra: bir dəfə yuxarı, bir dəfə aşağı.
        var up = true
        while s.phase == .playing {
            let way: Float = up ? -1 : 1
            go([0.75, -9.3 * way], raised: true, limit: 5)
            go([0.75, 11 * way], raised: false, limit: 10)
            for i in 0..<17 {
                let z = (10.8 - Float(i) * 1.35) * way
                let byCar = layout.cars.contains { $0.expanded(by: 0.85).contains([2.5, z]) }
                if byCar { go([0, z], raised: true, limit: 3); go([-3.2, z], raised: false, limit: 3) }
                else { go([-1.0, z], raised: true, limit: 3); go([5.4, z], raised: false, limit: 5) }
            }
            up.toggle()
        }
        print("BOT gözdən faiz: \(s.percent)")
        // Step 5-dən bərk qar və buz adi kürəyə müqavimət göstərir, ona görə hədd əvvəlki 50-dən aşağıdır.
        #expect(s.percent >= 42)
        while s.phase == .morning {
            if let item = s.pendingItem { s.decide(item, sell: false) }
            s.update(dt: 1 / 30)
        }
        #expect((s.result?.stars ?? 0) >= 1)
    }
}
