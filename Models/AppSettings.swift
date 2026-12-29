import Foundation
import Observation

@MainActor @Observable
final class AppSettings {
    static let visualStepRange = 0...12

    /// VISUAL_STEP: 0 = kutular, 1...12 = vizual addımlar.
    var visualStep: Int { didSet { defaults.set(visualStep, forKey: "VISUAL_STEP") } }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.integer(forKey: "VISUAL_STEP")
        visualStep = min(max(stored, Self.visualStepRange.lowerBound), Self.visualStepRange.upperBound)
    }
}
