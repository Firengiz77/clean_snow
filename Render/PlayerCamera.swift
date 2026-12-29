import Foundation
import simd

/// Kameranın bir andakı vəziyyəti.
struct ViewPose {
    var eye: SIMD3<Float>
    var forward: SIMD3<Float>
    var fovDegrees: Float

    static func mix(_ a: ViewPose, _ b: ViewPose, _ t: Float) -> ViewPose {
        ViewPose(eye: simd_mix(a.eye, b.eye, SIMD3(repeating: t)),
                 forward: normalize(simd_mix(a.forward, b.forward, SIMD3(repeating: t))),
                 fovDegrees: a.fovDegrees + (b.fovDegrees - a.fovDegrees) * t)
    }

    /// Ekran nöqtəsindən (NDC) çıxan şüa.
    func ray(ndc: SIMD2<Float>, aspect: Float) -> SIMD3<Float> {
        let right = normalize(cross(forward, [0, 1, 0])), up = cross(right, forward)
        let t = tan(fovDegrees * .pi / 360)
        return normalize(forward + right * (ndc.x * t * aspect) + up * (ndc.y * t))
    }

    /// Gözdən: boy 1,65 m, baxış kürəyin qabağına düşür.
    static func eyes(body: SIMD2<Float>, heading: SIMD2<Float>, bob: Float) -> ViewPose {
        let pitch: Float = 31 * .pi / 180
        return ViewPose(eye: [body.x, 1.65 + bob, body.y],
                        forward: [heading.x * cos(pitch), -sin(pitch), heading.y * cos(pitch)],
                        fovDegrees: 78)
    }
}

/// Şüa maşının qutusuna dəyirsə, məsafəni qaytarır.
func rayHit(origin: SIMD3<Float>, direction: SIMD3<Float>, box: GroundRect, height: Float) -> Float? {
    let low = SIMD3<Float>(box.minX, 0, box.minZ), high = SIMD3<Float>(box.maxX, height, box.maxZ)
    let a = (low - origin) / direction, b = (high - origin) / direction
    let near = simd_min(a, b).max(), far = simd_max(a, b).min()
    return near <= far && far > 0 ? max(near, 0) : nil
}
