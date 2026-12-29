import RealityKit
import simd
import Testing
@testable import SehereQeder

@MainActor
struct SurfaceTests {
    private var files: [String] {
        ModelLibrary.Name.allCases.map(\.rawValue) + PropKind.allCases.flatMap { kind in (0..<kind.templates).map { ModelLibrary.prop(kind, $0) } }
    }

    private func models(in e: Entity) -> [ModelComponent] {
        (e.components[ModelComponent.self].map { [$0] } ?? []) + e.children.flatMap(models)
    }

    // MARK: VISUAL_STEP 4

    /// Naxışlı materialların hamısı UV-li modeldədir və addım geri qayıdanda ilkin halına düşür.
    @Test func everyPatternedMaterialGetsNormalMap() throws {
        var seen = Set<String>()
        for file in files {
            let e = try #require(ModelLibrary.clone(file: file))
            for model in models(in: e) {
                for part in model.mesh.contents.models.flatMap({ Array($0.parts) }) {
                    #expect((part.textureCoordinates?.count ?? 0) == part.positions.count, "\(file)")
                }
            }
            let names = models(in: e).flatMap(\.materials).map(\.name)
            SurfaceLibrary.dress(e, visualStep: 3)
            SurfaceLibrary.dress(e, visualStep: 4)
            for (known, dressed) in zip(names, models(in: e).flatMap(\.materials)) {
                let name = try #require(known, "\(file)"), material = try #require(dressed as? PhysicallyBasedMaterial)
                #expect((material.normal.texture != nil) == (SurfaceLibrary.pattern(of: name) != nil), "\(file) \(name)")
                seen.insert(SurfaceLibrary.pattern(of: name) ?? "")
            }
            SurfaceLibrary.dress(e, visualStep: 3)
            #expect(models(in: e).flatMap(\.materials).allSatisfy { ($0 as? PhysicallyBasedMaterial)?.normal.texture == nil })
        }
        #expect(seen.isSuperset(of: ["snow", "brick", "wood", "metal", "fabric", "stone", "bark", "leaf"]))
    }

    @Test func groundShaderLoads() throws {
        let layout = StreetLayout.first
        let map = try #require(SnowColorMap(grid: SnowWorld(layout: layout).grid, layout: layout))
        let ground = try #require(GroundMaterial(map: map))
        #expect(ground.street(visualStep: 3) == nil && ground.street(visualStep: 4) != nil && ground.yard(visualStep: 4) != nil)
    }

    /// Cızıqlar kürəyin getdiyi istiqamətdədir, toxunulmamış qarda iz yoxdur.
    @Test func shovelLeavesTrailAlongItsPath() {
        var world = SnowWorld(layout: .first)
        world.touchDown(at: [-0.4, 8])
        world.target = [-0.4, 3]
        for _ in 0..<120 { world.update(dt: 1 / 60) }
        func trail(_ p: SIMD2<Float>) -> SIMD2<Float> { world.grid.freeIndex(at: p).map { world.grid.trail[$0] } ?? .zero }
        #expect(distance(trail([-0.4, 6]), [-1, 0]) < 0.1)   // z oxu boyunca: cos 2a = -1
        #expect(trail([-3.2, -9]) == .zero)
        #expect(SnowColorMap.state(thickness: 0, kind: .ice, trail: .zero) == [0, 255, 128, 128])
    }
}
