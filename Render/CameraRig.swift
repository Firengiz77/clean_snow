import Foundation
import simd

/// Yuxarıdan maili baxan sabit kamera. Bütün küçə istənilən iPhone ekranına sığana qədər geri çəkilir.
struct CameraRig {
    static let fovDegrees: Float = 32
    static let pitchDegrees: Float = 62
    /// Yuxarıda saat və faiz üçün boş yer (NDC).
    static let topLimit: Float = 0.80
    static let sideLimit: Float = 0.99

    private(set) var eye: SIMD3<Float> = .zero
    private(set) var target: SIMD3<Float> = .zero
    let aspect: Float

    private var tanHalf: Float { tan(Self.fovDegrees * .pi / 360) }
    private var forward: SIMD3<Float> { normalize(target - eye) }
    private let right = SIMD3<Float>(1, 0, 0)
    private var up: SIMD3<Float> { cross(right, forward) }

    init(aspect: Float, bounds: GroundRect) {
        self.aspect = max(aspect, 0.1)
        let pitch = Self.pitchDegrees * .pi / 180
        let back = SIMD3<Float>(0, sin(pitch), cos(pitch))
        let corners = [bounds.minX, bounds.maxX].flatMap { x in
            [bounds.minZ, bounds.maxZ].map { SIMD3<Float>(x, 0, $0) }
        }
        var distance: Float = 15
        while distance < 200 {
            // Küçə şaquli olaraq -0.97...topLimit arasında ortalanır.
            for shift in stride(from: Float(-8), through: 8, by: 0.25) {
                target = [bounds.center.x, 0, bounds.center.y + shift]
                eye = target + back * distance
                let fits = corners.allSatisfy {
                    let p = project($0)
                    return abs(p.x) <= Self.sideLimit && p.y <= Self.topLimit && p.y >= -0.97
                }
                if fits { return }
            }
            distance += 0.5
        }
    }

    func project(_ p: SIMD3<Float>) -> SIMD2<Float> {
        let v = p - eye
        let depth = dot(v, forward)
        return [dot(v, right) / (depth * tanHalf * aspect), dot(v, up) / (depth * tanHalf)]
    }

    /// Ekran nöqtəsinin (NDC) verilmiş hündürlükdəki üfüqi müstəvi ilə kəsişməsi.
    func ground(atNDC ndc: SIMD2<Float>, height: Float = 0) -> SIMD2<Float>? {
        let ray = forward + right * (ndc.x * tanHalf * aspect) + up * (ndc.y * tanHalf)
        guard ray.y < -1e-4 else { return nil }
        let hit = eye + ray * ((height - eye.y) / ray.y)
        return [hit.x, hit.z]
    }
}
