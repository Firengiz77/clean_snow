import Foundation
import simd

/// Ana menyunun səhnəsi: əşyaların yeri, kamera və ekrandakı toxunma sahələri. RealityKit-dən asılı deyil.
enum MenuStage {
    enum Spot: String, CaseIterable, Sendable {
        case play, tools, collection, settings

        var title: String {
            switch self {
            case .play: "OYNA"
            case .tools: "ALƏTLƏR"
            case .collection: "KOLLEKSİYA"
            case .settings: "AYARLAR"
            }
        }

        var label: String {
            switch self {
            case .play: "Oyna"
            case .tools: "Alətlər"
            case .collection: "Kolleksiya"
            case .settings: "Ayarlar"
            }
        }

        /// Modelin dibi (Blender-də sıfır nöqtəsi), dönüşü və ölçüsü.
        var place: (at: SIMD3<Float>, yaw: Float, scale: Float) {
            switch self {
            case .play: ([0.52, 0.02, 16.2], -0.08, 1.12)
            case .tools: ([-1.13, 0.05, 13.1], 0.1, 1)
            case .collection: ([-0.36, 0.09, 17.75], 0.12, 0.98)
            case .settings: ([0.65, 0.05, 17.45], -0.14, 0.8)
            }
        }

        /// Toxunma sahəsi, modelin öz ölçüsü ilə: mərkəz və yarımölçülər.
        var box: (center: SIMD3<Float>, half: SIMD2<Float>) {
            switch self {
            case .play: ([0, 1.25, 0], [0.70, 0.27])
            case .tools: ([0, 1.35, 0], [1.05, 0.72])
            case .collection: ([0, 0.42, -0.1], [0.52, 0.46])
            case .settings: ([0, 1.2, 0.2], [0.47, 0.48])
            }
        }

        /// Yazının modeldəki yeri və baş hərfin hündürlüyü.
        var caption: (at: SIMD3<Float>, size: Float) {
            switch self {
            case .play: ([-0.07, 1.25, 0.078], 0.205)
            case .tools: ([0, 1.86, 0.092], 0.175)
            case .collection: ([0, 0.24, 0.318], 0.088)
            case .settings: ([0, 0.92, 0.318], 0.116)
            }
        }
    }

    /// Başlıq lövhəsinin dibi və üzünün dünyadakı dərinliyi.
    static let title = SIMD3<Float>(0, -1.12, 12.4)
    static let titleScale: Float = 1.3
    static let titleFace: Float = 0.035
    static let titleArea = GroundRect(minX: -1.32, maxX: 1.32, minZ: 2.97, maxZ: 4.23)

    /// Kamera çox yavaş yellənir. `time` 0 olanda əsas vəziyyətdir.
    static func pose(time: Float = 0) -> ViewPose {
        let eye = SIMD3<Float>(0.045 * sin(time * 0.21), 2.45 + 0.035 * sin(time * 0.33), 21.4 + 0.1 * sin(time * 0.17))
        let target = SIMD3<Float>(0.01 * sin(time * 0.13), 1.18, 15.4)
        return ViewPose(eye: eye, forward: normalize(target - eye), fovDegrees: 60)
    }

    /// Dünyanın nöqtəsi ekranda, 0...1 (y aşağı).
    static func project(_ p: SIMD3<Float>, pose: ViewPose, aspect: Float) -> SIMD2<Float> {
        let right = normalize(cross(pose.forward, [0, 1, 0])), up = cross(right, pose.forward)
        let v = p - pose.eye, k = dot(v, pose.forward) * tan(pose.fovDegrees * .pi / 360)
        return [dot(v, right) / (k * aspect) / 2 + 0.5, 0.5 - dot(v, up) / k / 2]
    }

    /// Əşyanın ekrandakı sahəsi, 0...1.
    static func frame(of spot: Spot, aspect: Float) -> (min: SIMD2<Float>, max: SIMD2<Float>) {
        let place = spot.place, box = spot.box
        let c = place.at + box.center * place.scale, half = box.half * place.scale
        let corners = [SIMD2<Float>(-1, -1), [1, -1], [-1, 1], [1, 1]].map { project(c + [$0.x * half.x, $0.y * half.y, 0], pose: pose(), aspect: aspect) }
        return (simd_clamp(corners.reduce(corners[0], simd_min), .zero, .one), simd_clamp(corners.reduce(corners[0], simd_max), .zero, .one))
    }

    /// Barmağın başlıq lövhəsindəki yeri (lövhənin öz x, y-i), kənardadırsa nil.
    static func titlePoint(ndc: SIMD2<Float>, pose: ViewPose, aspect: Float) -> SIMD2<Float>? {
        let ray = pose.ray(ndc: ndc, aspect: aspect)
        guard ray.z < -1e-4 else { return nil }
        let t = (title.z + titleFace * titleScale - pose.eye.z) / ray.z, p = (pose.eye + ray * t - title) / titleScale
        return titleArea.expanded(by: 0.12).contains([p.x, p.y]) ? [p.x, p.y] : nil
    }
}

/// Başlığın üstündəki qar: barmaq onu sürtüb salır, menyuda dayananda yavaş-yavaş yenidən tutur.
struct TitleSnow: Sendable {
    static let columns = 140, rows = 68
    /// Hərflər lövhədən bu qədər qabarıqdır.
    static let letterDepth: Float = 0.03
    /// Son toxunuşdan bu qədər sonra qar yenidən yığılmağa başlayır, saniyə.
    static let rest: Float = 14

