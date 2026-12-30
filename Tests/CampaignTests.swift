import Foundation
import simd
import Testing
@testable import SehereQeder

@MainActor
struct CampaignTests {
    private func store() -> ProgressStore { ProgressStore(url: URL.temporaryDirectory.appending(path: "t-\(UUID().uuidString)/progress.json")) }

    private func result(_ plan: NightPlan, percent: Int, items: [LostItem] = []) -> NightResult {
        NightResult(percent: percent, items: items, someoneSlipped: false, rules: NightRules().adapted(to: plan))
    }

    // MARK: Saxlama

    @Test func progressSurvivesRelaunch() throws {
        let store = store()
        #expect(store.load() == Progress())
        var p = Progress()
        (p.money, p.respect, p.knowsBasics) = (321, 45, true)
        p.stars = [1: 3, 2: 1]
        p.found = ["ring": 2]
        let didBuy = p.buy(.breaker)
        #expect(didBuy)
        try store.save(p)
        #expect(store.load() == p)
        // Üstünə yazanda köhnəsi qalmır.
        p.money = 5
        try store.save(p)
        #expect(store.load().money == 5)
    }

    @Test func brokenSaveIsSetAsideNotLost() throws {
        let store = store()
        try store.save(Progress())
        let junk = Data("{yarımçıq".utf8)
        try junk.write(to: store.url)
        #expect(store.load() == Progress())
        #expect(try Data(contentsOf: store.url.appendingPathExtension("broken")) == junk)
    }

