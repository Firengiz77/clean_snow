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

    /// Təkər izləri: tapdanmış, bərk qar.
    var tyreTracks: [GroundRect]
    /// Donmuş gölməçələr.
    var icePatches: [GroundRect]
    var shovelStart: SIMD2<Float>
    /// Səkidə, evlərin divarına söykənən əşyalar. Kürək və qar onlara girmir.
    var furniture: [(kind: PropKind, template: Int, area: GroundRect)]
    /// Səhər adamların haradan hara getdiyi.
    var walks: [(from: SIMD2<Float>, to: SIMD2<Float>)]

    /// Maşınların künclərinin yumruluğu: toqquşma modelin siluetinə uyğundur.
    static let carCorner: Float = 0.28

    /// Kürəyin və qarın girə bilmədiyi yer.
    func isBlocked(_ p: SIMD2<Float>) -> Bool {
        houses.contains { $0.contains(p) } || furniture.contains { $0.area.contains(p) } || cars.contains { car in
            guard car.contains(p) else { return false }
            let q = abs(p - car.center) - (car.size / 2 - Self.carCorner)
            return q.x <= 0 || q.y <= 0 || length(q) < Self.carCorner
        }
    }

    func snowKind(at p: SIMD2<Float>) -> SnowKind {
        if icePatches.contains(where: { $0.contains(p) }) { return .ice }
        if tyreTracks.contains(where: { $0.contains(p) }) { return .hard }
        return .fresh
    }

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
        ],
        tyreTracks: [
            GroundRect(minX: -1.7, maxX: -1.2, minZ: -12, maxZ: 12),
            GroundRect(minX: 0.1, maxX: 0.6, minZ: -12, maxZ: 12),
        ],
        icePatches: [
            GroundRect(minX: -4.0, maxX: -2.8, minZ: -7.8, maxZ: -6.4),
            GroundRect(minX: -4.0, maxX: -2.8, minZ: 6.2, maxZ: 7.6),
            GroundRect(minX: -1.0, maxX: 0.4, minZ: -3.6, maxZ: -1.8),
        ],
        shovelStart: [-0.4, 9],
        furniture: [
            (.bench, 0, GroundRect(minX: -4.2, maxX: -3.6, minZ: -4.85, maxZ: -3.35)),
            (.bin, 0, GroundRect(minX: -4.2, maxX: -3.5, minZ: -10.6, maxZ: -9.95)),
            (.bin, 1, GroundRect(minX: -4.2, maxX: -3.6, minZ: 4.2, maxZ: 4.8)),
            (.bin, 2, GroundRect(minX: -4.2, maxX: -3.6, minZ: 3.5, maxZ: 4.1)),
            (.bench, 1, GroundRect(minX: -4.2, maxX: -3.6, minZ: 9.65, maxZ: 11.15)),
        ],
        walks: [
            (from: [-4, -7], to: [-0.4, 11.7]),
            (from: [-4, 7], to: [1.2, 0]),
            (from: [0.6, -11.7], to: [1.2, 11.7]),
        ]
    )
}
