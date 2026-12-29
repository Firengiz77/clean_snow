import Foundation

/// Telefonda ölçmə: FPS, yaddaş, qızma və batareya. Saf hesabdır, rəqəmləri `PerformanceMeter` verir.
struct PerformanceLog: Equatable, Sendable {
    private(set) var seconds: Double = 0
    private(set) var frames = 0
    /// Kadrların uzunluğu, 1 ms-lik qutular; sonuncu qutu daha uzun olanlardır.
    private var histogram = [Int](repeating: 0, count: 101)
    private(set) var recentFPS: Double = 0
    private var recentTime: Double = 0
    private var recentFrames = 0
    private(set) var memory: Double = 0
    private(set) var peakMemory: Double = 0
    private(set) var heat = 0
    private(set) var worstHeat = 0
    private(set) var firstBattery: Double?
    private(set) var battery: Double?

    var averageFPS: Double { seconds > 0 ? Double(frames) / seconds : 0 }

    /// Ən yavaş 1% kadrın sərhədi: ilişmələr ortalamada gizlənir, burada görünür.
    var lowFPS: Double {
        guard frames > 0 else { return 0 }
        var left = max(frames / 100, 1)
        for (ms, count) in histogram.enumerated().reversed() where count > 0 {
            left -= count
            if left <= 0 { return 1000 / (Double(ms) + 0.5) }
        }
        return 0
    }

    mutating func frame(_ dt: Double) {
        guard dt > 0, dt < 0.5 else { return }
        seconds += dt
        frames += 1
        histogram[min(Int(dt * 1000), 100)] += 1
        recentTime += dt
        recentFrames += 1
        if recentTime >= 1 {
            recentFPS = Double(recentFrames) / recentTime
            recentTime = 0
            recentFrames = 0
        }
    }

    /// `battery` 0...1, bilinməyəndə mənfidir.
    mutating func sample(memory: Double, heat: Int, battery: Double) {
        self.memory = memory
        peakMemory = max(peakMemory, memory)
        self.heat = heat
        worstHeat = max(worstHeat, heat)
        guard battery >= 0 else { return }
        if firstBattery == nil { firstBattery = battery }
        self.battery = battery
    }

    static func heatName(_ level: Int) -> String { ["normal", "ilıq", "isti", "çox isti"][min(max(level, 0), 3)] }

    func report(device: String, quality: String) -> String {
        func n(_ v: Double, _ digits: Int = 0) -> String { String(format: "%.\(digits)f", v) }
        var lines = [
            "Cihaz: \(device), qrafika: \(quality)",
            "Müddət: \(n(seconds / 60, 1)) dəq",
            "FPS: orta \(n(averageFPS, 1)), ən yavaş 1% \(n(lowFPS, 1))",
            "Yaddaş: indi \(n(memory)) MB, ən çox \(n(peakMemory)) MB",
            "Qızma: indi \(Self.heatName(heat)), ən çox \(Self.heatName(worstHeat))",
        ]
        if let firstBattery, let battery { lines.append("Batareya: \(n(firstBattery * 100))% → \(n(battery * 100))%") }
        return lines.joined(separator: "\n")
    }
}
