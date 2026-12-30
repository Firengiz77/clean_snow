import Foundation
import simd

/// Əyilən yol: nöqtələrdən keçən hamar xətt və onun eni.
struct RoadBend: Sendable {
    let line: [SIMD2<Float>]
    let width: Float

    init(points: [SIMD2<Float>], width: Float) {
        self.width = width
        // Catmull-Rom: künclər yox, axan səki.
        var line: [SIMD2<Float>] = []
        for i in 0..<max(points.count - 1, 0) {
            let a = points[max(i - 1, 0)], b = points[i], c = points[i + 1], d = points[min(i + 2, points.count - 1)]
            for s in 0..<8 {
                let t = Float(s) / 8, t2 = t * t, t3 = t2 * t
                let p1 = b * 2 + (c - a) * t
                let p2 = (a * 2 - b * 5 + c * 4 - d) * t2
                line.append((p1 + p2 + (b * 3 - a - c * 3 + d) * t3) * 0.5)
            }
        }
        if let last = points.last { line.append(last) }
        self.line = line
    }

    /// Yolun oxundan məsafə, sağda müsbət, solda mənfi.
    func offset(_ p: SIMD2<Float>) -> Float {
        var best: Float = .infinity, side: Float = 1
        for (a, b) in zip(line, line.dropFirst()) {
            let d = b - a, t = min(max(dot(p - a, d) / max(dot(d, d), 1e-6), 0), 1), q = a + d * t
            let far = distance(p, q)
            if far < best { best = far; side = p.x >= q.x ? 1 : -1 }
        }
        return best * side
    }
}

/// Ellips formalı gölməçə.
struct Pond: Sendable {
    let center: SIMD2<Float>
    let radius: SIMD2<Float>

    func contains(_ p: SIMD2<Float>) -> Bool {
        let q = (p - center) / radius
        return dot(q, q) <= 1
    }

    /// Sahildən təxmini məsafə, metr: içəridə mənfi.
    func shore(_ p: SIMD2<Float>) -> Float { (length((p - center) / radius) - 1) * min(radius.x, radius.y) }
}

/// Tək əşya: toqquşması var, modeli `Resources/Models3D`-dədir.
struct Fixture: Sendable, Decodable {
    var model: String
    var area: GroundRect
    /// Dərəcə ilə, y oxu ətrafında.
    var turn: Float
    var height: Float
}

/// Binanın modeli: ön divarının ortası (x, z)-dədir, `turn` 0 olanda üzü +x-ə baxır.
struct Building: Sendable, Decodable {
    var model: String
    var x: Float
    var z: Float
    var turn: Float

    /// Modelin yerdə tutduğu sahə, metr: dərinlik və uzunluq.
    var footprint: GroundRect {
        let size: SIMD2<Float> = switch model {
        case "school", "hospital", "town_hall": [7.1, 12.2]
        case "fuel_shop": [4.5, 9.8]
        case "house_stone_a", "house_stone_b": [5, 9.8]
        case "chalet_a", "chalet_b": [4.7, 5.3]
        case "market_gate": [0.6, 7.6]
        case "peaks": [1, 1]
        default: [5.6, 9.8]
        }
        let a = turn * .pi / 180, back = SIMD2<Float>(-cos(a), sin(a))
        let c = SIMD2(x, z) + back * size.x / 2
        let half = abs(cos(a)) > 0.7 ? size / 2 : SIMD2(size.y, size.x) / 2
        return GroundRect(minX: c.x - half.x, maxX: c.x + half.x, minZ: c.y - half.y, maxZ: c.y + half.y)
    }

    /// Dam kənarının hündürlüyü; buz salxımı asılmayan binada nil.
    var eave: Float? {
        switch model {
        case "house_brick", "house_siding": 2.99
        case "house_plaster", "house_bakery": 3.29
        default: nil
        }
    }
}

