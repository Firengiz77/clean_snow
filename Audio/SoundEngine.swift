import AVFoundation
import Synchronization

/// Əsas axından səs axınına kilidsiz ötürülən dəyərlər.
private final class SoundParameters: Sendable {
    private let speed = Atomic<UInt32>(0), load = Atomic<UInt32>(0)
    private let fresh = Atomic<UInt32>(0), hard = Atomic<UInt32>(0), ice = Atomic<UInt32>(0)
    private let pitch = Atomic<UInt32>(Float(1).bitPattern), strike = Atomic<UInt32>(0), motor = Atomic<UInt32>(0), storm = Atomic<UInt32>(0)
    private let on = Atomic<Bool>(false)
    private let thud = Atomic<Bool>(false)
    private let settle = Atomic<UInt32>(0)

    func requestSettle(_ amount: Float) { settle.store(amount.bitPattern, ordering: .relaxed) }
    func takeSettle() -> Float { Float(bitPattern: settle.exchange(0, ordering: .relaxed)) }

    func requestThud() { thud.store(true, ordering: .relaxed) }
    func takeThud() -> Bool { thud.exchange(false, ordering: .relaxed) }

    func store(_ f: ShovelFeel) {
        speed.store(f.speed.bitPattern, ordering: .relaxed)
        load.store(f.load.bitPattern, ordering: .relaxed)
        fresh.store(f.fresh.bitPattern, ordering: .relaxed)
        hard.store(f.hard.bitPattern, ordering: .relaxed)
        ice.store(f.ice.bitPattern, ordering: .relaxed)
        pitch.store(f.pitch.bitPattern, ordering: .relaxed)
        strike.store(f.strike.bitPattern, ordering: .relaxed)
        motor.store(f.motor.bitPattern, ordering: .relaxed)
        storm.store(f.storm.bitPattern, ordering: .relaxed)
    }

    func setOn(_ value: Bool) { on.store(value, ordering: .relaxed) }
    var isOn: Bool { on.load(ordering: .relaxed) }

    var feel: ShovelFeel {
        var f = ShovelFeel()
        f.speed = Float(bitPattern: speed.load(ordering: .relaxed))
        f.load = Float(bitPattern: load.load(ordering: .relaxed))
        f.fresh = Float(bitPattern: fresh.load(ordering: .relaxed))
        f.hard = Float(bitPattern: hard.load(ordering: .relaxed))
        f.ice = Float(bitPattern: ice.load(ordering: .relaxed))
        f.pitch = Float(bitPattern: pitch.load(ordering: .relaxed))
        f.strike = Float(bitPattern: strike.load(ordering: .relaxed))
        f.motor = Float(bitPattern: motor.load(ordering: .relaxed))
        f.storm = Float(bitPattern: storm.load(ordering: .relaxed))
        return f
    }
}

@MainActor
final class SoundEngine {
    private let parameters = SoundParameters()
    private var engine: AVAudioEngine?
    private var observers: [Task<Void, Never>] = []
    /// Oyunun səs istədiyi vəziyyət. Zəngdən sonra bərpa buna baxır.
    private var wantsSound = false

    var isRunning: Bool { engine?.isRunning ?? false }

    init() {
        observe(AVAudioSession.interruptionNotification) { engine, note in
            engine.interruption(note)
        }
        observe(AVAudioSession.mediaServicesWereResetNotification) { engine, _ in engine.rebuild() }
        observe(.AVAudioEngineConfigurationChange) { engine, _ in engine.rebuild() }
    }

    deinit { observers.forEach { $0.cancel() } }

    func setEnabled(_ enabled: Bool) {
        wantsSound = enabled
        parameters.setOn(enabled)
        if enabled { start() }
    }

    func update(_ feel: ShovelFeel) { parameters.store(feel) }

    func thud() { parameters.requestThud() }

    /// Yüklü kürək qalxdı: yığın yumşaq çökür.
    func settle(_ load: Float) { parameters.requestSettle(load) }

    /// Tətbiq yenidən aktiv olanda da çağırılır: zəngin bitmə bildirişi bəzən gəlmir.
    func resume() {
        guard wantsSound, !isRunning else { return }
        start()
    }

    private func observe(_ name: Notification.Name, _ action: @escaping @MainActor (SoundEngine, UInt?) -> Void) {
        observers.append(Task { [weak self] in
            let types = NotificationCenter.default.notifications(named: name)
                .map { $0.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt }
            for await type in types {
                guard let self else { return }
                action(self, type)
            }
        })
    }

    private func interruption(_ type: UInt?) {
        if type == AVAudioSession.InterruptionType.ended.rawValue { resume() } else { engine?.pause() }
    }

    private func rebuild() {
        engine?.stop()
        engine = nil
        resume()
    }

    private func start() {
        do {
            let session = AVAudioSession.sharedInstance()
            // .ambient: səssiz rejimə hörmət edir, istifadəçinin musiqisini kəsmir.
            try session.setCategory(.ambient, mode: .default)
            try session.setActive(true)
            let engine = self.engine ?? makeEngine()
            self.engine = engine
            if !engine.isRunning { try engine.start() }
        } catch {
            // Səs olmasa da oyun davam edir, növbəti resume() yenidən cəhd edir.
            print("Səs başlamadı: \(error)")
        }
    }

    private func makeEngine() -> AVAudioEngine {
        let engine = AVAudioEngine()
        let hardwareRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        let rate = hardwareRate > 0 ? hardwareRate : 48_000
        if let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2) {
            let node = Self.makeNode(format: format, parameters: parameters)
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
        }
        engine.prepare()
        return engine
    }

    /// nonisolated: blok real vaxt axınında işləyir, MainActor-a bağlanmamalıdır.
    private nonisolated static func makeNode(format: AVAudioFormat, parameters: SoundParameters) -> AVAudioSourceNode {
        var synth = SnowSynth(sampleRate: format.sampleRate, seed: UInt32.random(in: 1...UInt32.max))
        return AVAudioSourceNode(format: format) { _, _, _, list in
            if parameters.takeThud() { synth.thud() }
            let settled = parameters.takeSettle()
            if settled > 0 { synth.settle(settled) }
            // Standart format kanalları ayrı saxlayır: sol və sağ.
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            guard buffers.count == 2 else { return kAudio_ParamError }
            synth.render(left: UnsafeMutableBufferPointer<Float>(buffers[0]), right: UnsafeMutableBufferPointer<Float>(buffers[1]),
                         feel: parameters.feel, isOn: parameters.isOn)
            return noErr
        }
    }
}
