import Foundation
import Testing
@testable import SehereQeder

struct SoundTests {
    private let rate = 48_000.0

    private func feel(speed: Float, load: Float = 0.4, fresh: Float = 0, hard: Float = 0, ice: Float = 0) -> ShovelFeel {
        var f = ShovelFeel()
        f.speed = speed; f.load = load; f.fresh = fresh; f.hard = hard; f.ice = ice
        return f
    }

    private func render(_ synth: inout SnowSynth, _ f: ShovelFeel, seconds: Double, isOn: Bool = true) -> [Float] {
        renderStereo(&synth, f, seconds: seconds, isOn: isOn).left
    }

    private func renderStereo(_ synth: inout SnowSynth, _ f: ShovelFeel, seconds: Double, isOn: Bool = true) -> (left: [Float], right: [Float]) {
        var left = [Float](repeating: 0, count: Int(seconds * rate)), right = left
        for start in stride(from: 0, to: left.count, by: 512) {
            left.withUnsafeMutableBufferPointer { l in
                right.withUnsafeMutableBufferPointer { r in
                    let part = start..<min(start + 512, l.count)
                    synth.render(left: UnsafeMutableBufferPointer(rebasing: l[part]), right: UnsafeMutableBufferPointer(rebasing: r[part]), feel: f, isOn: isOn)
                }
            }
        }
        return (left, right)
    }

    /// 3 kHz-dən yuxarı enerjinin payı: şırıltının ölçüsü.
    private func hissShare(_ x: [Float]) -> Float {
        let k = 1 - exp(-2 * Float.pi * 3000 / Float(rate))
        var a: Float = 0, b: Float = 0
        let high = x.map { v -> Float in a += (v - a) * k; b += (a - b) * k; return v - b }
        return pow(rms(high) / rms(x), 2)
    }

    private func rms<C: Collection>(_ x: C) -> Float where C.Element == Float {
        (x.reduce(0) { $0 + $1 * $1 } / Float(x.count)).squareRoot()
    }

    /// Orta tezliyin təxmini: işarə dəyişmələrinin sayı.
    private func brightness(_ x: [Float]) -> Float {
        Float(zip(x, x.dropFirst()).count { $0 * $1 < 0 }) / Float(x.count)
    }

    @Test func fasterAndHeavierIsLouder() {
        func level(_ speed: Float, _ load: Float) -> Float {
            var s = SnowSynth(sampleRate: rate)
            return rms(render(&s, feel(speed: speed, load: load, fresh: 1), seconds: 1).suffix(24_000))
        }
        #expect(level(1, 0.4) > level(0.3, 0.4) * 1.5)
        #expect(level(0.6, 1) > level(0.6, 0))
    }

    @Test func loadLowersTone() {
        var a = SnowSynth(sampleRate: rate), b = SnowSynth(sampleRate: rate)
        #expect(brightness(render(&a, feel(speed: 0.7, load: 0, fresh: 1), seconds: 1)) > brightness(render(&b, feel(speed: 0.7, load: 1, fresh: 1), seconds: 1)))
    }

    @Test func everyKindIsAudibleCleanAndFinite() {
        for f in [feel(speed: 0.8, fresh: 1), feel(speed: 0.8, hard: 1), feel(speed: 0.8, ice: 1)] {
            var s = SnowSynth(sampleRate: rate), quiet = SnowSynth(sampleRate: rate)
            let sound = render(&s, f, seconds: 2), wind = render(&quiet, ShovelFeel(), seconds: 2)
            #expect(sound.allSatisfy { $0.isFinite && abs($0) < 1 })
            #expect(rms(sound) > rms(wind) * 2)
        }
    }

    @Test func stoppingFadesSmoothlyToWind() {
        var s = SnowSynth(sampleRate: rate)
        let moving = render(&s, feel(speed: 1, fresh: 1), seconds: 1)
        var still = feel(speed: 0, fresh: 1)
        still.load = 0
        let tail = render(&s, still, seconds: 2)
        let full = rms(moving.suffix(12_000))
        #expect(rms(tail[0..<1200]) > full * 0.4)       // qəfil kəsilmir
        #expect(rms(tail.suffix(24_000)) < full * 0.3)   // sonda yalnız külək qalır
        #expect(rms(tail.suffix(24_000)) > 0.0005)
    }

