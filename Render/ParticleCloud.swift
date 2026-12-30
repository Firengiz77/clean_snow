import Metal
import RealityKit
import UIKit

/// VISUAL_STEP 10: bütün hissəciklər bir şəbəkədə, bir çəkilişdə. Hər hissəcik kameraya baxan dördbucaqdır.
@MainActor
final class ParticleCloud {
    private struct Vertex {
        var x, y, z: Float
        var u, v: Float
        var shape, seed: Float
        var r, g, b, a: Float
    }

    let entity: ModelEntity
    private let mesh: LowLevelMesh
    private(set) var spray = SnowSpray()
    private let fall = SnowFall()
    private var time: Float = 0
    private var nightID = -1
    private var share: Float = 1
    /// "Hərəkəti azalt": çovğunun ekranı süpürən pərdələri və uzanan izləri olmur, qar sakit yağır.
    private var isCalm: Bool { UIAccessibility.isReduceMotionEnabled }
    private static let capacity = SnowSpray.capacity + SnowFall.stormCount + gusts

    /// Çovğunda yerə yaxın sürünən qar pərdələri.
    private static let gusts = 48

    init?() {
        let n = Self.capacity
        var d = LowLevelMesh.Descriptor()
        d.vertexCapacity = n * 4
        d.indexCapacity = n * 6
        d.indexType = .uint32
        d.vertexAttributes = [
            .init(semantic: .position, format: .float3, offset: 0),
            .init(semantic: .uv0, format: .float2, offset: 12),
            .init(semantic: .uv1, format: .float2, offset: 20),
            .init(semantic: .color, format: .float4, offset: 28),
        ]
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: MemoryLayout<Vertex>.stride)]
        guard let mesh = try? LowLevelMesh(descriptor: d), let library = MTLCreateSystemDefaultDevice()?.makeDefaultLibrary(),
              var material = try? CustomMaterial(surfaceShader: .init(named: "particleSurface", in: library), lightingModel: .unlit) else { return nil }
        mesh.withUnsafeMutableIndices { raw in
            let out = raw.bindMemory(to: UInt32.self)
            for i in 0..<n {
                for (k, corner) in [0, 1, 2, 2, 1, 3].enumerated() { out[i * 6 + k] = UInt32(i * 4 + corner) }
            }
        }
        mesh.withUnsafeMutableBytes(bufferIndex: 0) { _ = $0.initializeMemory(as: UInt8.self, repeating: 0) }
        mesh.parts.replaceAll([LowLevelMesh.Part(indexCount: d.indexCapacity, topology: .triangle,
                                                 bounds: BoundingBox(min: [-40, -1, -40], max: [40, 20, 40]))])
        material.blending = .transparent(opacity: 1.0)
        material.faceCulling = .none
        material.writesDepth = false
        guard let resource = try? MeshResource(from: mesh) else { return nil }
        self.mesh = mesh
        entity = ModelEntity(mesh: resource, materials: [material])
        entity.components.set(DynamicLightShadowComponent(castsShadow: false))
    }

    func apply(_ quality: GraphicsQuality) {
        share = quality.particleShare
        spray.density = share
    }

    func update(from game: GameSession, pose: ViewPose, mouth: SIMD3<Float>, dt: Float) {
        guard entity.isEnabled else { return }
        if nightID != game.nightID { nightID = game.nightID; spray.clear() }
        if !game.isPaused {
            let grid = game.world.grid
            time += dt
            spray.update(dt: dt, on: grid)
            if game.phase == .playing { spray.dig(game.world.shovel, on: grid, dt: dt) }
            if let snow = game.world.thrown { spray.toss(snow, mouth: mouth, dt: dt) }
            for roof in game.roofs { spray.slide(roof, dt: dt) }
            for i in game.landedRoofs { spray.land(game.roofs[i], rules: game.rules) }
        }
        write(pose, shovel: game.world.shovel, dawn: game.dawn, layout: game.layout, wind: game.phase == .menu || game.phase == .intro ? 0 : isCalm ? min(game.plan.wind, 0.3) : game.plan.wind)
    }

    private func write(_ pose: ViewPose, shovel: Shovel, dawn: Float, layout: StreetLayout, wind: Float) {
        let heads = layout.lamps.prefix(StreetLamp.limit).map(\.head), glow = layout.light.lamp * [0.95, 0.795, 0.64]
        let right = normalize(cross(pose.forward, SIMD3<Float>(0, 1, 0))), up = cross(right, pose.forward)
        // Yuxarıdan baxışda bütün küçəyə, gözdən baxışda oyunçunun ətrafına yağır.
        let isHigh = pose.eye.y > 4, look = SIMD2(pose.forward.x, pose.forward.z)
        let center = SIMD2(pose.eye.x, pose.eye.z) + (isHigh ? look * (pose.eye.y / max(-pose.forward.y, 0.2)) : look * 4)
        let box: SIMD3<Float> = isHigh ? [14, 6, 26] : [13, 5, 13]
        // Uzaq dənə bir pikseldən kiçik olub sayrışmasın.
        let pixel = tan(pose.fovDegrees * .pi / 360) / 900

        mesh.withUnsafeMutableBytes(bufferIndex: 0) { raw in
            let out = raw.bindMemory(to: Vertex.self)
            var n = 0
            // `streak`: küləkdə dənə uçduğu istiqamətdə uzanır.
            func put(_ p: SIMD3<Float>, _ radius: Float, _ alpha: Float, shape: Float, seed: Float, turn: Float, tint: SIMD3<Float>, streak: Float = 1) {
                let distance = dot(p - pose.eye, pose.forward)
                guard distance > 0.25, alpha > 0.004 else { return }
                let least = distance * pixel * 1.4, size = max(radius, least)
                // Kameranın lap yanındakı hissəcik ekranı örtməsin.
                let near = min(max((distance - 0.35) / 0.9, 0), 1)
                let a = alpha * near * (radius / size)
                let c = Self.light(at: p, dawn: dawn, lamps: heads, glow: glow) * tint
                let x = (right * cos(turn) + up * sin(turn)) * size * streak, y = (up * cos(turn) - right * sin(turn)) * size
                for k in 0..<4 {
                    let u: Float = k & 1 == 0 ? 0 : 1, v: Float = k & 2 == 0 ? 0 : 1
                    let q = p + x * (u * 2 - 1) + y * (v * 2 - 1)
                    out[n * 4 + k] = Vertex(x: q.x, y: q.y, z: q.z, u: u, v: v, shape: shape, seed: seed, r: c.x, g: c.y, b: c.z, a: a)
                }
                n += 1
            }
            // Küləyin ekranda göründüyü bucaq və uzanma.
            let blow = SnowFall.drift(wind), flight = SIMD3(blow.x, -0.8 * (1 + 1.2 * wind), blow.y)
            let slant = wind > 0 ? atan2(dot(flight, up), dot(flight, right)) : 0, blur = wind > 0.5 ? wind : 0
            if wind > 0.5 {
                for i in 0..<Int(Float(Self.gusts) * share) {
                    let f = fall.flake(i, time: time, center: center, size: [box.x, 1.6, box.z], wind: wind)
                    put([f.position.x, f.position.y * 0.6 + 0.15, f.position.z], 0.6 + f.radius * 90, f.alpha * 0.42 * wind, shape: 0, seed: Float(i) / Float(Self.gusts), turn: Float(i), tint: .one)
                }
            }
            for i in 0..<Int(Float(SnowFall.visible(wind: wind)) * share) {
                let f = fall.flake(i, time: time, center: center, size: box, wind: wind)
                put(f.position, f.radius * (1 + 0.7 * wind), f.alpha * 0.8, shape: 1, seed: 0, turn: slant, tint: SIMD3(repeating: 1 + 0.5 * wind), streak: 1 + 3.5 * blur)
            }
            for p in spray.particles {
                let isSoft = p.kind == .dust || p.kind == .cloud
                put(p.position, p.size, p.opacity * (p.kind == .chip || p.isJet ? 1 : SnowSpray.clearing(at: p.position, shovel: shovel)),
                    shape: isSoft ? 0 : p.kind == .grain ? 1 : 2, seed: p.seed,
                    turn: p.seed * 6.28 + p.age * (p.kind == .chip ? 14 : 0.5) * (p.seed - 0.5),
                    tint: p.kind == .chip ? [0.85, 1.15, 1.2] : p.kind == .cloud ? .one : SIMD3(repeating: 1.7))
            }
            for i in (n * 4)..<(Self.capacity * 4) { out[i] = Vertex(x: 0, y: -1, z: 0, u: 0, v: 0, shape: 0, seed: 0, r: 0, g: 0, b: 0, a: 0) }
        }
    }

    /// Hissəcik işıqlanmır, ona görə ay, səhər və yaxın fənərin rəngi burada hesablanır.
    nonisolated static func light(at p: SIMD3<Float>, dawn: Float, lamps: [SIMD3<Float>], glow: SIMD3<Float>) -> SIMD3<Float> {
        var c = simd_mix(SIMD3<Float>(0.42, 0.52, 0.74), SIMD3<Float>(0.78, 0.74, 0.76), SIMD3(repeating: dawn))
        for lamp in lamps {
            let d = p - lamp
            c += glow * exp(-dot(d, d) * 0.16)
        }
        return c
    }
}
