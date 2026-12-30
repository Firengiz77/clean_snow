import Foundation
import simd
import Testing
@testable import SehereQeder

@MainActor
struct MapTests {
    private func plans() throws -> [NightPlan] { try NightPlan.load().filter { StreetMap.all[$0.street] != nil } }

    @Test func mapsLoadWithOwnLightAndChallenge() throws {
        let maps = try StreetMap.load()
        let streets = try NightPlan.load().map(\.street)
        #expect(maps.count == 10 && maps.map(\.id) == streets)
        #expect(Set(maps.map(\.name)).count == maps.count && Set(maps.map(\.challenge)).count == maps.count)
        for (i, a) in maps.enumerated() {
            #expect(!a.challenge.isEmpty && a.layout.lamps.count <= StreetLamp.limit)
            for b in maps[(i + 1)...] { #expect(a.layout.light != b.layout.light) }
            for name in (a.layout.buildings + a.layout.covers + (a.layout.scenery ?? [])).map(\.model) + a.layout.fixtures.map(\.model) {
                #expect(Bundle.main.url(forResource: name, withExtension: "usdz") != nil, "\(name)")
            }
            // Bina toqquşması olmayan yerə çıxmır.
            for b in a.layout.buildings {
                let f = b.footprint
                guard f.minX < 6, f.maxX > -6, f.minZ < 12, f.maxZ > -12 else { continue }
                let inside = SIMD2(min(max(f.center.x, -5.9), 5.9), min(max(f.center.y, -11.9), 11.9))
                #expect(a.layout.isBlocked(inside), "\(a.id) \(b.model)")
            }
        }
    }

    /// Gecənin bütün qarı ayrılmış yerlərə sığır və orada qalır, onda küçə 100% təmizdir.
    @Test(arguments: Street.allCases.filter { $0 != .old })
    func allSnowFitsInDumps(street: Street) throws {
        let plan = try #require(try plans().first { $0.street == street })
        let s = GameSession(plan: plan)
        s.startNight(seed: 1)
        let layout = s.layout, grid = s.world.grid, w = grid.columns, total = s.totalSnow
        let isDump = (0..<w * grid.rows).map { i in !grid.blocked[i] && layout.dumps.contains { $0.contains(grid.center(i % w, i / w)) } }
        // Yolun kənarına xanalarla məsafə: yığın kənardan içəri qalxır.
        var far = isDump.map { $0 ? Int.max : 0 }
        for i in far.indices where grid.blocked[i] { far[i] = Int.max }
        var front = far.indices.filter { far[$0] == 0 }, d = 0
        while !front.isEmpty {
            d += 1
            var next: [Int] = []
            for i in front {
                for (j, ok) in [(i - 1, i % w > 0), (i + 1, i % w < w - 1), (i - w, i >= w), (i + w, i + w < far.count)] where ok && isDump[j] && far[j] == .max {
                    far[j] = d
                    next.append(j)
                }
            }
            front = next
        }
        let rise = grid.config.stableSlope * grid.config.cellSize * 0.65
        func pile(_ top: Float) -> [Float] { isDump.indices.map { isDump[$0] ? min(Float(far[$0]) * rise, top) : 0 } }
        func volume(_ h: [Float]) -> Double { h.reduce(0.0) { $0 + Double($1) } * Double(grid.cellArea) }
        var low: Float = 0, high: Float = 1.2
        #expect(volume(pile(high)) > total, "\(street): \(total) m³ qar, yer \(volume(pile(high))) m³")
        for _ in 0..<24 { let mid = (low + high) / 2; if volume(pile(mid)) < total { low = mid } else { high = mid } }
        let heap = pile(high)
        for i in heap.indices where !grid.blocked[i] { grid.set(heap[i], x: i % w, y: i / w) }
        grid.activate(CellRect(minX: 0, maxX: w - 1, minY: 0, maxY: grid.rows - 1))
        grid.slide(passes: 400)
        let outside = isDump.indices.reduce(0.0) { isDump[$1] ? $0 : $0 + Double(grid.thickness[$1]) * Double(grid.cellArea) }
        print("MAP \(street) qar \(total) m³, yığın \(high) m, kənarda \(outside)")
        #expect(outside / total < 0.01)
        #expect(Coverage(grid: grid, layout: layout, rules: s.rules).percent(of: grid) == 100)
    }

    /// Faizə daxil olan hər xanaya başlanğıcdan gələn adi kürəyin tiyəsi çatır.
    @Test(arguments: Street.allCases.filter { $0 != .old })
    func bladeReachesEveryCountedCell(street: Street) throws {
        let layout = street.layout, world = SnowWorld(layout: layout), grid = world.grid, c = grid.config
        let headings = (0..<24).map { SIMD2<Float>(cos(Float($0) * .pi / 12), sin(Float($0) * .pi / 12)) }
        func fits(_ p: SIMD2<Float>, _ h: SIMD2<Float>) -> Bool {
            let s = SIMD2<Float>(-h.y, h.x), n = Int((c.bladeWidth / (c.cellSize * 0.8)).rounded(.up))
            for i in 0...n {
                let a = s * (c.bladeWidth * (Float(i) / Float(n) - 0.5))
                for b in [0, c.bladeDepth / 2, c.bladeDepth] where grid.freeIndex(at: p + a - h * b) == nil { return false }
            }
            return true
        }
        // Vəziyyət: 0,1 m-lik yer və istiqamət. Qonşu yerə və ya qonşu bucağa keçmək olar.
        let step: Float = 0.1, nx = 120, nz = 240
        func point(_ x: Int, _ z: Int) -> SIMD2<Float> { [-6 + (Float(x) + 0.5) * step, -12 + (Float(z) + 0.5) * step] }
        var seen = Set<Int>(), queue: [(Int, Int, Int)] = [], touched = [Bool](repeating: false, count: grid.thickness.count)
        func visit(_ x: Int, _ z: Int, _ k: Int) {
            guard x >= 0, x < nx, z >= 0, z < nz, !seen.contains((z * nx + x) * 24 + k), fits(point(x, z), headings[k]) else { return }
            seen.insert((z * nx + x) * 24 + k)
            queue.append((x, z, k))
        }
        visit(Int((layout.shovelStart.x + 6) / step), Int((layout.shovelStart.y + 12) / step), 18)
        while let (x, z, k) = queue.popLast() {
            let p = point(x, z), h = headings[k], s = SIMD2<Float>(-h.y, h.x)
            for a in stride(from: -c.bladeWidth / 2, through: c.bladeWidth / 2, by: c.cellSize / 2) {
                for b in stride(from: Float(0), through: c.bladeDepth, by: c.cellSize / 2) { if let i = grid.freeIndex(at: p + s * a - h * b) { touched[i] = true } }
            }
            visit(x + 1, z, k); visit(x - 1, z, k); visit(x, z + 1, k); visit(x, z - 1, k)
            visit(x, z, (k + 1) % 24); visit(x, z, (k + 23) % 24)
        }
        // 0,1 m-lik addım divarın dibində bir-iki xana buraxır, kürək oyunda hamar sürüşür.
        let cells = Coverage(grid: grid, layout: layout, rules: NightRules()).cells
        let missed = cells.filter { i in
            let x = i % grid.columns, y = i / grid.columns
            for dy in -1...1 { for dx in -1...1 {
                let a = x + dx, b = y + dy
                if a >= 0, a < grid.columns, b >= 0, b < grid.rows, touched[b * grid.columns + a] { return false }
            } }
            return true
        }
        #expect(missed.isEmpty, "\(street): \(missed.count) / \(cells.count), məsələn \(missed.prefix(5).map { grid.center($0 % grid.columns, $0 / grid.columns) })")
    }

    /// Əşyaların yeri hər oyunda başqadır, amma həmişə kürəyin çatdığı yerdədir.
    @Test func hiddenItemsMoveButStayReachable() throws {
        for plan in try plans() {
            let grid = SnowWorld(layout: plan.layout).grid, reach = Reach(grid: grid, from: plan.layout.shovelStart)
            var places = Set<SIMD2<Float>>()
            for seed in 0..<200 as Range<UInt64> {
                var random = SeededRandom(seed: seed)
                let items = GameSession.hideItems(plan.items, layout: plan.layout, grid: grid, using: &random)
                #expect(items.map(\.kind) == plan.items && items.allSatisfy { reach.contains($0.position) })
                places.insert(items[0].position)
            }
            #expect(places.count > 190)
        }
    }

    @Test func introRunsThenNightStarts() throws {
        let plan = try plans()[1], s = GameSession()
        s.preview(plan, tool: .shovel)
        #expect(s.phase == .menu && s.plan == plan)
        s.startNight(plan, tool: .shovel, showsIntro: true, seed: 1)
        #expect(s.phase == .intro && s.dawn == 0)
        for _ in 0..<60 { s.update(dt: 1 / 30) }
        #expect(s.phase == .intro && s.clockText == "04:00")
        s.pause()
        s.update(dt: 1)
        #expect(abs(s.introTime - 2) < 0.01)
        s.skipIntro()
        #expect(s.phase == .playing && !s.isPaused)
        s.startNight(plan, tool: .shovel, showsIntro: true, seed: 1)
        for _ in 0..<200 { s.update(dt: 1 / 30) }
        #expect(s.phase == .playing)
    }
}

@MainActor
struct MapHazardTests {
    private func run(_ street: Street, from p: SIMD2<Float>, _ input: SIMD2<Float>, seconds: Float, pull: Float? = nil) -> SnowWorld {
        var layout = street.layout
        layout.pull = pull ?? layout.pull
        layout.shovelStart = p
        var world = SnowWorld(layout: layout, config: Tool.shovel.config)
        world.isDriving = true
        world.steer = input
        for _ in 0..<Int(seconds * 60) { world.update(dt: 1 / 60) }
        return world
    }

