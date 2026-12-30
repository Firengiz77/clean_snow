import Foundation
import Observation

@MainActor @Observable
final class AppSettings {
    static let visualStepRange = 0...12

    /// VISUAL_STEP: 0 = kutular, 1...12 = vizual addımlar.
    var visualStep: Int { didSet { defaults.set(visualStep, forKey: "VISUAL_STEP") } }

    var isFirstPerson: Bool { didSet { defaults.set(isFirstPerson, forKey: "firstPerson") } }
    var isMusicOn: Bool { didSet { defaults.set(isMusicOn, forKey: "music") } }
    /// Qarın, küləyin və düymələrin səsi.
    var isSoundOn: Bool { didSet { defaults.set(isSoundOn, forKey: "sound") } }
    var isHapticsOn: Bool { didSet { defaults.set(isHapticsOn, forKey: "haptics") } }

    var quality: QualityChoice { didSet { defaults.set(quality.rawValue, forKey: "quality") } }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isMusicOn = defaults.object(forKey: "music") as? Bool ?? true
        isSoundOn = defaults.object(forKey: "sound") as? Bool ?? true
        isHapticsOn = defaults.object(forKey: "haptics") as? Bool ?? true
        isFirstPerson = defaults.object(forKey: "firstPerson") == nil || defaults.bool(forKey: "firstPerson")
        quality = defaults.string(forKey: "quality").flatMap(QualityChoice.init(rawValue:)) ?? .automatic
        // Hazır olan son vizual addım.
        let stored = defaults.object(forKey: "VISUAL_STEP") == nil ? 12 : defaults.integer(forKey: "VISUAL_STEP")
        visualStep = min(max(stored, Self.visualStepRange.lowerBound), Self.visualStepRange.upperBound)
    }
}
