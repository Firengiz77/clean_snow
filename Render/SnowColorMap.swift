import Metal
import RealityKit

/// Qalınlığı düz səthdə rənglə göstərir. Rənglər CPU-da hesablanır, Metal ilə teksturaya köçürülür.
@MainActor
final class SnowColorMap {
    let texture: TextureResource
    private let lowLevel: LowLevelTexture
    private let queue: MTLCommandQueue
    private let buffers: [MTLBuffer]
    private var next = 0
    private var pixels: [SIMD4<UInt8>]
    private let ground: [SIMD3<Float>]
    /// Qar tökülən yerlər yaşıla çalır ki, oyunçu hara itələyəcəyini görsün.
    private let isDump: [Bool]
    private let columns: Int
    private let rows: Int

    init?(grid: SnowGrid, layout: StreetLayout) {
        columns = grid.columns
        rows = grid.rows
        let length = columns * rows * 4
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let low = try? LowLevelTexture(descriptor: .init(
                  pixelFormat: .rgba8Unorm_srgb, width: grid.columns, height: grid.rows, textureUsage: [.shaderRead])),
              let texture = try? TextureResource(from: low) else { return nil }
        self.queue = queue
        lowLevel = low
        self.texture = texture
        // GPU əvvəlki kadrı oxuyarkən üstünə yazmamaq üçün üç bufer növbə ilə işlənir.
        buffers = (0..<3).compactMap { _ in device.makeBuffer(length: length, options: .storageModeShared) }
        guard buffers.count == 3 else { return nil }

        var ground: [SIMD3<Float>] = []
        ground.reserveCapacity(columns * rows)
        for y in 0..<rows {
            for x in 0..<columns {
                let p = grid.center(x, y)
                if layout.road.contains(p) { ground.append([38, 40, 46]) }
                else if layout.sidewalk.contains(p) { ground.append([84, 86, 94]) }
                else if layout.dumps.contains(where: { $0.contains(p) }) { ground.append([28, 66, 62]) }
                else { ground.append([48, 52, 60]) }
            }
        }
        self.ground = ground
        pixels = Array(repeating: .zero, count: columns * rows)
        isDump = (0..<(columns * rows)).map { i in
            layout.dumps.contains { $0.contains(grid.center(i % grid.columns, i / grid.columns)) }
        }
        update(from: grid, rect: CellRect(minX: 0, maxX: columns - 1, minY: 0, maxY: rows - 1))
    }

    /// Rəng yalnız dəyişən hissədə yenidən hesablanır.
    func update(from grid: SnowGrid, rect: CellRect) {
        guard let r = grid.clamped(rect) else { return }
        let buffer = buffers[next]
        next = (next + 1) % buffers.count
        for y in r.minY...r.maxY {
            for i in (y * columns + r.minX)...(y * columns + r.maxX) {
                var c = Self.color(thickness: grid.thickness[i], kind: grid.disturbed[i] ? .fresh : grid.kind[i], ground: ground[i])
                if isDump[i] { c *= [0.80, 1.0, 0.90] }
                pixels[i] = SIMD4<UInt8>(UInt8(c.x), UInt8(c.y), UInt8(c.z), 255)
            }
        }
        pixels.withUnsafeBytes { buffer.contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }
        guard let commands = queue.makeCommandBuffer() else { return }
        let target = lowLevel.replace(using: commands)
        if let blit = commands.makeBlitCommandEncoder() {
            blit.copy(from: buffer, sourceOffset: 0, sourceBytesPerRow: columns * 4, sourceBytesPerImage: columns * rows * 4,
                      sourceSize: MTLSize(width: columns, height: rows, depth: 1),
                      to: target, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin())
            blit.endEncoding()
        }
        commands.commit()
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
