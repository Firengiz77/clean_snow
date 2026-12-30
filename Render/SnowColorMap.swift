import Metal
import RealityKit

/// Qarın vəziyyətini teksturalara yazır: hazır rəng və şeyder üçün xam məlumat.
@MainActor
final class SnowColorMap {
    /// Qalınlığı göstərən hazır rəng (VISUAL_STEP 0-4).
    var texture: TextureResource { colors.texture }
    /// R qalınlığın kökü (0...`fullThickness`, nazik qarda dəqiqlik çoxdur), G növ (təzə 0, bərk 0.5, buz 1), BA kürəyin istiqaməti.
    var state: TextureResource { states.texture }
    /// Qarın altındakı yerin rəngi, A qar tökülən yerdir. Dəyişmir.
    var ground: TextureResource { grounds.texture }

    static let fullThickness: Float = 0.8

    private let colors: GridTexture
    private let states: GridTexture
    private let grounds: GridTexture
    private let groundColor: [SIMD3<Float>]
    /// Qar tökülən yerlər yaşıla çalır ki, oyunçu hara itələyəcəyini görsün.
    private let isDump: [Bool]
    private let columns: Int

    init?(grid: SnowGrid, layout: StreetLayout) {
        let w = grid.columns, h = grid.rows
        guard let queue = MTLCreateSystemDefaultDevice()?.makeCommandQueue(),
              let colors = GridTexture(columns: w, rows: h, format: .rgba8Unorm_srgb, queue: queue),
              let states = GridTexture(columns: w, rows: h, format: .rgba8Unorm, queue: queue),
              let grounds = GridTexture(columns: w, rows: h, format: .rgba8Unorm_srgb, queue: queue) else { return nil }
        self.colors = colors
        self.states = states
        self.grounds = grounds
        columns = w
        let points = (0..<(w * h)).map { grid.center($0 % w, $0 / w) }
        let isDump = points.map { p in layout.dumps.contains { $0.contains(p) } }
        self.isDump = isDump
        groundColor = zip(points, isDump).map { p, dump in
            if layout.isSlick(p) { return [66, 128, 166] }
            if layout.isRoad(p) { return layout.marks.contains { $0.contains(p) } ? [196, 198, 200] : [38, 40, 46] }
            if layout.isSidewalk(p) { return [84, 86, 94] }
            return dump ? [28, 66, 62] : [48, 52, 60]
        }
        for (i, c) in groundColor.enumerated() {
            grounds.pixels[i] = SIMD4(UInt8(c.x), UInt8(c.y), UInt8(c.z), isDump[i] ? 255 : 0)
        }
        grounds.upload()
        update(from: grid, rect: CellRect(minX: 0, maxX: w - 1, minY: 0, maxY: h - 1))
    }

    /// Yalnız dəyişən hissə yenidən hesablanır.
    func update(from grid: SnowGrid, rect: CellRect) {
        guard let r = grid.clamped(rect) else { return }
        for y in r.minY...r.maxY {
            for i in (y * columns + r.minX)...(y * columns + r.maxX) {
                let kind = grid.surfaceKind(i)
                var c = Self.color(thickness: grid.thickness[i], kind: kind, ground: groundColor[i])
                if isDump[i] { c *= [0.80, 1.0, 0.90] }
                colors.pixels[i] = SIMD4<UInt8>(UInt8(c.x), UInt8(c.y), UInt8(c.z), 255)
                states.pixels[i] = Self.state(thickness: grid.thickness[i], kind: kind, trail: grid.trail[i])
            }
        }
        colors.upload()
        states.upload()
    }

    static func state(thickness h: Float, kind: SnowKind, trail: SIMD2<Float>) -> SIMD4<UInt8> {
        let direction = (trail * 0.5 + 0.5) * 255
        return SIMD4(UInt8((min(h / fullThickness, 1).squareRoot() * 255).rounded()), kind == .fresh ? 0 : kind == .hard ? 128 : 255,
                     UInt8(direction.x.rounded()), UInt8(direction.y.rounded()))
    }

    /// Nazik qar yeri göstərir, orta qar açıq mavi, hündür yığın ağ olur.
    static func color(thickness h: Float, kind: SnowKind, ground: SIMD3<Float>) -> SIMD3<Float> {
        let thin: SIMD3<Float> = switch kind {
        case .fresh: [128, 150, 186]
        case .hard: [108, 122, 146]
        case .ice: [92, 164, 204]
        }
        let cover = min(h / 0.06, 1)
        let height = min(max((h - 0.1) / 0.6, 0), 1).squareRoot()
        let snow = thin + (SIMD3<Float>(250, 252, 255) - thin) * height
        return ground + (snow - ground) * cover
    }
}