    /// Qar şırıldamır: enerji aşağı və orta tezlikdədir, səs dalğa-dalğa xırtlayır.
    @Test func freshSnowCrunchesInsteadOfHissing() {
        var s = SnowSynth(sampleRate: rate)
        let x = Array(render(&s, feel(speed: 0.8, fresh: 1), seconds: 4).suffix(144_000))
        let white = (0..<48_000).map { _ in Float.random(in: -1...1) }
        #expect(hissShare(white) > 0.7)
        #expect(hissShare(x) < 0.4)
        let env = stride(from: 0, to: x.count, by: 480).map { rms(x[$0..<$0 + 480]) }
        let mean = env.reduce(0, +) / Float(env.count)
        let spread = (env.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Float(env.count)).squareRoot()
        #expect(spread / mean > 0.35)
    }

    /// Dənələr səhnəyə yayılır, amma ortada qalan mono dinamikdə də itmir.
    @Test func soundIsWide() {
        var s = SnowSynth(sampleRate: rate)
        let x = renderStereo(&s, feel(speed: 0.8, fresh: 1), seconds: 3)
        let side = zip(x.left, x.right).map { ($0 - $1) / 2 }, middle = zip(x.left, x.right).map { ($0 + $1) / 2 }
        #expect(rms(side) > rms(middle) * 0.15)
        #expect(rms(middle) > rms(side))
    }

    @Test func liftedLoadSettlesSoftly() {
        var s = SnowSynth(sampleRate: rate), quiet = SnowSynth(sampleRate: rate)
        _ = render(&s, ShovelFeel(), seconds: 0.5)
        _ = render(&quiet, ShovelFeel(), seconds: 0.5)
        s.settle(1)
        let drop = render(&s, ShovelFeel(), seconds: 2), wind = render(&quiet, ShovelFeel(), seconds: 2)
        #expect(rms(drop.prefix(24_000)) > rms(wind.prefix(24_000)) * 2)
        #expect(rms(drop.suffix(12_000)) < rms(wind.suffix(12_000)) * 1.5)
    }

    @Test func mutedIsSilent() {
        var s = SnowSynth(sampleRate: rate)
        #expect(render(&s, feel(speed: 1, fresh: 1), seconds: 1, isOn: false).allSatisfy { $0 == 0 })
    }

    /// Səsin gücü heç bir gecikmədə özünü təkrarlamır.
    @Test func soundDoesNotLoop() {
        var s = SnowSynth(sampleRate: rate)
        let x = render(&s, feel(speed: 0.8, fresh: 0.5, hard: 0.5), seconds: 6)
        let env = stride(from: 4800, to: x.count - 480, by: 480).map { rms(x[$0..<$0 + 480]) }
        let mean = env.reduce(0, +) / Float(env.count)
        let e = env.map { $0 - mean }
        let power = e.reduce(0) { $0 + $1 * $1 } / Float(e.count)
        for lag in 30..<(e.count / 2) {
            let c = (0..<(e.count - lag)).reduce(Float(0)) { $0 + e[$1] * e[$1 + lag] } / Float(e.count - lag)
            #expect(c / power < 0.5)
        }
    }

    @Test func feelFollowsSnowKind() {
        let ice = ShovelFeel(ShovelContact(speed: 2, load: 0.1, fresh: 0.2, hard: 0, ice: 0.8))
        let hard = ShovelFeel(ShovelContact(speed: 2, load: 0.1, fresh: 0.2, hard: 0.8, ice: 0))
        #expect(ice.ice > ice.hard && ice.ice > ice.fresh)
        #expect(hard.hard > hard.ice && hard.hard > hard.fresh)
        #expect(ShovelFeel(ShovelContact()).intensity == 0)
    }