struct StreetLamp: Sendable, Decodable, Equatable {
    var x: Float
    var z: Float
    /// Başı hansı tərəfə baxır, dərəcə: 180 -x, 0 +x.
    var turn: Float
    /// false: dirəksiz işıq, məsələn vitrin.
    var hasPost: Bool
    /// Dirəksiz işığın hündürlüyü, verilməyibsə 1,8 m.
    var y: Float?

    static let reach: Float = 1.1
    /// Bundan çox fənər dumanda hesablanmır.
    static let limit = 4

    var head: SIMD3<Float> {
        guard hasPost else { return [x, y ?? 1.8, z] }
        let a = turn * .pi / 180
        return [x + cos(a) * Self.reach, 3.8, z - sin(a) * Self.reach]
    }

    static let standard = [-10.5, -3.5, 3.5, 10.5].map { StreetLamp(x: 6.25, z: $0, turn: 180, hasPost: true) }
}

/// Xəritənin öz işığı.
struct MapLight: Sendable, Decodable, Equatable {
    /// Fənərin rəngi, 0...1.
    var lamp: SIMD3<Float> = [1, 0.78, 0.5]
    var lampPower: Float = 1
    var moon: SIMD3<Float> = [0.72, 0.82, 1]
    var moonPower: Float = 1
    /// Göyün işığına əlavə, 2-nin qüvvəti.
    var sky: Float = 0
}

/// `Resources/maps.json`-dakı bir xəritə. Düzbucaqlılar [minX, maxX, minZ, maxZ], nöqtələr [x, z], metr. `rinks` [x, z, eninə radius, uzununa radius].
struct StreetMap: Sendable, Decodable {
    struct Seat: Sendable, Decodable {
        var kind: PropKind
        var template: Int
        var area: GroundRect
    }

    var id: Street
    var name: String
    /// Bu xəritənin öz çətinliyi, gecədən əvvəl göstərilir.
    var challenge: String
    var layout: StreetLayout

    private enum Key: String, CodingKey {
        case id, name, challenge, road, bend, bendWidth, sidewalk, cars, walls, doors, dumps, tyres, ice, start, furniture, fixtures, walks, buildings, lamps, light, marks, cobble, stuck, rinks, slope, pull, shelters, covers, scenery, wooded
    }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = try c.decode(Street.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        challenge = try c.decode(String.self, forKey: .challenge)
        func rects(_ key: Key) throws -> [GroundRect] { try c.decodeIfPresent([GroundRect].self, forKey: key) ?? [] }
        layout = StreetLayout(
            bounds: StreetLayout.first.bounds,
            road: try c.decode(GroundRect.self, forKey: .road),
            sidewalk: try c.decode(GroundRect.self, forKey: .sidewalk),
            cars: try c.decode([SIMD2<Float>].self, forKey: .cars).map { StreetLayout.car(x: $0.x, z: $0.y) },
            houses: try rects(.walls), doors: try rects(.doors), dumps: try rects(.dumps),
            tyreTracks: try rects(.tyres), icePatches: try rects(.ice),
            shovelStart: try c.decode(SIMD2<Float>.self, forKey: .start),
            furniture: try (c.decodeIfPresent([Seat].self, forKey: .furniture) ?? []).map { ($0.kind, $0.template, $0.area) },
            walks: try c.decode([[SIMD2<Float>]].self, forKey: .walks).compactMap { w in w.count == 2 ? (from: w[0], to: w[1]) : nil })
        if let points = try c.decodeIfPresent([SIMD2<Float>].self, forKey: .bend) {
            layout.bend = RoadBend(points: points, width: try c.decode(Float.self, forKey: .bendWidth))
        }
        layout.fixtures = try c.decodeIfPresent([Fixture].self, forKey: .fixtures) ?? []
        layout.buildings = try c.decode([Building].self, forKey: .buildings)
        layout.lamps = try c.decode([StreetLamp].self, forKey: .lamps)
        layout.light = try c.decode(MapLight.self, forKey: .light)
        layout.marks = try rects(.marks)
        layout.isCobbled = try c.decodeIfPresent(Bool.self, forKey: .cobble) ?? false
        layout.stuck = try c.decodeIfPresent(Float.self, forKey: .stuck) ?? 0
        layout.rinks = (try c.decodeIfPresent([SIMD4<Float>].self, forKey: .rinks) ?? []).map { Pond(center: [$0.x, $0.y], radius: [$0.z, $0.w]) }
        layout.slope = try c.decodeIfPresent(Float.self, forKey: .slope) ?? 0
        layout.pull = try c.decodeIfPresent(Float.self, forKey: .pull) ?? 0
        layout.shelters = try rects(.shelters)
        layout.covers = try c.decodeIfPresent([Building].self, forKey: .covers) ?? []
        layout.isWooded = try c.decodeIfPresent(Bool.self, forKey: .wooded) ?? false
        layout.scenery = try c.decodeIfPresent([Building].self, forKey: .scenery)
    }

