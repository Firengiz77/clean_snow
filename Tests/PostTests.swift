import Metal
import RealityKit
import Testing
import simd
@testable import SehereQeder

/// VISUAL_STEP 11: effektlər kiçik süni kadrda, həqiqi şeyderlərlə yoxlanır.
@MainActor
struct PostTests {
    private let width = 128, height = 256

    /// Fon rəngi və ortada 16 x 16 piksellik ləkə. Nəticə RGB baytlarıdır.
    private func render(back: SIMD3<UInt8>, spot: SIMD3<UInt8>, items: [SIMD4<Float>] = [], step: Int = 11) throws -> (Int, Int) -> SIMD3<Int> {
        let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
        let effects = try #require(PostEffects())
        func texture(_ format: MTLPixelFormat, _ usage: MTLTextureUsage, _ mode: MTLStorageMode) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: false)
            d.usage = usage
            d.storageMode = mode
            return try #require(device.makeTexture(descriptor: d))
        }
        let source = try texture(.bgra8Unorm_srgb, [.shaderRead, .renderTarget], .shared), target = try texture(.bgra8Unorm_srgb, [.shaderRead, .renderTarget], .shared)
        let depth = try texture(.depth32Float, [.shaderRead, .renderTarget], .private)
        var pixels = [SIMD4<UInt8>](repeating: .zero, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                let c = abs(x - width / 2) < 8 && abs(y - height / 2) < 8 ? spot : back
                pixels[y * width + x] = [c.z, c.y, c.x, 255]
            }
        }
        let all = MTLRegionMake2D(0, 0, width, height)
        source.replace(region: all, mipmapLevel: 0, withBytes: pixels, bytesPerRow: width * 4)
        let commands = try #require(queue.makeCommandBuffer())
        // Bütün kadr 2 metr uzaqdadır: tərs dərinlik, z = near / məsafə.
        let clear = MTLRenderPassDescriptor()
        clear.depthAttachment.texture = depth
        clear.depthAttachment.loadAction = .clear
        clear.depthAttachment.storeAction = .store
        clear.depthAttachment.clearDepth = 0.05
        commands.makeRenderCommandEncoder(descriptor: clear)?.endEncoding()
        let projection = simd_float4x4(columns: ([1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 0, -1], [0, 0, 0.1, 0]))
        effects.show(items: items)
        effects.apply(visualStep: step)
        effects.render(ARView.PostProcessContext(device, commands, source, depth, target, projection, 0))
        commands.commit()
        commands.waitUntilCompleted()
        #expect(commands.status == .completed)
        target.getBytes(&pixels, bytesPerRow: width * 4, from: all, mipmapLevel: 0)
        let w = width
        return { x, y in let c = pixels[y * w + x]; return [Int(c.z), Int(c.y), Int(c.x)] }
    }

    @Test func lampSpreadsLight() throws {
        let night: SIMD3<UInt8> = [30, 40, 60], out = try render(back: night, spot: [255, 255, 255])
        #expect(out(64, 128) == [255, 255, 255])
        #expect(out(78, 128).x > 45 && out(78, 128).x > out(100, 128).x)
        let window = try render(back: night, spot: [250, 200, 110])
        #expect(window(78, 128).x > 40)
    }

    /// Ən ağ qar belə işıq mənbəyi sayılmır və ekran dumanlanmır.
    @Test func whiteSnowDoesNotGlow() throws {
        let night: SIMD3<UInt8> = [30, 40, 60], out = try render(back: night, spot: [236, 240, 252])
        for x in stride(from: 4, to: 124, by: 5) where abs(x - 64) > 8 { #expect(out(x, 128) == [30, 40, 60]) }
        #expect(out(64, 128) == [236, 240, 252])
    }

    /// Eyni qırmızı yalnız tapılmış əşyanın yerində və dərinliyində parlayır, əlcəkdə yox.
    @Test func onlyFoundItemGlows() throws {
        let night: SIMD3<UInt8> = [30, 40, 60], red: SIMD3<UInt8> = [140, 40, 40]
        #expect(try render(back: night, spot: red)(76, 128).x == 30)
        #expect(try render(back: night, spot: red, items: [[0.5, 0.5, 0.1, 2]])(76, 128).x > 33)
        #expect(try render(back: night, spot: red, items: [[0.5, 0.5, 0.1, 4]])(76, 128).x == 30)
    }

    /// VISUAL_STEP 12: kölgə göyə, işıq narıncıya çalır, ağ ağ qalır, kənar ortadan bir az tünddür.
    @Test func gradeKeepsWhiteAndSplitsTone() throws {
        func mean(_ c: UInt8) throws -> (middle: SIMD3<Double>, corner: SIMD3<Double>) {
            let out = try render(back: SIMD3(repeating: c), spot: SIMD3(repeating: c), step: 12)
            func patch(_ x0: Int, _ y0: Int) -> SIMD3<Double> {
                var sum = SIMD3<Double>.zero
                for y in 0..<20 { for x in 0..<20 { sum += SIMD3<Double>(out(x0 + x, y0 + y)) } }
                return sum / 400
            }
            return (patch(54, 118), patch(0, 0))
        }
        let dark = try mean(50), bright = try mean(180), white = try mean(252)
        #expect(dark.middle.z > dark.middle.x + 4 && dark.middle.x < 50 && dark.middle.x > 20)
        #expect(bright.middle.x > bright.middle.z + 6 && bright.middle.x > 180)
        #expect(white.middle.min() > 246 && white.middle.max() - white.middle.min() < 3)
        #expect(bright.corner.y < bright.middle.y * 0.97 && bright.corner.y > bright.middle.y * 0.80)
    }

    @Test func markSitsOnItem() throws {
        let pose = ViewPose(eye: [0, 1, 0], forward: normalize([0, -1, -2]), fovDegrees: 78)
        let mark = try #require(PostEffects.marks([[0, 0, -2]], pose: pose, aspect: 0.46).first)
        #expect(abs(mark.x - 0.5) < 0.001 && abs(mark.y - 0.5) < 0.001 && abs(mark.w - Float(5).squareRoot()) < 0.001)
        #expect(PostEffects.marks([[0, 0, 3]], pose: pose, aspect: 0.46).isEmpty)
    }
}

