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
}
