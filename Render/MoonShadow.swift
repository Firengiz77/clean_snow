import simd

/// Ay kölgəsinin örtdüyü sahə. Xəritə kiçik sahəyə düşür ki, kürəyin ətrafı kəskin olsun.
enum MoonShadow {
    /// Aya tərəf istiqamət: maşınların kölgəsi yola, kürəyinki oyunçuya tərəf düşür.
    static let toMoon = normalize(SIMD3<Float>(0.55, 1, -0.5))
    static let depth: Float = 60
    /// Kölgə görünsün deyə səhnənin işığı mühitdən aya keçir, ümumi parlaqlıq təxminən qalır.
    static let moonIntensity: Float = 3500
    /// VISUAL_STEP 8: səhər göyü açılanda ayın qalan işığı.
    static let dawnIntensity: Float = 1300
    static let ambientExponent: Float = -1.3

    struct Area: Equatable {
        var origin: SIMD3<Float>
        /// Sahənin tərəfi, metr.
        var size: Float
    }

    static func area(for pose: ViewPose) -> Area {
        // Gözün hündürlüyünə görə: gözdən yaxın sahə, yuxarıdan bütün küçə. Pillələrlə dəyişir ki, hər kadrda titrəməsin.
        let size: Float = pose.eye.y < 2.5 ? 16 : 30
        let ahead = normalize(SIMD2(pose.forward.x, pose.forward.z) + SIMD2(0, -1e-4))
        let ground = pose.eye.y < 2.5
            ? SIMD2(pose.eye.x, pose.eye.z) + ahead * size * 0.42
            : SIMD2(pose.eye.x, pose.eye.z) + ahead * pose.eye.y * length(SIMD2(pose.forward.x, pose.forward.z)) / max(-pose.forward.y, 0.1)
        return Area(origin: snapped([ground.x, 0, ground.y], step: size / 128) + toMoon * depth / 2, size: size)
    }

    /// İşığın öz oxları üzrə xəritənin tam piksellərinə yuvarlaqlaşdırır: kamera hərəkət edəndə kölgənin kənarı qaynamır.
    static func snapped(_ p: SIMD3<Float>, step: Float) -> SIMD3<Float> {
        let (right, up) = axes
        return right * (dot(p, right) / step).rounded() * step + up * (dot(p, up) / step).rounded() * step
            + toMoon * dot(p, toMoon)
    }

    static var axes: (right: SIMD3<Float>, up: SIMD3<Float>) {
        let right = normalize(cross([0, 1, 0], toMoon))
        return (right, cross(toMoon, right))
    }
}
