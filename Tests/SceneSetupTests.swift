import Foundation
import Testing
@testable import SehereQeder

@MainActor
struct SceneSetupTests {
    @Test func visualStepIsStoredAndClamped() throws {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        AppSettings(defaults: defaults).visualStep = 7
        #expect(AppSettings(defaults: defaults).visualStep == 7)
        defaults.set(99, forKey: "VISUAL_STEP")
        #expect(AppSettings(defaults: defaults).visualStep == 12)
    }

    @Test func newInstallStartsInFirstPersonWithRaisedSnow() throws {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        let settings = AppSettings(defaults: defaults)
        #expect(settings.isFirstPerson && settings.visualStep == 10)
        settings.visualStep = 0
        #expect(AppSettings(defaults: defaults).visualStep == 0)
    }

    @Test func rayFindsCar() {
        let car = GroundRect(minX: -1, maxX: 1, minZ: -5, maxZ: -3)
        #expect(rayHit(origin: [0, 1, 0], direction: [0, 0, -1], box: car, height: 1.4) == 3)
        #expect(rayHit(origin: [0, 1, 0], direction: [0, 0, 1], box: car, height: 1.4) == nil)
        #expect(rayHit(origin: [3, 1, 0], direction: [0, 0, -1], box: car, height: 1.4) == nil)
    }

    @Test(arguments: [Float(0.46), 0.5625, 0.75, 1])
    func streetFitsScreenAndTouchMapsBack(aspect: Float) throws {
        let bounds = StreetLayout.first.bounds
        let rig = CameraRig(aspect: aspect, bounds: bounds)
        for p in [SIMD2<Float>(-6, -12), [6, 12], [0, 0], [3, -5]] {
            let ndc = rig.project([p.x, 0, p.y])
            #expect(abs(ndc.x) <= 1 && abs(ndc.y) <= 1)
            let back = try #require(rig.ground(atNDC: ndc))
            #expect(abs(back.x - p.x) < 0.01 && abs(back.y - p.y) < 0.01)
        }
    }
}
