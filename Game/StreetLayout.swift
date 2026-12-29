import simd

/// Yer müstəvisində düzbucaqlı (metr). x sağa, z oyunçuya tərəf artır.
struct GroundRect: Equatable, Sendable {
    var minX, maxX, minZ, maxZ: Float

    var center: SIMD2<Float> { [(minX + maxX) / 2, (minZ + maxZ) / 2] }
    var size: SIMD2<Float> { [maxX - minX, maxZ - minZ] }
    var area: Float { size.x * size.y }

    func contains(_ p: SIMD2<Float>) -> Bool {
        p.x >= minX && p.x < maxX && p.y >= minZ && p.y < maxZ
    }

    func expanded(by d: Float) -> GroundRect {
        GroundRect(minX: minX - d, maxX: maxX + d, minZ: minZ - d, maxZ: maxZ + d)
    }
}

/// Küçənin planı: hər şeyin yeri bir yerdədir, həm məntiq, həm görüntü buradan oxuyur.
struct StreetLayout: Sendable {
    var bounds: GroundRect
    var road: GroundRect
    var sidewalk: GroundRect
    var cars: [GroundRect]
    var houses: [GroundRect]
    /// Qapıların qabağındakı, təmizlənməli olan sahələr.
    var doors: [GroundRect]
    /// Qar tökmək üçün ayrılmış yerlər.
    var dumps: [GroundRect]

    static let carHeight: Float = 1.35
    static let houseHeight: Float = 3.2

    static let first = StreetLayout(
        bounds: GroundRect(minX: -6, maxX: 6, minZ: -12, maxZ: 12),
        road: GroundRect(minX: -2.4, maxX: 3.6, minZ: -12, maxZ: 12),
        sidewalk: GroundRect(minX: -4.2, maxX: -2.4, minZ: -12, maxZ: 12),
        cars: [-7, 0, 7].map { GroundRect(minX: 1.6, maxX: 3.4, minZ: $0 - 2.1, maxZ: $0 + 2.1) },
        houses: [
            GroundRect(minX: -6, maxX: -4.2, minZ: -12, maxZ: -2.5),
            GroundRect(minX: -6, maxX: -4.2, minZ: 2.5, maxZ: 12),
        ],
        doors: [
            GroundRect(minX: -4.2, maxX: -2.4, minZ: -8, maxZ: -6),
            GroundRect(minX: -4.2, maxX: -2.4, minZ: 6, maxZ: 8),
        ],
        dumps: [
            GroundRect(minX: 4, maxX: 6, minZ: -12, maxZ: 12),
            GroundRect(minX: -6, maxX: -4.2, minZ: -2.5, maxZ: 2.5),
        ]
    )
}
