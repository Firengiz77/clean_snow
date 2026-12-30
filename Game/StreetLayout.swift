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
    /// Şaxtalı gecə: bütün yol bərkiyib.
    var isCrusted = false

    // Yalnız maps.json-dakı xəritələrdə.
    /// Verilibsə, yol `road` düzbucaqlısı deyil, bu əyridir.
    var bend: RoadBend?
    var fixtures: [Fixture] = []
    /// Boşdursa, evlərin modelləri `houses`-dan seçilir.
    var buildings: [Building] = []
    var lamps = StreetLamp.standard
    var light = MapLight()
    /// Asfaltdakı ağ xətlər.
    var marks: [GroundRect] = []

    func isRoad(_ p: SIMD2<Float>) -> Bool {
        guard road.contains(p), !dumps.contains(where: { $0.contains(p) }) else { return false }
        return bend.map { abs($0.offset(p)) <= $0.width / 2 } ?? true
    }

    /// Əyri yolun kənarındakı alçaq qar bəndi: yolun forması qar altında da seçilir.
    func bank(at p: SIMD2<Float>) -> Float {
        guard let bend else { return 0 }
        let d = abs(bend.offset(p)) - bend.width / 2
        guard d > 0, d < 0.7 else { return 0 }
        let s = sin(d / 0.7 * .pi)
        return 0.09 * s * s
    }

    /// Əyri yolda səki onun sol kənarı boyunca gedir.
    func isSidewalk(_ p: SIMD2<Float>) -> Bool {
        guard !isRoad(p), !dumps.contains(where: { $0.contains(p) }) else { return false }
        guard let bend else { return sidewalk.contains(p) }
        let d = bend.offset(p)
        return d < 0 && -d <= bend.width / 2 + 1.4
    }

    /// Binaların modelləri və yerləri.
    var placedBuildings: [Building] {
        guard buildings.isEmpty else { return buildings }
        return zip(houses, ["house_brick", "house_siding"]).map { Building(model: $1, x: $0.maxX, z: $0.center.y, turn: 0) }
    }

    /// Maşınların künclərinin yumruluğu: toqquşma modelin siluetinə uyğundur.
    static let carCorner: Float = 0.28

    /// Kürəyin və qarın girə bilmədiyi yer.
    func isBlocked(_ p: SIMD2<Float>) -> Bool {
        houses.contains { $0.contains(p) } || furniture.contains { $0.area.contains(p) } || fixtures.contains { $0.area.contains(p) } || cars.contains { car in
            guard car.contains(p) else { return false }
            let q = abs(p - car.center) - (car.size / 2 - Self.carCorner)
            if q.x <= 0 || q.y <= 0 || length(q) < Self.carCorner { return true }
            // Divara dirənən maşının küncündə kürək girməyən cib qalmır.
            return houses.contains { $0.expanded(by: 0.3).contains(p) }
        }
    }

    func snowKind(at p: SIMD2<Float>) -> SnowKind {
        if icePatches.contains(where: { $0.contains(p) }) { return .ice }
        if tyreTracks.contains(where: { $0.contains(p) }) || (isCrusted && isRoad(p)) { return .hard }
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

    static func car(x: Float, z: Float) -> GroundRect { GroundRect(minX: x - 0.9, maxX: x + 0.9, minZ: z - 2.1, maxZ: z + 2.1) }

    /// Dar döngə: evlər yaxındır, maşınlar iki tərəfdə növbə ilə durur, yol ilan kimi gedir.
    static let narrow = StreetLayout(
        bounds: first.bounds,
        road: GroundRect(minX: -1.6, maxX: 3.2, minZ: -12, maxZ: 12),
        sidewalk: GroundRect(minX: -3, maxX: -1.6, minZ: -12, maxZ: 12),
        cars: [car(x: 2.1, z: 9.8), car(x: -0.6, z: 3.2), car(x: 2.1, z: -5)],
        houses: [
            GroundRect(minX: -6, maxX: -3, minZ: -12, maxZ: -2.5),
            GroundRect(minX: -6, maxX: -3, minZ: 2.5, maxZ: 12),
        ],
        doors: [
            GroundRect(minX: -3, maxX: -1.6, minZ: -8, maxZ: -6),
            GroundRect(minX: -3, maxX: -1.6, minZ: 6, maxZ: 8),
        ],
        dumps: [
            GroundRect(minX: 3.8, maxX: 6, minZ: -12, maxZ: 12),
            GroundRect(minX: -6, maxX: -3, minZ: -2.5, maxZ: 2.5),
        ],
        tyreTracks: [
            GroundRect(minX: -1.0, maxX: -0.5, minZ: -12, maxZ: 12),
            GroundRect(minX: 0.5, maxX: 1.0, minZ: -12, maxZ: 12),
        ],
        icePatches: [
            GroundRect(minX: -2.9, maxX: -1.8, minZ: 6.2, maxZ: 7.6),
            GroundRect(minX: 0.6, maxX: 2.4, minZ: 0.4, maxZ: 2.2),
            GroundRect(minX: -1.2, maxX: 0.4, minZ: -9.6, maxZ: -7.8),
        ],
        shovelStart: [-0.4, 9.2],
        furniture: [
            (.bin, 1, GroundRect(minX: -3, maxX: -2.4, minZ: -11, maxZ: -10.4)),
            (.bench, 1, GroundRect(minX: -3, maxX: -2.4, minZ: 9.9, maxZ: 11.4)),
        ],
        walks: [
            (from: [-2.6, -7], to: [-0.4, 11.7]),
            (from: [-2.6, 7], to: [1.4, 1]),
            (from: [0.4, -11.7], to: [0.4, 11.7]),
        ]
    )

    /// Bazar küçəsi: beş maşın, ikisi yarı səkidə.
    static let market = StreetLayout(
        bounds: first.bounds,
        road: first.road,
        sidewalk: first.sidewalk,
        cars: [car(x: 2.5, z: -7), car(x: 2.5, z: 0), car(x: 2.5, z: 7), car(x: -2, z: -3.6), car(x: -2, z: 3.6)],
        houses: first.houses,
        doors: first.doors,
        dumps: first.dumps,
        tyreTracks: [
            GroundRect(minX: -0.75, maxX: -0.3, minZ: -12, maxZ: 12),
            GroundRect(minX: 0.7, maxX: 1.15, minZ: -12, maxZ: 12),
        ],
        icePatches: [
            GroundRect(minX: -4.0, maxX: -2.6, minZ: 6.2, maxZ: 7.8),
            GroundRect(minX: -2.0, maxX: -0.2, minZ: -9.8, maxZ: -7.6),
            GroundRect(minX: 0.2, maxX: 1.5, minZ: 2.6, maxZ: 4.4),
        ],
        shovelStart: [0.2, 9.4],
        furniture: [
            (.bin, 0, GroundRect(minX: -4.2, maxX: -3.5, minZ: -10.6, maxZ: -9.95)),
            (.bin, 1, GroundRect(minX: -4.2, maxX: -3.6, minZ: 8.9, maxZ: 9.5)),
            (.bench, 0, GroundRect(minX: -4.2, maxX: -3.6, minZ: 10, maxZ: 11.5)),
        ],
        walks: [
            (from: [-4, -7], to: [0.3, 11.7]),
            (from: [-4, 7], to: [0.3, -11.7]),
            (from: [0.3, -11.7], to: [0.3, 11.7]),
        ]
    )

    /// Son ev: bir ev, yanında geniş həyət. Ayaq izləri buradakı qapıda bitir.
    static let last = StreetLayout(
        bounds: first.bounds,
        road: first.road,
        sidewalk: first.sidewalk,
        cars: [car(x: 2.5, z: 5.5), car(x: 2.5, z: -3)],
        houses: [first.houses[0]],
        doors: [first.doors[0]],
        dumps: [first.dumps[0], GroundRect(minX: -6, maxX: -4.2, minZ: -2.5, maxZ: 12)],
        tyreTracks: first.tyreTracks,
        icePatches: [
            GroundRect(minX: -4.0, maxX: -2.8, minZ: -7.8, maxZ: -6.4),
            GroundRect(minX: -1.6, maxX: 0.8, minZ: 1.4, maxZ: 3.6),
            GroundRect(minX: 0.4, maxX: 2.6, minZ: -9.4, maxZ: -7.4),
        ],
        shovelStart: first.shovelStart,
        furniture: [
            (.bench, 2, GroundRect(minX: -4.2, maxX: -3.6, minZ: -4.85, maxZ: -3.35)),
            (.bin, 1, GroundRect(minX: -4.2, maxX: -3.6, minZ: -10.6, maxZ: -10)),
        ],
        walks: [
            (from: [-4, -7], to: [-0.4, 11.7]),
            (from: [0.6, -11.7], to: [1.2, 1.5]),
            (from: [0.6, -11.7], to: [1.2, 11.7]),
        ]
    )
}
