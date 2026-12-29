import RealityKit
import Testing
@testable import SehereQeder

@MainActor
struct ModelTests {
    private let layout = StreetLayout.first

    @Test(arguments: ModelLibrary.Name.allCases)
    func modelLoads(name: ModelLibrary.Name) throws {
        let e = try #require(ModelLibrary.clone(name))
        #expect(e.visualBounds(relativeTo: nil).extents.min() > 0.05)
    }

    /// Modelin ölçüsü ilə toqquşma sərhədi üst-üstə düşür.
    @Test func modelsMatchCollisionBounds() throws {
        for (i, car) in layout.cars.enumerated() {
            let b = try #require(ModelLibrary.clone(ModelLibrary.car(i))).visualBounds(relativeTo: nil)
            #expect(abs(b.min.y) < 0.02 && b.max.y > 1.3 && b.max.y < 1.6)
            #expect(abs(b.extents.x - car.size.x) < 0.1 && abs(b.extents.z - car.size.y) < 0.1)
            let snow = try #require(ModelLibrary.clone(ModelLibrary.carSnow(i))).visualBounds(relativeTo: nil)
            #expect(snow.min.y > 0.5 && snow.max.y > b.max.y)
        }
        for (house, name) in zip(layout.houses, [ModelLibrary.Name.houseBrick, .houseSiding]) {
            let b = try #require(ModelLibrary.clone(name)).visualBounds(relativeTo: nil)
            #expect(abs(b.extents.z - house.size.y) < 0.4 && b.max.x < 0.65 && b.min.x < -house.size.x)
        }
        let blade = try #require(ModelLibrary.clone(.shovel)).visualBounds(relativeTo: nil)
        #expect(abs(blade.extents.x - SnowConfig().bladeWidth) < 0.05 && abs(blade.min.y) < 0.02)
        #expect(blade.min.z > -0.06 && blade.max.z > 1)   // tiyə öndə, sap oyunçuya tərəf
    }

    @Test func carCornersAreRound() {
        let car = layout.cars[0]
        #expect(!layout.isBlocked([car.minX + 0.03, car.minZ + 0.03]))
        #expect(layout.isBlocked([car.minX + 0.03, car.center.y]) && layout.isBlocked([car.center.x, car.minZ + 0.03]))
    }

    // MARK: VISUAL_STEP 3

    @Test func propsUseEveryTemplateWithVariety() throws {
        let plan = PropPlan.make(layout: layout)
        for kind in PropKind.allCases {
            let own = plan.filter { $0.kind == kind }
            #expect((3...5).contains(kind.templates))
            #expect(Set(own.map(\.template)).count == kind.templates, "\(kind)")
            #expect(Set(own.map { $0.scale.y }).count > 3)
        }
        #expect(plan.count > 150)
    }

    /// Yolun, qapıların və qar yerlərinin üstündə heç nə yoxdur.
    @Test func propsKeepStreetOpen() throws {
        let b = layout.bounds
        for p in PropPlan.make(layout: layout) {
            if p.kind == .icicles { #expect(p.position.y - 0.62 * p.scale.y > 2); continue }
            if layout.furniture.contains(where: { $0.area.contains(p.ground) }) { continue }
            let nearest = simd_clamp(p.ground, [b.minX, b.minZ], [b.maxX, b.maxZ])
            #expect(distance(nearest, p.ground) > (p.kind == .tree ? 1.2 : 0.3), "\(p.kind) \(p.ground)")
        }
        let zones = layout.doors + layout.dumps + [layout.road]
        for item in layout.furniture {
            let corners = [SIMD2(item.area.minX, item.area.minZ), SIMD2(item.area.maxX - 0.01, item.area.maxZ - 0.01), item.area.center]
            #expect(corners.allSatisfy { p in !zones.contains { $0.contains(p) } })
            // Model öz sahəsindən kənara çıxmır.
            let e = try #require(ModelLibrary.clone(file: ModelLibrary.prop(item.kind, item.template)))
            let size = e.visualBounds(relativeTo: nil).extents
            #expect(size.z < item.area.size.x + 0.06 && size.x < item.area.size.y + 0.06)
        }
    }

    @Test func instancingKeepsOneMeshPerTemplate() throws {
        let plan = PropPlan.make(layout: layout)
        let root = StreetProps.build(plan)
        #expect(root.children.count == PropKind.allCases.reduce(0) { $0 + $1.templates })
        var drawn = 0, stored = 0, copies = 0
        for case let e as ModelEntity in root.children {
            let mesh = try #require(e.model?.mesh.contents)
            let triangles = mesh.models.reduce(0) { $0 + $1.parts.reduce(0) { $0 + ($1.triangleIndices?.count ?? 0) / 3 } }
            stored += triangles
            copies += mesh.instances.count
            drawn += triangles * mesh.instances.count
        }
        print("PROPS surət \(copies), saxlanan üçbucaq \(stored), çəkilən \(drawn)")
        #expect(copies == plan.count)
        #expect(drawn < 600_000)
        // Dik durur və yerdədir.
        let tree = try #require(StreetProps.instanced("tree_a", [matrix_identity_float4x4])).visualBounds(relativeTo: nil)
        #expect(tree.max.y > 4 && abs(tree.min.y) < 0.2)
    }
}
