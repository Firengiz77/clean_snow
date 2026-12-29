import Foundation
import Observation

@MainActor @Observable
final class AppSettings {
    static let visualStepRange = 0...12

    /// VISUAL_STEP: 0 = kutular, 1...12 = vizual addımlar.
    var visualStep: Int { didSet { defaults.set(visualStep, forKey: "VISUAL_STEP") } }

    var isSoundOn: Bool { didSet { defaults.set(isSoundOn, forKey: "sound") } }
    var isHapticsOn: Bool { didSet { defaults.set(isHapticsOn, forKey: "haptics") } }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isSoundOn = defaults.object(forKey: "sound") as? Bool ?? true
        isHapticsOn = defaults.object(forKey: "haptics") as? Bool ?? true
        let stored = defaults.integer(forKey: "VISUAL_STEP")
        visualStep = min(max(stored, Self.visualStepRange.lowerBound), Self.visualStepRange.upperBound)
    }
}
