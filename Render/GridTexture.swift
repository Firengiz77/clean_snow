import Metal
import RealityKit

/// Qar şəbəkəsinin hər xanasına bir piksel düşən tekstura. CPU-da doldurulur, Metal ilə köçürülür.
@MainActor
final class GridTexture {
    let texture: TextureResource
    var pixels: [SIMD4<UInt8>]
    private let lowLevel: LowLevelTexture
    private let queue: MTLCommandQueue
    private let buffers: [MTLBuffer]
    private var next = 0
    private let columns: Int
    private let rows: Int

    init?(columns: Int, rows: Int, format: MTLPixelFormat, queue: MTLCommandQueue) {
        self.columns = columns
        self.rows = rows
        self.queue = queue
        guard let low = try? LowLevelTexture(descriptor: .init(pixelFormat: format, width: columns, height: rows, textureUsage: [.shaderRead])),
              let texture = try? TextureResource(from: low) else { return nil }
        lowLevel = low
        self.texture = texture
        pixels = Array(repeating: .zero, count: columns * rows)
        // GPU əvvəlki kadrı oxuyarkən üstünə yazmamaq üçün üç bufer növbə ilə işlənir.
        buffers = (0..<3).compactMap { _ in queue.device.makeBuffer(length: columns * rows * 4, options: .storageModeShared) }
        guard buffers.count == 3 else { return nil }
    }

    func upload() {
        let buffer = buffers[next]
        next = (next + 1) % buffers.count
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
}