    static func load(from bundle: Bundle = .main) throws -> [StreetMap] {
        guard let url = bundle.url(forResource: "maps", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode([StreetMap].self, from: Data(contentsOf: url))
    }

    /// Bir dəfə oxunur.
    static let all: [Street: StreetMap] = {
        do {
            return Dictionary(uniqueKeysWithValues: try load().map { ($0.id, $0) })
        } catch {
            assertionFailure("maps.json oxunmadı: \(error)")
            return [:]
        }
    }()
}

extension GroundRect: Decodable {
    init(from decoder: any Decoder) throws {
        let n = try decoder.singleValueContainer().decode([Float].self)
        guard n.count == 4, n[0] < n[1], n[2] < n[3] else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Düzbucaqlı [minX, maxX, minZ, maxZ] olmalıdır"))
        }
        self.init(minX: n[0], maxX: n[1], minZ: n[2], maxZ: n[3])
    }
}

/// Kürəyin başlanğıcdan gedib çıxa bildiyi yerlər. İtmiş əşya yalnız burada gizlənir.
struct Reach {
    private let open: [Bool]
    private let grid: SnowGrid

    /// Tiyə divardan bu qədər aralı keçir, xana (~0,66 m).
    static let margin = 7

    init(grid: SnowGrid, from start: SIMD2<Float>) {
        self.grid = grid
        let w = grid.columns, h = grid.rows, r = Self.margin
        // Maneələr əvvəl eninə, sonra uzununa genişlənir. Küçənin kənarı da maneədir.
        func grown(_ mask: [Bool], count: Int, stride: Int, lines: Int, lineStride: Int) -> [Bool] {
            var out = mask
            for line in 0..<lines {
                var last = -1
                for i in 0..<count {
                    let k = line * lineStride + i * stride
                    if mask[k] { last = i }
                    if i - last <= r { out[k] = true }
                }
                last = count
                for i in Swift.stride(from: count - 1, through: 0, by: -1) {
                    let k = line * lineStride + i * stride
                    if mask[k] { last = i }
                    if last - i <= r { out[k] = true }
                }
            }
            return out
        }
        let wide = grown(grid.blocked, count: w, stride: 1, lines: h, lineStride: w)
        let shut = grown(wide, count: h, stride: w, lines: w, lineStride: 1)
        var open = [Bool](repeating: false, count: w * h)
        let c = grid.cell(at: start)
        if c.x >= 0, c.x < w, c.y >= 0, c.y < h, !shut[c.y * w + c.x] {
            var queue = [c.y * w + c.x]
            open[queue[0]] = true
            while let i = queue.popLast() {
                let x = i % w
                for (j, isInside) in [(i - 1, x > 0), (i + 1, x < w - 1), (i - w, i >= w), (i + w, i + w < w * h)] where isInside && !open[j] && !shut[j] {
                    open[j] = true
                    queue.append(j)
                }
            }
        }
        self.open = open
    }

    func contains(_ p: SIMD2<Float>) -> Bool { grid.freeIndex(at: p).map { open[$0] } ?? false }
}