    @MainActor @Test func unsupportedHapticsAreHarmless() {
        let haptics = HapticEngine()
        haptics.setEnabled(true)
        haptics.update(feel(speed: 1, ice: 1), dt: 1)
        haptics.tap(intensity: 1, sharpness: 1)
        haptics.resume()
        haptics.setEnabled(false)
    }

    @MainActor @Test func soundReturnsAfterInterruption() async throws {
        let engine = SoundEngine()
        engine.setEnabled(effects: true, music: false)
        try #require(engine.isRunning)
        try await Task.sleep(for: .milliseconds(200))
        func post(_ type: UInt) {
            NotificationCenter.default.post(name: Notification.Name("AVAudioSessionInterruptionNotification"), object: nil,
                                            userInfo: ["AVAudioSessionInterruptionTypeKey": type])
        }
        func wait(until running: Bool) async throws {
            for _ in 0..<50 where engine.isRunning != running { try await Task.sleep(for: .milliseconds(50)) }
        }
        post(1)
        try await wait(until: false)
        #expect(!engine.isRunning)
        post(0)
        try await wait(until: true)
        #expect(engine.isRunning)
    }

    /// Düymə: qısa, eşidilən və yarım saniyədən sonra sönən səs.
    @Test func buttonTapIsShort() {
        var a = SnowSynth(sampleRate: rate), b = SnowSynth(sampleRate: rate)
        a.tap()
        let tapped = render(&a, ShovelFeel(), seconds: 2), quiet = render(&b, ShovelFeel(), seconds: 2)
        let start = 0..<Int(0.35 * rate), late = Int(1.5 * rate)..<Int(2 * rate)
        #expect(rms(tapped[start]) > rms(quiet[start]) * 1.5 && rms(tapped[start]) > 0.01)
        #expect(rms(tapped[late]) < 0.02 && tapped.allSatisfy { abs($0) < 0.6 })
    }

    /// Menyunun musiqisi: kəsilmir, dövrənin ucları birləşir, küy və sükut yoxdur, hər dəfə eynidir.
    @Test func menuTuneLoopsSeamlessly() {
        let tune = MenuTune()
        for x in [tune.left, tune.right] {
            #expect(x.count == MenuTune.length && x.allSatisfy { $0.isFinite && abs($0) <= 0.5001 })
            #expect(rms(x) > 0.03)
            // Dövrənin birləşdiyi yerdə sıçrayış ətrafdakı adi addımdan böyük deyil.
            let steps = zip(x, x.dropFirst()).map { abs($1 - $0) }
            #expect(abs(x[0] - x[x.count - 1]) <= (steps.max() ?? 0))
            let bar = MenuTune.beat * 4, loud = (0..<MenuTune.bars).map { rms(x[($0 * bar)..<(($0 + 1) * bar)]) }
            #expect((loud.min() ?? 0) > 0.3 * (loud.max() ?? 0), "\(loud)")
            // Fırça və zənglər melodiyanı basmır: 3 kHz-dən yuxarı pay azdır.
            let k = 1 - exp(-2 * Float.pi * 3000 / Float(MenuTune.rate))
            var a: Float = 0, b: Float = 0
            let high = x.map { v -> Float in a += (v - a) * k; b += (a - b) * k; return v - b }
            #expect(pow(rms(high) / rms(x), 2) < 0.25)
        }
        #expect(rms(tune.left[..<48_000]) != rms(tune.right[..<48_000]))
        #expect(MenuTune().left == tune.left)
        if let folder = ProcessInfo.processInfo.environment["TUNE_OUT"] {
            let data = zip(tune.left, tune.right).flatMap { [$0, $1] }.withUnsafeBytes { Data($0) }
            try? data.write(to: URL(filePath: folder))
        }
    }

    @Test @MainActor func musicAndEffectsAreSeparate() throws {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        let settings = AppSettings(defaults: defaults)
        #expect(settings.isMusicOn && settings.isSoundOn)
        settings.isMusicOn = false
        let again = AppSettings(defaults: defaults)
        #expect(!again.isMusicOn && again.isSoundOn)
    }
}