    /// Yamacda yığın aşağı tərəfə axır, düz yerdə iki tərəfə bərabər.
    @Test func slopeCarriesSnowDown() {
        func shift(_ pull: Float) -> Float {
            var config = SnowConfig()
            config.downhill = pull
            let grid = SnowGrid(config: config)
            grid.drop(volume: 1.5, at: .zero, radius: 0.4)
            grid.slide(passes: 300)
            var sum: Float = 0, moment: Float = 0
            for i in grid.thickness.indices { sum += grid.thickness[i]; moment += grid.thickness[i] * grid.center(i % grid.columns, i / grid.columns).y }
            return moment / sum
        }
        let level = shift(0), steep = shift(0.35)
        #expect(abs(level) < 0.03 && steep > 0.05, "\(level) \(steep)")
        let up = run(.village, from: [0.4, 6], [0, 1], seconds: 1), flat = run(.village, from: [0.4, 6], [0, 1], seconds: 1, pull: 0)
        #expect(6 - up.shovel.position.y < (6 - flat.shovel.position.y) * 0.85)
    }

    /// Gölməçədə dayanan oyunçu bir az da sürüşür.
    @Test func pondKeepsShovelGliding() {
        func coast(_ street: Street, _ p: SIMD2<Float>) -> Float {
            var world = run(street, from: p, [0, 1], seconds: 0.8)
            let from = world.shovel.position
            world.steer = .zero
            for _ in 0..<90 { world.update(dt: 1 / 60) }
            return distance(world.shovel.position, from)
        }
        #expect(coast(.park, [0.7, 2]) > coast(.school, [0, 2]) * 2.5)
    }

