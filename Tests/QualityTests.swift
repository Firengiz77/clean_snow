import Foundation
import Testing
import UIKit
@testable import SehereQeder

struct QualityTests {
    private func run(_ g: inout QualityGovernor, fps: Float, seconds: Float) {
        for _ in 0..<Int(fps * seconds) { g.frame(1 / fps) }
    }

    @Test func oldPhonesStartLighter() {
        #expect(GraphicsQuality.suited(toAppleFamily: 5) == .low)
        #expect(GraphicsQuality.suited(toAppleFamily: 7) == .medium)
        #expect(GraphicsQuality.suited(toAppleFamily: 9) == .high)
        #expect(GraphicsQuality.suited(toAppleFamily: nil) == .high)
    }

    @Test func levelsGetLighter() {
        for (light, heavy) in [(GraphicsQuality.low, GraphicsQuality.medium), (.medium, .high)] {
            #expect(light.renderScale < heavy.renderScale && light.particleShare < heavy.particleShare)
            #expect(heavy.lowered == light)
        }
        #expect(GraphicsQuality.low.lowered == .low)
    }

    @Test func steadySlownessLowersQualityStepByStep() {
        var g = QualityGovernor(base: .high)
        run(&g, fps: 60, seconds: 30)
        #expect(g.quality == .high)
        run(&g, fps: 40, seconds: 7)
        #expect(g.quality == .medium)
        run(&g, fps: 40, seconds: 60)
        #expect(g.quality == .low)
    }

    @Test func singleHitchAndPauseChangeNothing() {
        var g = QualityGovernor(base: .high)
        for _ in 0..<10 {
            run(&g, fps: 60, seconds: 6)
            g.frame(0.3)
            g.frame(20)
            run(&g, fps: 30, seconds: 2)
            g.rest()
        }
        #expect(g.quality == .high)
    }

    @Test func heatLowersOnceAndReturnsOnlyWhenCool() {
        var g = QualityGovernor(base: .high)
        g.heat(.serious)
        #expect(g.quality == .medium)
        g.heat(.critical)
        g.heat(.fair)
        #expect(g.quality == .medium)
        g.heat(.nominal)
        #expect(g.quality == .high)
    }

    @MainActor @Test func choiceIsStored() throws {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        #expect(AppSettings(defaults: defaults).quality == .automatic)
        AppSettings(defaults: defaults).quality = .low
        #expect(AppSettings(defaults: defaults).quality == .low)
    }

    @Test func thinnerParticlesOnWeakPhones() {
        func count(_ density: Float) -> Int {
            var spray = SnowSpray()
            spray.density = density
            let car = GroundRect(minX: -1, maxX: 1, minZ: -2, maxZ: 2), rules = NightRules()
            spray.land(RoofSnow(car: car, rules: rules), rules: rules)
            return spray.particles.count
        }
        #expect(count(1) == 150)
        #expect((30...90).contains(count(0.4)))
    }

    @Test func logSeesHitchesTheAverageHides() {
        var log = PerformanceLog()
        for i in 0..<6000 { log.frame(i % 50 == 0 ? 0.050 : 1.0 / 60) }
        #expect(log.averageFPS > 55)
        #expect((18...21).contains(log.lowFPS))
        log.frame(30)
        #expect(log.frames == 6000)
        log.sample(memory: 300, heat: 0, battery: 0.9)
        log.sample(memory: 250, heat: 2, battery: 0.85)
        log.sample(memory: 260, heat: 1, battery: -1)
        #expect(log.peakMemory == 300 && log.memory == 260 && log.worstHeat == 2 && log.heat == 1)
        #expect(log.report(device: "x", quality: "y").contains("90% → 85%"))
    }
}

/// App Store üçün paketin içində olmalı olanlar.
struct ReleaseTests {
    @Test func privacyManifestIsHonest() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let plist = try #require(PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
        #expect(plist["NSPrivacyTracking"] as? Bool == false)
        #expect((plist["NSPrivacyCollectedDataTypes"] as? [Any])?.isEmpty == true)
        let used = (plist["NSPrivacyAccessedAPITypes"] as? [[String: Any]])?.compactMap { $0["NSPrivacyAccessedAPIType"] as? String }
        #expect(used == ["NSPrivacyAccessedAPICategoryUserDefaults"])
    }

    @Test func launchScreenAndIconExist() throws {
        let launch = try #require(Bundle.main.object(forInfoDictionaryKey: "UILaunchScreen") as? [String: Any])
        #expect(UIImage(named: try #require(launch["UIImageName"] as? String)) != nil)
        #expect(UIColor(named: try #require(launch["UIColorName"] as? String)) != nil)
        #expect(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") != nil)
    }
}
