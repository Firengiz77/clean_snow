import Foundation
import Metal
import RealityKit

/// VISUAL_STEP 11 (bloom) və 12 (rəng ayarı): hazır kadrın üstündən keçən effektlər. Şeyderlər `Post.metal`-dadır.
/// RealityKit bunu öz render axınından çağıra bilər, ona görə dəyərlər kilidlə ötürülür.
final class PostEffects: @unchecked Sendable {
    /// Post.metal-dakı PostSettings ilə eyni düzülüş.
    struct Settings {
        var items: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>) = (.zero, .zero, .zero, .zero, .zero)
        var depthScale = SIMD2<Float>.zero
        var aspect: Float = 1
        var bloom: Float = 0
        var grade: Float = 0
        var seed: Float = 0
    }

    static let bloomStrength: Float = 1.1

    private let lock = NSLock()
    private var items: [SIMD4<Float>] = []
    private var isGraded = false
    private var hasBloom = true
    /// "Hərəkəti azalt": gren tərpənmir.
    private var isStill = false
    private let library: MTLLibrary
    private let pick, down, up: MTLComputePipelineState
    private var output: (format: MTLPixelFormat, state: MTLRenderPipelineState)?
    /// 1/4, 1/8, 1/16, 1/32 və geri qalxan 1/16, 1/8, 1/4.
    private var levels: [MTLTexture] = []

    init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let library = device.makeDefaultLibrary() else { return nil }
        func kernel(_ name: String) -> MTLComputePipelineState? {
            library.makeFunction(name: name).flatMap { try? device.makeComputePipelineState(function: $0) }
        }
        guard let pick = kernel("bloomPick"), let down = kernel("bloomDown"), let up = kernel("bloomUp") else { return nil }
        self.library = library
        self.pick = pick
        self.down = down
        self.up = up
    }

    /// Tapılmış əşyaların ekrandakı yeri: xy 0...1, z radius, w dərinlik.
    static func marks(_ points: [SIMD3<Float>], pose: ViewPose, aspect: Float) -> [SIMD4<Float>] {
        let right = normalize(cross(pose.forward, SIMD3<Float>(0, 1, 0))), up = cross(right, pose.forward)
        let scale = tan(pose.fovDegrees * .pi / 360)
        return points.compactMap { p in
            let v = p - pose.eye, depth = dot(v, pose.forward)
            guard depth > 0.2 else { return nil }
            let ndc = SIMD2(dot(v, right) / (depth * scale * aspect), dot(v, up) / (depth * scale))
            let radius = 0.42 / (depth * scale) / 2
            guard abs(ndc.x) < 1.3, abs(ndc.y) < 1.3 else { return nil }
            return [ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5, radius, depth]
        }
    }

    func show(items: [SIMD4<Float>]) { lock.withLock { self.items = items } }

    func apply(visualStep: Int, quality: GraphicsQuality = .high, isStill: Bool = false) {
        lock.withLock { (isGraded, hasBloom, self.isStill) = (visualStep >= 12, quality.hasBloom, isStill) }
    }

    func render(_ context: ARView.PostProcessContext) {
        let source = context.sourceColorTexture, target = context.targetColorTexture, commands = context.commandBuffer
        guard let output = output(for: target.pixelFormat, context.device) else { return copy(source, target, commands) }
        var settings = Settings()
        let (marks, isGraded, hasBloom, isStill) = lock.withLock { (items, isGraded, hasBloom, isStill) }
        withUnsafeMutableBytes(of: &settings.items) { raw in
            let slots = raw.bindMemory(to: SIMD4<Float>.self)
            for (i, mark) in marks.prefix(5).enumerated() { slots[i] = mark }
        }
        settings.depthScale = [context.projection.columns.2.z, context.projection.columns.3.z]
        settings.aspect = Float(source.width) / Float(source.height)
        settings.bloom = hasBloom ? Self.bloomStrength : 0
        settings.grade = isGraded ? 1 : 0
        // Gren saniyədə 24 dəfə dəyişir, film kimi.
        settings.seed = isStill ? 0.137 : Float((context.time * 24).rounded(.down).truncatingRemainder(dividingBy: 97)) * 0.137

        if hasBloom, !bloom(context, &settings) { return copy(source, target, commands) }

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let draw = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        draw.setRenderPipelineState(output)
        // Bloom sönülü olanda gücü sıfırdır, yerinə kadrın özü qoşulur.
        draw.setFragmentTextures([source, hasBloom ? levels[6] : source], range: 0..<2)
        draw.setFragmentBytes(&settings, length: MemoryLayout<Settings>.stride, index: 0)
        draw.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        draw.endEncoding()
    }

    private func bloom(_ context: ARView.PostProcessContext, _ settings: inout Settings) -> Bool {
        let source = context.sourceColorTexture
        guard prepare(source, context.device), let compute = context.commandBuffer.makeComputeCommandEncoder() else { return false }
        func run(_ state: MTLComputePipelineState, _ textures: [MTLTexture]) {
            guard let out = textures.last else { return }
            compute.setComputePipelineState(state)
            compute.setTextures(textures, range: 0..<textures.count)
            compute.setBytes(&settings, length: MemoryLayout<Settings>.stride, index: 0)
            compute.dispatchThreadgroups(MTLSize(width: (out.width + 7) / 8, height: (out.height + 7) / 8, depth: 1),
                                         threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
        }
        run(pick, [source, context.sourceDepthTexture, levels[0]])
        run(down, [levels[0], levels[1]])
        run(down, [levels[1], levels[2]])
        run(down, [levels[2], levels[3]])
        run(up, [levels[3], levels[2], levels[4]])
        run(up, [levels[4], levels[1], levels[5]])
        run(up, [levels[5], levels[0], levels[6]])
        compute.endEncoding()
        return true
    }

    private func copy(_ source: MTLTexture, _ target: MTLTexture, _ commands: MTLCommandBuffer) {
        guard let blit = commands.makeBlitCommandEncoder() else { return }
        blit.copy(from: source, to: target)
        blit.endEncoding()
    }

    private func output(for format: MTLPixelFormat, _ device: MTLDevice) -> MTLRenderPipelineState? {
        if let output, output.format == format { return output.state }
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = library.makeFunction(name: "postVertex")
        d.fragmentFunction = library.makeFunction(name: "postFragment")
        d.colorAttachments[0].pixelFormat = format
        guard let state = try? device.makeRenderPipelineState(descriptor: d) else { return nil }
        output = (format, state)
        return state
    }

    private func prepare(_ source: MTLTexture, _ device: MTLDevice) -> Bool {
        if let first = levels.first, first.width == source.width / 4, first.height == source.height / 4 { return true }
        levels = [4, 8, 16, 32, 16, 8, 4].compactMap { n in
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: max(source.width / n, 1), height: max(source.height / n, 1), mipmapped: false)
            d.usage = [.shaderRead, .shaderWrite]
            d.storageMode = .private
            return device.makeTexture(descriptor: d)
        }
        return levels.count == 7
    }
}