    /// Lövhənin üzündən qalınlıq, metr.
    private(set) var thickness: [Float]
    private var full: [Float]
    private var idle: Float = 0
    /// Görüntü yenilənməlidir.
    private(set) var isDirty = true

    /// `letters`: hər xananın hərflə örtülən payı, 0...1, yuxarıdan aşağı.
    init(letters: [Float]) {
        let w = Self.columns, h = Self.rows
        var soft = letters
        // Qar hərfin üstündə yumru oturur.
        for _ in 0..<2 {
            let old = soft
            for y in 0..<h { for x in 0..<w {
                var sum: Float = 0
                for dy in -1...1 { for dx in -1...1 { sum += old[min(max(y + dy, 0), h - 1) * w + min(max(x + dx, 0), w - 1)] } }
                soft[y * w + x] = sum / 9
            } }
        }
        var random = SeededRandom(seed: 5)
        full = (0..<(w * h)).map { i in
            let x = Float(i % w) / Float(w), y = Float(i / w) / Float(h)
            let lump = sin(x * 23 + sin(y * 9) * 1.4) * sin(y * 13 + x * 5) * 0.006 + sin(x * 61 + y * 17) * sin(y * 47) * 0.002
            // Aşağıda qar bir az qalındır, sürüşüb yığılıb.
            return 0.030 + 0.016 * y + lump + soft[i] * 0.055 + .random(in: -0.0016...0.0016, using: &random)
        }
        thickness = full
        // Bir barmaq yeri əvvəldən açıqdır: altında işıqlı yazı olduğu və silindiyi görünür.
        _ = wipe(from: [0.22, 3.12], to: [1.02, 3.46], radius: 0.13)
        full = thickness
    }

    static func cell(at p: SIMD2<Float>) -> SIMD2<Float> {
        let a = MenuStage.titleArea
        return [(p.x - a.minX) / a.size.x * Float(columns) - 0.5, (a.maxZ - p.y) / a.size.y * Float(rows) - 0.5]
    }

    static func point(_ x: Int, _ y: Int) -> SIMD2<Float> {
        let a = MenuStage.titleArea
        return [a.minX + (Float(x) + 0.5) / Float(columns) * a.size.x, a.maxZ - (Float(y) + 0.5) / Float(rows) * a.size.y]
    }

    /// `a`-dan `b`-yə çəkilən barmaq. Düşən qarın miqdarını (xana-metr) qaytarır.
    mutating func wipe(from a: SIMD2<Float>, to b: SIMD2<Float>, radius: Float = 0.15) -> Float {
        let w = Self.columns, h = Self.rows, d = b - a
        let step = MenuStage.titleArea.size.x / Float(w), reach = Int(radius / step) + 2
        let p = Self.cell(at: a), q = Self.cell(at: b)
        let x0 = max(Int(min(p.x, q.x)) - reach, 0), x1 = min(Int(max(p.x, q.x)) + reach, w - 1)
        let y0 = max(Int(min(p.y, q.y)) - reach, 0), y1 = min(Int(max(p.y, q.y)) + reach, h - 1)
        guard x0 <= x1, y0 <= y1 else { return 0 }
        idle = 0
        var fallen: Float = 0
        for y in y0...y1 {
            for x in x0...x1 {
                let c = Self.point(x, y), t = min(max(dot(c - a, d) / max(dot(d, d), 1e-8), 0), 1)
                let i = y * w + x, far = distance(c, a + d * t) / radius
                guard far < 1, thickness[i] > 0 else { continue }
                // Ortası tam açılır, kənarda pah qalır.
                let left = thickness[i] * max(0, (far - 0.72) / 0.28)
                fallen += thickness[i] - left
                thickness[i] = left < 0.003 ? 0 : left
                isDirty = true
            }
        }
        return fallen
    }

    mutating func update(dt: Float) {
        idle += dt
        guard idle > Self.rest else { return }
        for i in thickness.indices where thickness[i] < full[i] {
            thickness[i] = min(thickness[i] + dt * 0.004, full[i])
            isDirty = true
        }
    }

    mutating func takeDirty() -> Bool {
        defer { isDirty = false }
        return isDirty
    }

    /// Yazının açılan payı, 0...1.
    var cleared: Float { Float(thickness.count { $0 < 0.01 }) / Float(thickness.count) }
}

/// Gecədən əvvəl kameranın xəritə üzərindən keçməsi.
enum MapTour {
    /// `t` 0...1.
    static func pose(_ t: Float, layout: StreetLayout) -> ViewPose {
        let s = t * t * (3 - 2 * t)
        let eye = simd_mix(SIMD3<Float>(1.6, 10.5, 15.5), SIMD3<Float>(-1.2, 8.2, 12.5), SIMD3(repeating: s))
        let target = simd_mix(SIMD3<Float>(0, 0, 1.5), SIMD3<Float>(0, 0.4, -3.5), SIMD3(repeating: s))
        return ViewPose(eye: eye, forward: normalize(target - eye), fovDegrees: 62)
    }

    /// Tanıtımın son hissəsində kamera oyunçunun gözünə enir: 0 xəritə, 1 oyun.
    static func landing(_ t: Float) -> Float {
        let k = min(max((t - 0.68) / 0.32, 0), 1)
        return k * k * (3 - 2 * k)
    }
}
