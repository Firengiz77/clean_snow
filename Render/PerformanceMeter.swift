import Observation
import UIKit

/// Ölçü rejimi. Sazlama menyusundan (DEBUG) və ya `-meter YES` ilə açılır; ayar yadda qaldığı üçün Release build-də də ölçmək olur.
@MainActor @Observable
final class PerformanceMeter {
    private(set) var log = PerformanceLog()
    private(set) var quality = GraphicsQuality.high
    var isOn: Bool {
        didSet {
            guard isOn != oldValue else { return }
            UserDefaults.standard.set(isOn, forKey: "meter")
            restart()
        }
    }
    @ObservationIgnored private var live = PerformanceLog()
    @ObservationIgnored private var last: CFTimeInterval?
    @ObservationIgnored private var sinceSample: Double = 0

    init() {
        isOn = UserDefaults.standard.bool(forKey: "meter")
        UIDevice.current.isBatteryMonitoringEnabled = isOn
    }

    func restart() {
        live = PerformanceLog()
        log = live
        last = nil
        UIDevice.current.isBatteryMonitoringEnabled = isOn
    }

    /// Hər kadrda. Fasilədə və menyuda ölçülmür.
    func tick(isPlaying: Bool, quality: GraphicsQuality) {
        guard isOn else { return }
        let now = CACurrentMediaTime()
        defer { last = isPlaying ? now : nil }
        guard isPlaying, let last else { return }
        live.frame(now - last)
        sinceSample += now - last
        // Ekrandakı yazı saniyədə bir dəfə dəyişir ki, ölçünün özü yük olmasın.
        guard sinceSample >= 1 else { return }
        sinceSample = 0
        live.sample(memory: Self.footprint, heat: ProcessInfo.processInfo.thermalState.rawValue, battery: Double(UIDevice.current.batteryLevel))
        log = live
        self.quality = quality
    }

    var report: String {
        let name = switch quality { case .high: "yüksək"; case .medium: "orta"; case .low: "aşağı" }
        return log.report(device: "\(Self.model), iOS \(UIDevice.current.systemVersion)", quality: name)
    }

    /// Sistemin tətbiqə yazdığı yaddaş, MB (Xcode-dakı rəqəm).
    private static var footprint: Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }

    private static var model: String {
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
}
