import simd

/// VISUAL_STEP 7: tərpənməyən əşyaların yerə saldığı yumşaq kölgə (ambient occlusion). Bir dəfə hesablanır, RealityKit-dən asılı deyil.
/// Hər xanada göyün görünən hissəsi saxlanır: 1 açıq yer, 0 tam örtülü.
struct GroundShade {
    /// Göyün bir hissəsini tutan qutu: `base` hündürlüyündən `top` hündürlüyünə qədər.
    struct Occluder {
        var area: GroundRect
        var base: Float = 0
        var top: Float
    }

    /// Ölçüləri Ground.metal-da da eynidir: xana 0,125 m, mərkəz küçənin ortasındadır.
    static let cell: Float = 0.125
    static let columns = 224
    static let rows = 384
    /// Bundan uzaqdakı əşya yeri qaraltmır ki, açıq qar çirkli görünməsin.
    static let reach: Float = 2.2

    private(set) var open = [Float](repeating: 1, count: columns * rows)

    init(_ occluders: [Occluder]) {
        let turns = (0..<12).map { i -> SIMD2<Float> in
            let a = (Float(i) + 0.5) * .pi / 6
            return [cos(a), sin(a)]
        }
        for o in occluders {
            let near = o.area.expanded(by: Self.reach)
            let x0 = max(Int(near.minX / Self.cell) + Self.columns / 2, 0), x1 = min(Int(near.maxX / Self.cell) + Self.columns / 2, Self.columns - 1)
            let y0 = max(Int(near.minZ / Self.cell) + Self.rows / 2, 0), y1 = min(Int(near.maxZ / Self.cell) + Self.rows / 2, Self.rows - 1)
            guard x0 <= x1, y0 <= y1 else { continue }
            for y in y0...y1 {
                for x in x0...x1 {
                    let hidden = Self.hidden(by: o, from: Self.center(x, y), turns)
                    if hidden > 0 { open[y * Self.columns + x] *= 1 - hidden }
                }
            }
        }
    }

    static func center(_ x: Int, _ y: Int) -> SIMD2<Float> {
        [(Float(x - columns / 2) + 0.5) * cell, (Float(y - rows / 2) + 0.5) * cell]
    }

    subscript(p: SIMD2<Float>) -> Float {
        let x = Int((p.x / Self.cell).rounded(.down)) + Self.columns / 2, y = Int((p.y / Self.cell).rounded(.down)) + Self.rows / 2
        guard (0..<Self.columns).contains(x), (0..<Self.rows).contains(y) else { return 1 }
        return open[y * Self.columns + x]
    }

    /// Yerdəki nöqtədən hər tərəfə şüa: qutunun tutduğu bucaq kosinus çəkisi ilə toplanır.
    private static func hidden(by o: Occluder, from p: SIMD2<Float>, _ turns: [SIMD2<Float>]) -> Float {
        var sum: Float = 0
        for d in turns {
            let ax = (o.area.minX - p.x) / d.x, bx = (o.area.maxX - p.x) / d.x
            let az = (o.area.minZ - p.y) / d.y, bz = (o.area.maxZ - p.y) / d.y
            let enter = max(min(ax, bx), min(az, bz), 0), leave = min(max(ax, bx), max(az, bz))
            guard leave > enter, enter < reach else { continue }
            let high = o.top * o.top / (o.top * o.top + enter * enter), low = o.base * o.base / (o.base * o.base + leave * leave)
            sum += max(high - low, 0) * (1 - enter / reach)
        }
        return sum / Float(turns.count)
    }
}

extension GroundShade {
    init(layout: StreetLayout, props: [PropPlacement], lamps: [SIMD2<Float>]) {
        func post(_ p: SIMD2<Float>, _ r: Float, base: Float = 0, top: Float) -> Occluder {
            Occluder(area: GroundRect(minX: p.x - r, maxX: p.x + r, minZ: p.y - r, maxZ: p.y + r), base: base, top: top)
        }
        var all = layout.houses.map { Occluder(area: $0, top: StreetLayout.houseHeight) }
        all += layout.fixtures.map { Occluder(area: $0.area, top: min($0.height, 1.5)) }
        for b in layout.scenery ?? [] where b.model != "peaks" { all.append(Occluder(area: b.footprint, top: 3)) }
        // Maşının altı: gövdə yerdən qalxıb, işıq kənardan bir az girir.
        all += layout.cars.map { Occluder(area: $0, base: 0.2, top: 0.95) }
        all += (layout.scenery == nil ? PropPlan.farHouses : []).map { z, height in
            Occluder(area: GroundRect(minX: layout.bounds.maxX + 3.2, maxX: layout.bounds.maxX + 8.4, minZ: z - 4.8, maxZ: z + 4.8), top: height)
        }
        all += lamps.map { post($0, 0.12, top: 1.2) }
        for prop in props {
            let p = prop.ground, s = prop.scale.x
            switch prop.kind {
            case .tree:
                all.append(post(p, 0.16 * s, top: 1.5))
                // Küknarın aşağı budaqları.
                if prop.template < 2 { all.append(post(p, 0.95 * s, base: 0.35, top: 1.6)) }
            case .bush: all.append(post(p, 0.4 * s, top: 0.6 * s))
            case .bin: all.append(post(p, 0.27, top: 0.95))
            case .bench, .fence:
                // Uzunluq modelin x oxu boyuncadır, dönüş həmişə düz bucağa yaxındır.
                let isBench = prop.kind == .bench, half: SIMD2<Float> = isBench ? [0.75, 0.25] : [1, 0.05]
                let size = abs(sin(prop.yaw)) > 0.7 ? SIMD2(half.y, half.x) : half
                all.append(Occluder(area: GroundRect(minX: p.x - size.x, maxX: p.x + size.x, minZ: p.y - size.y, maxZ: p.y + size.y),
                                    base: isBench ? 0.3 : 0, top: isBench ? 0.5 : 0.8))
            case .icicles: break
            }
        }
        self.init(all)
    }
}
