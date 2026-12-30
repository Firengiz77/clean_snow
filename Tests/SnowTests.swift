import simd
import Testing
@testable import SehereQeder

struct SnowTests {
    private func drag(_ world: inout SnowWorld, _ points: [SIMD2<Float>], framesEach: Int = 20, check: (SnowWorld) -> Void = { _ in }) {
        world.touchDown(at: points[0])
        for p in points.dropFirst() {
            world.target = p
            for _ in 0..<framesEach { world.update(dt: 1 / 60); check(world) }
        }
        world.touchUp()
        for _ in 0..<60 { world.update(dt: 1 / 60) }
    }

    private func emptyGrid() -> SnowGrid { SnowGrid() }

    @Test func gridSize() {
        let grid = emptyGrid()
        #expect(grid.thickness.count == 128 * 256)
        #expect(grid.cell(at: grid.center(17, 200)) == (17, 200))
    }

    /// Xaotik uzun oyun: miqdar qalır, heç bir xana mənfi olmur, maşına qar girmir.
    @Test func volumeIsConservedAndNeverNegative() {
        var world = SnowWorld(layout: .first)
        let before = world.grid.totalVolume
        var seed: UInt64 = 7
        func random() -> Float {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Float(seed >> 40) / Float(1 << 24)
        }
        for _ in 0..<25 {
            drag(&world, (0..<5).map { _ in [random() * 13 - 6.5, random() * 26 - 13] })
        }
        #expect(abs(world.grid.totalVolume - before) / before < 0.001)
        #expect(world.grid.thickness.allSatisfy { $0 >= 0 && $0.isFinite })
        #expect(zip(world.grid.thickness, world.grid.blocked).allSatisfy { !$1 || $0 == 0 })
    }

    @Test func snowIsNotLostAtEdges() {
        var world = SnowWorld(layout: .first)
        let before = world.grid.totalVolume
        drag(&world, [[0, 8], [0, 14]], framesEach: 90)
        drag(&world, [[5, -5], [9, -5]], framesEach: 90)
        drag(&world, [[-5, 0], [-9, 0]], framesEach: 90)
        #expect(abs(world.grid.totalVolume - before) / before < 0.0005)
    }

    @Test func pushedSnowPilesAheadAndSpillsSideways() {
        var world = SnowWorld(layout: .first)
        world.touchDown(at: [-0.4, 8])
        world.target = [-0.4, 0]
        for _ in 0..<240 { world.update(dt: 1 / 60) }
        let tip = world.shovel.position
        #expect(tip.y < 0.5)
        #expect(world.grid.thickness(at: tip + [0, -0.25]) > 0.3)
        #expect(world.grid.thickness(at: tip + [0, 2]) < 0.02)
        #expect(world.grid.thickness(at: [tip.x + 1.0, tip.y + 2]) > 0.15)
    }

    @Test func fastStrokeLeavesNoGaps() {
        var world = SnowWorld(layout: .first)
        world.touchDown(at: [-0.4, 10])
        world.target = [-0.4, -10]
        for _ in 0..<120 { world.update(dt: 1 / 20) }
        let end = world.shovel.position.y
        #expect(end < -5)
        for z in stride(from: Float(9.5), to: end + 0.4, by: -0.09) {
            #expect(world.grid.thickness(at: [-0.4, z]) < 0.02)
        }
    }

    @Test func steepPileSlidesToStableSlope() {
        let grid = emptyGrid()
        grid.set(20, x: 64, y: 128)
        let before = grid.totalVolume
        grid.slide(passes: 4000)
        #expect(grid.active == nil)
        #expect(abs(grid.totalVolume - before) / before < 0.001)
        let limit = grid.config.stableSlope * grid.config.cellSize + 0.001
        for y in 1..<255 {
            for x in 1..<127 {
                let i = y * 128 + x
                #expect(abs(grid.thickness[i] - grid.thickness[i + 1]) <= limit)
                #expect(abs(grid.thickness[i] - grid.thickness[i + 128]) <= limit)
            }
        }
    }