    /// Daş yolda bir keçid nazik qat saxlayır, ikincisi təmizləyir. Talvarın altında qar azdır.
    @Test func cobblesNeedSecondPass() {
        let once = run(.oldtown, from: [0.2, 4], [0, 1], seconds: 1.6)
        #expect(once.grid.thickness(at: [0.2, 2.4]) > once.grid.config.clearThickness && once.grid.thickness(at: [0.2, 2.4]) < 0.05)
        let grid = SnowWorld(layout: Street.fuel.layout).grid
        #expect(grid.thickness(at: [3.4, -4.5]) < grid.thickness(at: [3.4, 6]) * 0.6 && grid.thickness(at: [3.4, -4.5]) > grid.config.clearThickness)
    }
}

struct MenuStageTests {
    /// Telefonların hamısında dörd düymə ekrandadır, üst-üstə düşmür və barmaq üçün kifayət qədər böyükdür.
    @Test(arguments: [SIMD2<Float>(375, 667), [393, 852], [402, 874], [440, 956]])
    func spotsAreTappable(screen: SIMD2<Float>) {
        let frames = MenuStage.Spot.allCases.map { ($0, MenuStage.frame(of: $0, aspect: screen.x / screen.y)) }
        for (i, (spot, f)) in frames.enumerated() {
            let size = (f.max - f.min) * screen
            #expect(size.x >= 44 && size.y >= 44, "\(spot) \(size)")
            #expect(f.min.x >= 0 && f.max.x <= 1 && f.min.y >= 0.05 && f.max.y <= 0.95, "\(spot) \(f)")
            for (other, g) in frames[(i + 1)...] {
                let overlap = simd_max(simd_min(f.max, g.max) - simd_max(f.min, g.min), .zero) * screen
                #expect(overlap.x * overlap.y < 0.12 * min(size.x * size.y, ((g.max - g.min) * screen).x * ((g.max - g.min) * screen).y), "\(spot) \(other)")
            }
        }
    }

