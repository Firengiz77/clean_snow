import Foundation
import simd

enum PropKind: String, CaseIterable, Codable, Sendable {
    case tree, bush, fence, bin, bench, icicles

    var templates: Int {
        switch self {
        case .tree: 5
        case .bush, .fence, .icicles: 4
        case .bin, .bench: 3
        }
    }
}

struct PropPlacement: Sendable {
    let kind: PropKind
    /// Qəlibin nömrəsi (0-dan).
    let template: Int
    let position: SIMD3<Float>
    /// y oxu ətrafında dönüş, radian.
    let yaw: Float
    let scale: SIMD3<Float>
    /// Yamacda ağac və hasar şaquli qalır, yer isə maildir: x oxu ətrafında dönüş, radian.
    var lean: Float = 0

    var ground: SIMD2<Float> { [position.x, position.z] }

    var matrix: simd_float4x4 {
        let turn = simd_float4x4(simd_quatf(angle: -lean, axis: [1, 0, 0]) * simd_quatf(angle: yaw, axis: [0, 1, 0]))
        var m = turn * simd_float4x4(diagonal: SIMD4(scale, 1))
        m.columns.3 = SIMD4(position, 1)
        return m
    }
}

/// Küçəni dolduran əşyalar. Kürünən sahəyə yalnız `StreetLayout.furniture` girir, qalanı kənardadır.
enum PropPlan {
    static func make(layout: StreetLayout, seed: UInt64 = 2026) -> [PropPlacement] {
        var random = SeededRandom(seed: seed)
        var all: [PropPlacement] = []
        let b = layout.bounds

        func number(_ range: ClosedRange<Float>) -> Float { .random(in: range, using: &random) }
        // Kürünən sahədən kənarda qar səthi 8 sm hündürdür.
        func add(_ kind: PropKind, _ x: Float, _ z: Float, y: Float = 0.07, yaw: Float? = nil, size: ClosedRange<Float> = 0.85...1.15, stretch: Float = 1) {
            let s = number(size)
            all.append(PropPlacement(kind: kind, template: Int.random(in: 0..<kind.templates, using: &random),
                                     position: [x, y, z], yaw: yaw ?? number(0...(2 * .pi)),
                                     scale: [s * stretch, s * number(0.92...1.08), s]))
        }

        // Ön plan: evlərin divarına söykənən skamya və qablar (toqquşması var).
        for item in layout.furniture {
            let c = item.area.center
            all.append(PropPlacement(kind: item.kind, template: item.template, position: [c.x, 0, c.y],
                                     yaw: item.kind == .bench ? .pi / 2 : -.pi / 2, scale: [1, 1, 1]))
        }

        // Orta plan: qar yerinin arxasında hasar, qapıların qabağında boşluq.
        let line = b.maxX + 0.8
        for z in stride(from: b.minZ - 5, through: b.maxZ + 5, by: 2) where !Self.gates.contains(where: { abs($0 - z) < 1.1 }) {
            add(.fence, line + number(-0.03...0.03), z, yaw: .pi / 2 + number(-0.025...0.025), size: 0.99...1.01)
        }
        // Həyətin arxası.
        for yard in layout.dumps where yard.center.x < b.center.x {
            let count = max(Int((yard.size.y / 1.67).rounded()), 1)
            for i in 0..<count {
                let z = yard.minZ + yard.size.y * (Float(i) + 0.5) / Float(count)
                add(.fence, b.minX - 0.35, z, yaw: -.pi / 2 + number(-0.02...0.02), size: 0.99...1.01, stretch: yard.size.y / Float(count) / 2)
            }
        }
        // Hasarın arxasında kol və kiçik ağaclar.
        var z = b.minZ - 5
        while z < b.maxZ + 5 {
            if !Self.gates.contains(where: { abs($0 - z) < 1.3 }) {
                add(.bush, line + number(0.7...1.4), z, size: 0.7...1.2)
            }
            z += number(1.1...2.6)
        }
        for z: Float in [-11.3, -0.4, 10.7] { add(.tree, b.maxX + 3.6, z + number(-0.2...0.2), size: 0.75...0.95) }
        for z: Float in [-13.6, -3.4, 7.6] { add(.bin, line + number(0.55...0.65), z, yaw: -.pi / 2 + number(-0.4...0.4), size: 0.95...1.05) }

        // Küçənin iki ucu: ortası açıq qalır, yanları dolur.
        for end: Float in [-1, 1] {
            let edge = end > 0 ? b.maxZ : -b.minZ
            for side: Float in [-1, 1] {
                for step in 0..<3 {
                    add(.tree, side * number(4.3...5.9) - 0.3, end * (edge + 2 + Float(step) * 1.9 + number(-0.4...0.4)), size: 0.7...1.05)
                    add(.bush, side * number(2.7...4.2), end * (edge + 1.4 + Float(step) * 2 + number(-0.5...0.5)), size: 0.6...1.1)
                }
                add(.bench, side * 2.5 + 0.4, end * (edge + 7.1), yaw: end > 0 ? .pi : 0, size: 0.97...1.03)
                add(.bin, side * 3.9 + 0.4, end * (edge + 7.2), yaw: end > 0 ? .pi : 0, size: 0.95...1.05)
            }
            for x in stride(from: Float(-7), through: 7, by: 2) where abs(x) > 1.2 {
                add(.fence, x, end * (edge + 7.9), yaw: number(-0.02...0.02), size: 0.99...1.01)
            }
        }

        // Arxa plan: damların üstündən görünən hündür ağaclar.
        for side: Float in [-1, 1] {
            z = -26
            while z < 26 {
                let near = side > 0 ? b.maxX + 11 : -b.minX + 6.5
                add(.tree, side * (near + number(0...6)), z, size: 1.2...1.9)
                z += number(1.6...3.2)
            }
        }
        for end: Float in [-1, 1] {
            var x: Float = -20
            while x < 20 {
                add(.tree, x, end * (b.maxZ + 17 + number(0...5)), size: 1.2...1.9)
                x += number(1.8...3.4)
            }
        }
        // Ev olmayan tərəflərdə meşə.
        if layout.isWooded {
            for side: Float in [-1, 1] {
                for _ in 0..<26 { add(.tree, side * number(8.6...16), number(-24...20), size: 0.9...1.7) }
                for _ in 0..<14 { add(.bush, side * number(7.6...12), number(-18...16), size: 0.7...1.3) }
            }
            for _ in 0..<16 { add(.tree, number(-9...9), -number(20.5...30), size: 1...1.8) }
        }
        // Həyətdən görünən ağaclar.
        add(.tree, b.minX - 2.2, -0.9, size: 0.8...1)
        add(.tree, b.minX - 4.0, 1.0, size: 1...1.2)
        add(.bush, b.minX - 1.2, 1.3)

        // Xəritənin öz binası, fənəri və ya əşyası duran yerdə heç nə bitmir.
        if !layout.buildings.isEmpty {
            let taken = (layout.buildings + (layout.scenery ?? [])).map(\.footprint) + layout.fixtures.map(\.area)
                + layout.lamps.map { GroundRect(minX: $0.x, maxX: $0.x, minZ: $0.z, maxZ: $0.z) }
            let seats = layout.furniture.count
            all = all.enumerated().filter { i, prop in i < seats || !taken.contains { $0.expanded(by: prop.kind == .fence ? 0.1 : 0.45).contains(prop.ground) } }.map(\.element)
        }

        // Buz salxımları: dam kənarları boyunca, aralıq və uzunluq fərqlidir.
        func eave(x: Float, y: Float, from: Float, to: Float) {
            var z = from + 0.6
            while z < to - 0.5 {
                let s = number(0.7...1.35)
                all.append(PropPlacement(kind: .icicles, template: Int.random(in: 0..<4, using: &random), position: [x, y, z],
                                         yaw: .pi / 2, scale: [number(0.8...1.1), s, 1]))
                z += number(0.8...1.9)
            }
        }
        for house in layout.placedBuildings where house.turn == 0 || house.turn == 180 {
            if let y = house.eave { eave(x: house.x + (house.turn == 0 ? 0.27 : -0.27), y: y, from: house.z - 4.75, to: house.z + 4.75) }
        }
        for (center, height) in layout.scenery == nil ? Self.farHouses : [] { eave(x: b.maxX + 3.2 - 0.27, y: height - 0.21, from: center - 4.7, to: center + 4.7) }
        if layout.slope != 0 { for i in all.indices { all[i].lean = layout.slope * .pi / 180 } }
        return all
    }

    /// Sağ tərəfdəki evlərin mərkəzi və divar hündürlüyü.
    static let farHouses: [(Float, Float)] = [(-16.8, 3.5), (-5.8, 3.2), (5.2, 3.2), (16.2, 3.5)]
    /// O evlərin qapıları.
    static let gates: [Float] = [-15.3, -5.55, 4.95, 17.7]
}
