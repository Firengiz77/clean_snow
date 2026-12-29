import CoreHaptics

/// Qar növünə uyğun titrəyiş. Dəstəkləməyən cihazda heç nə etmir.
@MainActor
final class HapticEngine {
    private var engine: CHHapticEngine?
    private var rumble: (any CHHapticAdvancedPatternPlayer)?
    private var isEnabled = false
    private var isStarted = false
    private var untilNextTap: Float = 0

    let isSupported = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    func setEnabled(_ enabled: Bool) {
        guard isSupported, enabled != isEnabled else { return }
        isEnabled = enabled
        if enabled { start() } else { stop() }
    }

    func resume() {
        if isEnabled, !isStarted { start() }
    }

    func update(_ feel: ShovelFeel, dt: Float) {
        guard isEnabled, isStarted else { return }
        // Təzə qar yumşaq və davamlı, yük artdıqca güclü.
        // Geniş kürək ağır basır, qarüfürən dayananda da titrəyir.
        let heavy: Float = feel.pitch < 0.8 ? 1.4 : 1
        let strength = min(max(feel.intensity * (0.25 + 0.35 * feel.load) * max(feel.fresh, 0.3) * heavy, feel.motor * 0.45), 1)
        try? rumble?.sendParameters([
            CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: strength, relativeTime: 0),
        ], atTime: CHHapticTimeImmediate)

        untilNextTap -= dt
        if untilNextTap <= 0, feel.strike > 0 {
            // Buz qıran: seyrək, ağır və iti zərbə.
            tap(intensity: 0.35 + 0.65 * feel.strike, sharpness: 0.8)
            untilNextTap = (0.30 - 0.14 * feel.speed) * .random(in: 0.85...1.15)
            return
        }
        let solid = max(feel.hard, feel.ice)
        guard untilNextTap <= 0, solid > 0.1, feel.speed > 0.05 else { return }
        let isIce = feel.ice > feel.hard
        // Bərk qar tez-tez və orta, buz seyrək və iti.
        tap(intensity: (isIce ? 0.9 : 0.5) * (0.4 + 0.6 * feel.speed) * solid, sharpness: isIce ? 0.95 : 0.45)
        let gap: Float = isIce ? .random(in: 0.08...0.24) : .random(in: 0.03...0.07)
        untilNextTap = gap / (0.5 + 0.5 * feel.speed)
    }

    /// Tək zərbə: maşından qar düşəndə də işlənir.
    func tap(intensity: Float, sharpness: Float) {
        guard isEnabled, isStarted, let engine else { return }
        let event = CHHapticEvent(eventType: .hapticTransient, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: min(intensity, 1)),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
        ], relativeTime: 0)
        guard let pattern = try? CHHapticPattern(events: [event], parameters: []) else { return }
        try? engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
    }

    private func start() {
        do {
            let engine = try self.engine ?? makeEngine()
            self.engine = engine
            try engine.start()
            let event = CHHapticEvent(eventType: .hapticContinuous, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.15),
            ], relativeTime: 0, duration: 20)
            let silent = CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: 0, relativeTime: 0)
            let player = try engine.makeAdvancedPlayer(with: CHHapticPattern(events: [event], parameters: [silent]))
            player.loopEnabled = true
            try player.start(atTime: CHHapticTimeImmediate)
            rumble = player
            isStarted = true
        } catch {
            stop()
        }
    }

    private func stop() {
        isStarted = false
        rumble = nil
        engine?.stop()
    }

    private func makeEngine() throws -> CHHapticEngine {
        let engine = try CHHapticEngine()
        engine.playsHapticsOnly = true
        // Bu bloklar başqa axından çağırılır.
        engine.stoppedHandler = { @Sendable [weak self] _ in
            Task { @MainActor in self?.engineStopped() }
        }
        engine.resetHandler = { @Sendable [weak self] in
            Task { @MainActor in self?.engineStopped(); self?.resume() }
        }
        return engine
    }

    private func engineStopped() {
        isStarted = false
        rumble = nil
    }
}