    /// Kamera yellənəndə də heç bir lövhənin yazısı ekrandan çıxmır.
    @Test func captionsStayOnScreenWhileCameraSways() {
        for t in stride(from: Float(0), to: 120, by: 0.5) {
            for spot in MenuStage.Spot.allCases {
                let c = spot.place.at + spot.box.center * spot.place.scale, half = (spot == .tools ? 0.75 : spot.box.half.x) * spot.place.scale   // qarajın divarı kadrdan çıxa bilər, lövhəsi yox
                for x in [-half, half] {
                    let p = MenuStage.project(c + [x, 0, 0], pose: MenuStage.pose(time: t), aspect: 402 / 874)
                    #expect(p.x > 0 && p.x < 1, "\(spot) \(t) \(p)")
                }
            }
        }
    }

    @Test func titleSnowWipesAndRegrows() {
        var snow = TitleSnow(letters: [Float](repeating: 0.5, count: TitleSnow.columns * TitleSnow.rows))
        let start = snow.cleared
        #expect(start < 0.12)
        #expect(snow.wipe(from: [-1.2, 3.9], to: [1.2, 3.9]) > 0 && snow.cleared > start + 0.1)
        let wiped = snow.cleared
        for _ in 0..<100 { snow.update(dt: 0.1) }
        #expect(snow.cleared == wiped)
        for _ in 0..<400 { snow.update(dt: 0.1) }
        #expect(abs(snow.cleared - start) < 0.001)
        let middle = MenuStage.titlePoint(ndc: [0, 0.6], pose: MenuStage.pose(), aspect: 402 / 874)
        #expect(middle != nil && MenuStage.titlePoint(ndc: [0, -0.8], pose: MenuStage.pose(), aspect: 402 / 874) == nil)
    }

    /// Bölmələrdə hər əşyanın yeri ekrandadır, panelin üstündədir və qonşusu ilə üst-üstə düşmür.
    @Test(arguments: [SIMD2<Float>(375, 667), [402, 874], [440, 956]])
    func sectionsShowEverything(screen: SIMD2<Float>) {
        func check(_ points: [SIMD3<Float>], _ section: MenuStage.Section, above: Float, gap: Float) {
            let spots = points.map { MenuStage.screen($0, in: section, aspect: screen.x / screen.y) }
            for (i, p) in spots.enumerated() {
                #expect(p.x > 0.05 && p.x < 0.95 && p.y > 0.08 && p.y < above, "\(section) \(i) \(p)")
                for q in spots[(i + 1)...] { #expect(length((p - q) * screen) > gap, "\(section) \(i)") }
            }
        }
        check(Tool.allCases.map { MenuStage.world(MenuStage.hook($0), of: .tools) }, .tools, above: 0.68, gap: 80)
        check(LostItemKind.allCases.map { MenuStage.world(MenuStage.cell($0), of: .collection) }, .collection, above: 0.6, gap: 38)
        check((1...10).map(MenuStage.house), .nights, above: 0.62, gap: 38)
    }

    /// Şəhərcik əsas menyunun kadrına düşmür.
    @Test func townHidesUnderTheMenu() {
        for n in 1...10 {
            let p = MenuStage.house(n) + [0, 0.5, 0], pose = MenuStage.pose()
            let ahead = dot(p - pose.eye, pose.forward)
            #expect(ahead < 0 || MenuStage.project(p, pose: pose, aspect: 402 / 874).y > 1, "\(n)")
        }
    }
}