    /// Köhnə və ya gələcək versiyanın faylı oyunu sıfırlamır.
    @Test func oldAndUnknownFieldsAreTolerated() throws {
        let p = try JSONDecoder().decode(Progress.self, from: Data(#"{"money":70,"tools":["wide","laser"],"tool":"laser","future":1}"#.utf8))
        #expect(p.money == 70 && p.respect == 0 && p.tools == [.shovel, .wide] && p.tool == .shovel)
        let cheat = try JSONDecoder().decode(Progress.self, from: Data(#"{"money":-5,"tool":"blower"}"#.utf8))
        #expect(cheat.money == 0 && cheat.tool == .shovel)
    }

    @Test func campaignSavesEveryChange() {
        let store = store()
        var rich = Progress()
        rich.money = 1000
        try? store.save(rich)
        let campaign = Campaign(store: store)
        #expect(campaign.buy(.wide) && store.load().tools.contains(.wide))
        campaign.equip(.shovel)
        campaign.learnedBasics()
        #expect(store.load().tool == .shovel && store.load().knowsBasics)
        #expect(Campaign(store: store).progress == campaign.progress)
    }

    // MARK: Mağaza

    @Test func shopTakesMoneyOnce() {
        var p = Progress()
        #expect(p.offer(.shovel) == .owned && p.offer(.breaker) == .missing(120))
        let early = p.buy(.breaker)
        #expect(!early && p.money == 0 && p.tools == [.shovel])
        p.money = 150
        let bought = p.buy(.breaker), again = p.buy(.breaker)
        #expect(bought && !again && p.money == 30 && p.tool == .breaker)
        p.equip(.blower)
        #expect(p.tool == .breaker)   // alınmamış alət ələ götürülmür
        p.money = 200
        let exact = p.buy(.wide)
        #expect(exact && p.money == 0)
    }

    @Test func pricesGrowWithPower() {
        #expect(Tool.shovel.price == 0 && Tool.breaker.price < Tool.wide.price && Tool.wide.price < Tool.blower.price)
        #expect(Set(Tool.allCases.map(\.name)).count == 4 && Set(Tool.allCases.map(\.symbol)).count == 4)
    }

    // MARK: Gecələr

    @Test func tenNightsEachBringSomethingNew() throws {
        let plans = try NightPlan.load()
        #expect(plans.map(\.number) == Array(1...10))
        #expect(Set(plans.map(\.title)).count == 10 && Set(plans.map(\.news)).count == 10 && Set(plans.map(\.story.text)).count == 10)
        #expect(!plans[0].hard && !plans[0].ice && plans[1].hard && !plans[1].ice && plans[2].ice)
        #expect(plans[3].street == .narrow && plans[8].wind == 1 && plans[8].fall > plans[5].fall && plans[6].crust)
        #expect(plans.prefix(3).map(\.street) == [.quiet, .bakery, .school])
        // Kolleksiya on gecəyə tam yığılır, nişan yalnız sonda çıxır.
        #expect(Set(plans.flatMap(\.items)) == Set(LostItemKind.allCases))
        #expect(plans.filter { $0.items.contains(.badge) }.map(\.number) == [10])
        for plan in plans {
            #expect(plan.items.count == 5 && Set(plan.items).count == 5)
            for stars in [plan.stars, plan.walkingStars] { #expect(stars.count == 3 && stars == stars.sorted() && stars[0] > 0 && stars[2] <= 90) }
        }
    }

    @Test func streetsOpenWithRespectAndNightsInOrder() throws {
        let plans = try NightPlan.load()
        var p = Progress()
        #expect(p.gate(plans[0]) == .open && p.gate(plans[1]) == .needsNight(1) && p.current(in: plans)?.number == 1)
        for plan in plans.prefix(3) { p.finish(plan, result(plan, percent: 50), items: []) }
        #expect(p.money == 150 && p.respect == 15)
        #expect(p.gate(plans[3]) == .needsRespect(40) && p.current(in: plans)?.number == 3)
        p.respect = 40
        #expect(p.gate(plans[3]) == .open && p.current(in: plans)?.number == 4)
        // Ulduzsuz gecə növbətini açmır, pis təkrar ən yaxşı nəticəni silmir.
        p.finish(plans[3], result(plans[3], percent: 5), items: [])
        #expect(p.gate(plans[4]) == .needsNight(4))
        p.finish(plans[0], result(plans[0], percent: 95), items: [])
        p.finish(plans[0], result(plans[0], percent: 0), items: [])
        #expect(p.stars[1] == 3)
    }

    /// Əşyaların hamısını deyil, orta hissəsini qaytaran oyunçu küçələri təkrar oynamadan açır.
    @Test func respectIsReachableWithoutGrinding() throws {
        let plans = try NightPlan.load()
        var p = Progress()
        for plan in plans {
            #expect(p.gate(plan) == .open, "gecə \(plan.number), hörmət \(p.respect)")
            let items = plan.items.sorted { $0.respect < $1.respect }.prefix(3).map { LostItem(kind: $0, position: .zero, state: .returned) }
            p.finish(plan, result(plan, percent: plan.stars[0], items: items), items: items)
        }
        #expect(p.isDone(10))
    }

    @Test func resultIsCountedOnceAndFillsCollection() throws {
        let campaign = Campaign(store: store()), session = GameSession()
        var rules = NightRules()
        rules.forcedDuration = 2
        let quick = GameSession(rules: rules)
        campaign.start(quick)
        #expect(quick.plan.number == 1 && quick.tutorial?.step == .push)
        while quick.phase != .result { quick.update(dt: 1 / 30) }
        campaign.collect(quick)
        let money = campaign.progress.money
        campaign.collect(quick)
        campaign.collect(session)   // bitməmiş gecə sayılmır
        #expect(campaign.progress.money == money)
        campaign.selected = 5
        campaign.start(quick)
        #expect(quick.phase == .result)   // bağlı gecə başlamır

        var p = Progress()
        let items = [LostItem(kind: .ring, position: .zero, state: .sold), LostItem(kind: .key, position: .zero, state: .returned), LostItem(kind: .toy, position: .zero)]
        p.finish(.practice, result(.practice, percent: 10, items: items), items: items)
        p.finish(.practice, result(.practice, percent: 10, items: items), items: items)
        #expect(p.count(.ring) == 2 && p.count(.key) == 2 && p.count(.toy) == 0)
    }

    /// Eyni sessiyada küçə dəyişəndə faiz, qaydalar və əşyalar yeni gecənindir.
    @Test func switchingNightRebuildsEverything() throws {
        let s = GameSession()
        for plan in try NightPlan.load() {
            s.startNight(plan, tool: .shovel, seed: 4)
            for _ in 0..<20 { s.update(dt: 1 / 30) }
            #expect(s.percent == 0 && s.items.map(\.kind) == plan.items && s.rules.starPercents == plan.stars && s.roofs.count == s.layout.cars.count)
        }
    }

    // MARK: Küçələr

    @Test(arguments: Street.allCases)
    func streetIsConsistent(street: Street) throws {
        let layout = street.layout, solid = layout.cars + layout.houses + layout.furniture.map(\.area) + layout.fixtures.map(\.area)
        for (i, a) in solid.enumerated() {
            #expect(a.minX >= layout.bounds.minX && a.maxX <= layout.bounds.maxX && a.minZ >= layout.bounds.minZ && a.maxZ <= layout.bounds.maxZ)
            for b in solid[(i + 1)...] { #expect(min(a.maxX, b.maxX) <= max(a.minX, b.minX) || min(a.maxZ, b.maxZ) <= max(a.minZ, b.minZ)) }
            for zone in layout.doors + layout.dumps { #expect(min(a.maxX, zone.maxX) <= max(a.minX, zone.minX) || min(a.maxZ, zone.maxZ) <= max(a.minZ, zone.minZ)) }
        }
        // Hər alət başlanğıc yerə sığır, səhər adamlar yol tapır, əşyalar əlçatan yerdədir.
        for tool in Tool.allCases {
            var world = SnowWorld(layout: layout, config: tool.config)
            let isPlaced = world.touchDown(at: layout.shovelStart)
            #expect(isPlaced, "\(tool)")
        }
        let grid = SnowWorld(layout: layout).grid
        #expect(MorningPlan.walkers(grid: grid, layout: layout, rules: NightRules()).count == 3)
        for plan in try NightPlan.load() where plan.street == street {
            for seed in 0..<30 as Range<UInt64> {
                var random = SeededRandom(seed: seed)
                #expect(GameSession.hideItems(plan.items, layout: layout, grid: grid, using: &random).allSatisfy { grid.freeIndex(at: $0.position) != nil })
            }
            for p in plan.prints.flatMap({ $0 }) { #expect(!layout.isBlocked(p), "gecə \(plan.number) \(p)") }
            for step in plan.prints.flatMap(Footprints.steps) { #expect(!layout.isBlocked(step.position), "gecə \(plan.number) \(step.position)") }
        }
    }

    @Test func footprintsDentSnowAndEndAtLastDoor() throws {
        let plans = try NightPlan.load(), plan = plans[9]
        let session = GameSession(plan: plan), grid = session.world.grid
        let steps = plan.prints.flatMap(Footprints.steps)
        #expect(steps.count > 20)
        for step in steps { #expect(grid.thickness(at: step.position) < 0.05 && grid.thickness(at: step.position) > grid.config.clearThickness) }
        let end = try #require(steps.last?.position), door = try #require(plan.layout.doors.first)
        #expect(door.expanded(by: 0.2).contains(end) && end.x < -3.2)
    }

    /// Yeriyən bot adi kürəklə hər gecəni ən azı bir ulduzla bitirir.
    @Test(arguments: 1...10)
    func everyNightIsWinnableWithPlainShovel(number: Int) throws {
        let plan = try NightPlan.load()[number - 1], s = GameSession(plan: plan)
        s.isFirstPerson = true
        s.startNight(seed: 3)
        let before = s.totalSnow, layout = s.layout, road = layout.road, right = layout.dumps[0].minX + 1.4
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
        func car(_ z: Float, isRight: Bool) -> GroundRect? {
            layout.cars.first { ($0.center.x > road.center.x) == isRight && z > $0.minZ - 0.85 && z < $0.maxZ + 0.85 }
        }
        // Dar döngədə qar yalnız ortadan çıxır: əvvəl uclardan ortaya, sonra yanlara.
        while plan.street == .bakery, s.phase == .playing {
            for x in [-2.5, -1.4, -0.3] as [Float] { go([x, 10.6], raised: true, limit: 8); go([x, 0.8], raised: false, limit: 7) }
            for x in [0.7, 1.7, 2.7] as [Float] { go([0.7, 0], raised: true, limit: 5); go([x, -10.4], raised: true, limit: 8); go([x, -0.8], raised: false, limit: 7) }
            for z in [1.8, 0.7, -0.5, -1.7] as [Float] { go([-1.5, z], raised: true, limit: 5); go([4.8, z], raised: false, limit: 5) }
        }
        var up = true
        while s.phase == .playing {
            for i in 0..<17 where s.phase == .playing {
                let z = (10.8 - Float(i) * 1.35) * (up ? 1 : -1)
                switch (car(z, isRight: false), car(z, isRight: true)) {
                case (nil, nil): go([road.minX + 1.2, z], raised: true, limit: 3); go([right, z], raised: false, limit: 5)
                case (nil, let r?): go([r.minX - 1.4, z], raised: true, limit: 3); go([layout.sidewalk.minX + 0.9, z], raised: false, limit: 3)
                case (let l?, nil): go([l.maxX + 0.9, z], raised: true, limit: 3); go([right, z], raised: false, limit: 5)
                case (_?, let r?): go([r.minX - 1.2, z - 1.2 * (up ? 1 : -1)], raised: false, limit: 2)
                }
            }
            up.toggle()
        }
        print("NIGHT \(number) faiz \(s.percent) hədlər \(plan.walkingStars)")
        #expect(s.percent >= plan.walkingStars[0])
        #expect(abs(s.totalSnow - s.world.grid.fallen - before) / before < 0.002)
    }
}

@MainActor
struct ToolTests {
    /// Bir zolaq qarın üstündən `passes` dəfə düz keçir, ortada qalan qalınlığı qaytarır.
    private func pass(_ tool: Tool, _ kind: SnowKind, passes: Int = 1) -> (left: Float, time: Int, contact: ShovelContact) {
        let grid = SnowGrid(config: tool.config)
        grid.fill { _ in kind }
        var peak = ShovelContact(), frames = 0
        for _ in 0..<passes {
            var shovel = Shovel(position: [0, 8], config: tool.config)
            while shovel.position.y > 3, frames < 6000 {
                shovel.drive(dt: 1 / 60, input: [0, 1], isRaised: false, on: grid)
                frames += 1
                if shovel.contact.hard + shovel.contact.ice > peak.hard + peak.ice { peak = shovel.contact }
            }
        }
        return (grid.thickness(at: [0, 5.5]), frames, peak)
    }

    @Test func hardSnowAndIceResistDifferently() {
        #expect(pass(.shovel, .fresh).left < 0.02)
        #expect(pass(.shovel, .hard).left > 0.02 && pass(.shovel, .hard, passes: 3).left < 0.02)
        #expect(pass(.shovel, .ice).left > pass(.shovel, .hard).left && pass(.shovel, .ice, passes: 3).left > 0.02)
        #expect(pass(.shovel, .ice, passes: 7).left < 0.02)
        #expect(pass(.breaker, .ice).left < 0.02 && pass(.breaker, .hard).left < 0.02)
        #expect(pass(.wide, .ice).left > pass(.shovel, .ice).left)
        #expect(pass(.shovel, .ice).time > pass(.breaker, .ice).time)
        #expect(pass(.shovel, .ice).contact.ice > 0 && pass(.shovel, .hard).contact.hard > 0)
    }

    /// Hər alət qarın miqdarını saxlayır; qarüfürənin havaya atdığı da sayılır.
    @Test(arguments: Tool.allCases)
    func snowIsConserved(tool: Tool) {
        let s = GameSession(tool: tool)
        s.isFirstPerson = true
        s.startNight(seed: 2)
        let total = s.totalSnow
        var random = SeededRandom(seed: 8)
        for _ in 0..<40 {
            s.steer([.random(in: -1...1, using: &random), .random(in: -0.3...1, using: &random)])
            for _ in 0..<30 {
                s.update(dt: 1 / 60)
                #expect(abs(s.totalSnow - total) / total < 0.001)
            }
        }
        let grid = s.world.grid
        #expect(grid.thickness.allSatisfy { $0 >= 0 && $0.isFinite } && zip(grid.bonded, grid.thickness).allSatisfy { $0 <= $1 + 1e-5 })
        #expect(zip(grid.thickness, grid.blocked).allSatisfy { !$1 || $0 == 0 })
    }

    // MARK: Gecənin ortasında dəyişmə

    /// Yüklü alət dəyişəndə qarın ümumi miqdarı eyni qalır, havadakı qar da daxil.
    @Test(arguments: [true, false])
    func swappingToolsKeepsEverySnowflake(isFirstPerson: Bool) {
        let s = GameSession()
        s.isFirstPerson = isFirstPerson
        s.startNight(seed: 2)
        let total = s.totalSnow
        var random = SeededRandom(seed: 5), swaps = 0, flying = 0, relocated = 0
        for round in 0..<60 {
            if !isFirstPerson { s.touchBegan(ground: s.world.shovel.position, roof: [100, 100]) }
            for _ in 0..<40 {
                if isFirstPerson {
                    s.steer([.random(in: -1...1, using: &random), .random(in: 0.2...1, using: &random)])
                } else {
                    s.touchMoved(ground: s.world.shovel.position + [.random(in: -2...2, using: &random), .random(in: -2...2, using: &random)], roof: [100, 100])
                }
                s.update(dt: 1 / 60)
            }
            let before = s.totalSnow, wasFlying = s.world.airborneVolume, old = s.world.shovel.position, tool = Tool.allCases[(round + 1) % 4]
            #expect(s.change(to: tool))
            #expect(s.tool == tool && !s.world.shovel.isDown)
            #expect(s.totalSnow == before && s.world.airborneVolume == wasFlying)
            #expect(s.world.shovel.config.bladeWidth == tool.config.bladeWidth && s.world.grid.config.throwReach == tool.config.throwReach)
            #expect(s.world.grid.config.initialThickness == s.plan.snow)
            // Yeni tiyə heç vaxt maşının və ya divarın içində qalmır.
            #expect(s.world.shovel.bladeCells(on: s.world.grid).allSatisfy { !s.world.grid.blocked[$0] })
            if wasFlying > 0 { flying += 1 }
            if distance(old, s.world.shovel.position) > 0.01 { relocated += 1 }
            swaps += 1
            for _ in 0..<20 { s.update(dt: 1 / 60) }
            #expect(abs(s.totalSnow - total) / total < 0.001)
        }
        #expect(swaps == 60 && flying > 0)
        print("SWAP yerini dəyişən \(relocated), havada \(flying)")
    }

    /// Kürəyin qabağındakı yığın olduğu yerdə qalır və tökülür.
    @Test func carriedSnowSpillsInPlace() {
        let s = GameSession()
        s.isFirstPerson = true
        s.startNight(seed: 2)
        s.steer([0, 1])
        for _ in 0..<60 { s.update(dt: 1 / 60) }
        let p = s.world.shovel.position, h = s.world.shovel.heading, grid = s.world.grid
        func near() -> Float {
            (0..<grid.thickness.count).reduce(0) { distance(grid.center($1 % grid.columns, $1 / grid.columns), p + h * 0.4) < 1.6 ? $0 + grid.thickness[$1] : $0 }
        }
        let before = near(), peak = grid.thickness(at: p + h * 0.15)
        s.change(to: .breaker)
        for _ in 0..<120 { s.update(dt: 1 / 60) }
        #expect(near() > before * 0.97 && grid.thickness(at: p + h * 0.15) < peak)
        // Bütün alətlər dərhal işləyir.
        s.steer([0, 1])
        for _ in 0..<30 { s.update(dt: 1 / 60) }
        #expect(s.world.shovel.isDown && distance(s.world.shovel.position, p) > 0.3)
    }

    /// Dar yerdə geniş kürəyə keçən oyunçu ilişib qalmır.
    @Test(arguments: Street.allCases)
    func widestToolNeverGetsStuck(street: Street) {
        let layout = street.layout
        var random = SeededRandom(seed: 11), tried = 0
        while tried < 60 {
            var world = SnowWorld(layout: layout, config: Tool.breaker.config)
            let b = layout.bounds
            guard world.touchDown(at: [.random(in: b.minX..<b.maxX, using: &random), .random(in: b.minZ..<b.maxZ, using: &random)]),
                  let free = world.grid.freeIndex(at: world.shovel.body), !world.grid.blocked[free] else { continue }
            tried += 1
            world.isDriving = true
            let isSwapped = world.swapTool(to: Tool.wide.config), start = world.shovel
            #expect(isSwapped)
            guard isSwapped else { continue }
            #expect(distance(start.body, start.position) < 1.76)
            var moved: Float = 0
            for input in [[0, 1], [0, -1], [1, 0], [-1, 0]] as [SIMD2<Float>] {
                var other = world
                other.steer = input
                for _ in 0..<30 { other.update(dt: 1 / 60) }
                moved = max(moved, distance(other.shovel.position, start.position))
            }
            #expect(moved > 0.1, "\(street) \(start.position) \(start.heading)")
        }
    }

    @Test func clockSlowsWhileChoosing() {
        let s = GameSession()
        s.isFirstPerson = true
        s.chooseTool()
        #expect(!s.isChoosingTool)   // menyuda siyahı yoxdur
        s.startNight(seed: 1)
        func minutes(_ seconds: Int) -> Int {
            func now() -> Int { let p = s.clockText.split(separator: ":").compactMap { Int($0) }; return p[0] * 60 + p[1] }
            let from = now()
            for _ in 0..<(seconds * 60) { s.update(dt: 1 / 60) }
            return now() - from
        }
        let normal = minutes(20)
        s.chooseTool()
        let position = s.world.shovel.position
        s.steer([0, 1])
        let slow = minutes(20)
        #expect(s.isChoosingTool && s.world.shovel.position == position)
        #expect(slow > 0 && slow * 5 < normal)
        s.change(to: .wide)
        s.stopChoosing()
        #expect(abs(minutes(20) - normal) <= 1)
        // Fasilə siyahını bağlayır, fasilədə alət dəyişmir.
        s.chooseTool()
        s.pause()
        #expect(!s.isChoosingTool && !s.change(to: .shovel) && s.tool == .wide)
    }

    @Test func onlyOwnedToolsAreSwappedAndRemembered() {
        let store = ProgressStore(url: URL.temporaryDirectory.appending(path: "t-\(UUID().uuidString)/progress.json"))
        var p = Progress()
        (p.tools, p.knowsBasics) = ([.shovel, .breaker], true)
        try? store.save(p)
        let campaign = Campaign(store: store), s = GameSession()
        campaign.start(s)
        #expect(!campaign.swap(to: .blower, in: s) && s.tool == .shovel)
        #expect(campaign.swap(to: .breaker, in: s) && s.tool == .breaker && store.load().tool == .breaker)
        campaign.start(s)   // "Yenidən"
        #expect(s.tool == .breaker)
    }

    /// Hər alətin öz işi var: 5 saniyədə təmizlənən sahə (m²).
    @Test func everyToolWinsAtItsOwnJob() {
        func cleared(_ tool: Tool, _ kind: SnowKind, depth: Float) -> Float {
            var config = tool.config
            config.initialThickness = depth
            let grid = SnowGrid(config: config)
            grid.fill { _ in kind }
            var time: Float = 0
            let half = config.bladeWidth / 2
            // Yan-yana zolaqlar: hərəsi 4 m, işə vaxt bitənə qədər davam edir.
            var lane = 0
            while time < 5 {
                var shovel = Shovel(position: [-4 + half + Float(lane) * config.bladeWidth, 6], config: config)
                var passes = 0
                while time < 5, passes < 12 {
                    while time < 5, shovel.position.y > 2 { shovel.drive(dt: 1 / 60, input: [0, 1], isRaised: false, on: grid); time += 1 / 60 }
                    passes += 1
                    let x = shovel.position.x
                    let left = stride(from: Float(2.4), to: 5.6, by: 0.1).count { grid.thickness(at: [x, $0]) >= 0.02 }
                    if left < 4 { break }
                    while time < 5, shovel.position.y < 6 { shovel.drive(dt: 1 / 60, input: [0, -1], isRaised: true, on: grid); time += 1 / 60 }
                }
                lane += 1
            }
            var area: Float = 0
            for i in grid.thickness.indices where grid.thickness[i] < 0.02 {
                let c = grid.center(i % grid.columns, i / grid.columns)
                if c.y > 2, c.y < 6 { area += grid.cellArea }
            }
            return area
        }
        func best(_ kind: SnowKind, _ depth: Float) -> Tool {
            let all = Tool.allCases.map { ($0, cleared($0, kind, depth: depth)) }
            print("TOOL \(kind) \(depth):", all.map { "\($0.0) \($0.1)" }.joined(separator: ", "))
            return all.max { $0.1 < $1.1 }!.0
        }
        #expect(best(.fresh, 0.1) == .wide)
        #expect(best(.ice, 0.1) == .breaker)
        #expect(best(.fresh, 0.5) == .blower)
    }

    @Test func blowerThrowsSnowIntoDump() {
        let s = GameSession(plan: .practice, tool: .blower)
        s.isFirstPerson = true
        s.startNight(seed: 2)
        func inDumps() -> Float {
            let grid = s.world.grid
            return (0..<grid.thickness.count).reduce(0) { sum, i in
                s.layout.dumps.contains { $0.contains(grid.center(i % grid.columns, i / grid.columns)) } ? sum + grid.thickness[i] * grid.cellArea : sum
            }
        }
        let before = inDumps()
        s.steer([0, 1])
        var flew = false
        for _ in 0..<150 { s.update(dt: 1 / 60); flew = flew || !s.world.airborne.isEmpty }
        let ahead = s.world.shovel.position + s.world.shovel.heading * 0.3
        #expect(flew && s.world.grid.thickness(at: ahead) < 0.15)   // qabaqda yığın yaranmır
        s.touchEnded()
        for _ in 0..<150 { s.update(dt: 1 / 60) }
        #expect(s.world.airborne.isEmpty && inDumps() > before + 0.4)
    }

    /// Yağan qar bərabər düşür, miqdarı dəqiq sayılır, buzun üstünü örtür.
    @Test func snowfallCoversCleanGround() {
        let grid = SnowGrid()
        for _ in 0..<(60 * 60) { grid.snow(rate: 0.0005, dt: 1 / 60) }
        #expect(abs(grid.totalVolume - grid.fallen) < 0.001)
        #expect((grid.thickness.max() ?? 0) < 0.031 && (grid.thickness.min() ?? 0) > 0.029)
        #expect(grid.takeSnowed() != nil && grid.takeSnowed() == nil && grid.takeChanges() == nil)
        let ice = SnowGrid()
        ice.fill { _ in .ice }
        #expect(ice.surfaceKind(5000) == .ice)
        for _ in 0..<(60 * 60) { ice.snow(rate: 0.0005, dt: 1 / 60) }
        #expect(ice.surfaceKind(5000) == .fresh)
    }

    // MARK: Öyrətmə

    @Test func tutorialFollowsPlayerAndEnds() {
        var t = Tutorial(isFirstPerson: true)
        t.advance(.init(pushed: 1), dt: 0.1)
        #expect(t.step == .push)
        t.advance(.init(pushed: 1), dt: 0.1)
        #expect(t.step == .turn)
        t.advance(.init(turned: 1), dt: 0.1)
        #expect(t.step == .dump)
        t.advance(.init(dumped: 0.2), dt: 0.1)
        t.advance(.init(didPushRoof: true), dt: 0.1)
        #expect(t.step == nil)
        // Heç nə etməyən oyunçunu da saxlamır, yuxarıdan baxışda dönmə yoxdur.
        var idle = Tutorial(isFirstPerson: false), seen: [Tutorial.Step] = []
        for _ in 0..<700 { if let s = idle.step, seen.last != s { seen.append(s) }; idle.advance(.init(), dt: 0.1) }
        #expect(seen == [.push, .dump, .roof] && idle.step == nil)
    }

    // MARK: Səs

    /// Hər alətin öz səsi var: güc spektri başqa-başqadır.
    @Test func everyToolSoundsDifferent() {
        func render(_ tool: Tool, speed: Float = 2.5) -> [Float] {
            var synth = SnowSynth(sampleRate: 48_000), out = [Float](repeating: 0, count: 96_000), other = out
            let feel = ShovelFeel(ShovelContact(speed: speed, load: 0.15, fresh: 0.01, thrown: tool == .blower ? 0.004 : 0), tool: tool, isDown: true, storm: 0)
            out.withUnsafeMutableBufferPointer { l in other.withUnsafeMutableBufferPointer { synth.render(left: l, right: $0, feel: feel, isOn: true) } }
            return Array(out.suffix(72_000))
        }
        func crossings(_ x: [Float]) -> Float { Float(zip(x, x.dropFirst()).count { $0 * $1 < 0 }) / Float(x.count) }
        func rms(_ x: [Float]) -> Float { (x.reduce(0) { $0 + $1 * $1 } / Float(x.count)).squareRoot() }
        let shovel = render(.shovel), wide = render(.wide), breaker = render(.breaker), blower = render(.blower)
        for x in [shovel, wide, breaker, blower] { #expect(x.allSatisfy { $0.isFinite && abs($0) < 1 } && rms(x) > 0.01) }
        #expect(crossings(wide) < crossings(shovel) * 0.9)
        #expect(crossings(blower) < crossings(shovel) * 0.7)
        // Qarüfürən dayananda da işləyir, kürək susur.
        #expect(rms(render(.blower, speed: 0)) > rms(render(.shovel, speed: 0)) * 3)
        // Buz qıranın metal zərbəsi 2350 Hz ətrafında cingildəyir, kürəkdə bu ton yoxdur.
        func ring(_ x: [Float]) -> Float {
            stride(from: Float(2230), through: 2470, by: 8).reduce(0) { sum, hz in
                var c = SIMD2<Float>.zero
                for (i, v) in x.enumerated() { let a = 2 * Float.pi * (hz * Float(i) / 48_000).truncatingRemainder(dividingBy: 1); c += SIMD2(cos(a), sin(a)) * v }
                return sum + (c * c).sum()
            } / x.reduce(0) { $0 + $1 * $1 }
        }
        #expect(ring(breaker) > ring(shovel) * 2)
    }
}