    @Test func shovelLagsTurnsAndGetsHeavy() {
        let config = SnowConfig()
        func run(snow: Float) -> Shovel {
            let grid = SnowGrid(config: config)
            for y in 0..<256 { for x in 0..<128 { grid.set(snow, x: x, y: y) } }
            var shovel = Shovel(position: [-4, 0], config: config)
            shovel.place(at: [-4, 0], on: grid)
            for _ in 0..<30 { shovel.update(dt: 1 / 60, target: [4, 0], on: grid) }
            return shovel
        }
        let light = run(snow: 0), heavy = run(snow: 0.15)
        #expect(light.position.x > -4 && light.position.x < 4)
        #expect(light.heading.x > 0.95)
        #expect(heavy.position.x < light.position.x - 0.5)
        #expect(heavy.contact.load > 0.2)
    }

    @Test func shovelStopsAtCarsAndWalls() {
        var world = SnowWorld(layout: .first)
        drag(&world, [[-0.5, 0], [6, 0], [-0.5, 5], [-6, 5]], framesEach: 60) { w in
            #expect(!StreetLayout.first.isBlocked(w.shovel.position))
        }
        let placed = world.touchDown(at: [2.5, 0])
        #expect(!placed)
    }

    /// VISUAL_STEP 1: iz çökük, kənarı və yığın qabarıqdır, toxunulmamış qarda xırda dalğa var.
    @Test func reliefFollowsThickness() {
        var world = SnowWorld(layout: .first)
        world.touchDown(at: [-0.4, 8])
        world.target = [-0.4, 0]
        for _ in 0..<240 { world.update(dt: 1 / 60) }
        let grid = world.grid, relief = SnowRelief(grid: grid), tip = world.shovel.position
        func height(_ p: SIMD2<Float>) -> Float {
            let i = grid.freeIndex(at: p) ?? 0
            return relief.height(i, thickness: grid.thickness[i])
        }
        let track = height(tip + [0, 2]), untouched = height([-3.2, 3]), berm = height([tip.x + 1, tip.y + 2]), pile = height(tip + [0, -0.25])
        #expect(track < 0.03 && untouched > track + 0.04 && berm > untouched && pile > berm)
        let field = (0..<40).map { height([-3.5 + Float($0) * 0.05, 4]) }
        #expect((field.max() ?? 0) - (field.min() ?? 0) > 0.015)
    }

    /// Kürəyin toxunmadığı yer yeniləmə sahəsinə düşmür.
    @Test func onlyChangedAreaIsReported() throws {
        var world = SnowWorld(layout: .first)
        _ = world.grid.takeChanges()
        world.update(dt: 1 / 60)
        #expect(world.grid.takeChanges() == nil)
        world.touchDown(at: [-0.4, 8])
        world.target = [-0.4, 7]
        world.update(dt: 1 / 60)
        let r = try #require(world.grid.takeChanges())
        #expect((r.maxX - r.minX) * (r.maxY - r.minY) < 128 * 256 / 20)
    }

    /// Yeni gecə və "Yenidən": görüntü bütün səthi təzədən hesablayır, köhnə yığının normalı qalmır.
    @Test @MainActor func everyNightStartsWithWholeSurface() {
        let whole = CellRect(minX: 0, maxX: 127, minY: 0, maxY: 255)
        let s = GameSession()
        s.startNight(seed: 1)
        #expect(s.world.grid.takeChanges() == whole)
        s.steer([0, 1])
        for _ in 0..<90 { s.update(dt: 1 / 60) }
        _ = s.world.grid.takeChanges()
        s.startNight(seed: 1)
        #expect(s.world.grid.takeChanges() == whole)
        #expect(!s.world.grid.disturbed.contains(true))
    }
}
