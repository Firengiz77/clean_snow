import Metal
import RealityKit

/// VISUAL_STEP 1: qalınlıq səthin nöqtələrini həqiqətən qaldırır. Yalnız dəyişən hissə yazılır.
@MainActor
final class SnowSurface {
    private struct Vertex {
        var x, y, z: Float
        var nx, ny, nz: Float
        var u, v: Float
        // Normal map üçün: T dünyanın x, B isə -z oxu boyuncadır.
        var tx, ty, tz: Float
        var bx, by, bz: Float
    }

    let entity: ModelEntity
    private let mesh: LowLevelMesh
    private let relief: SnowRelief
    private let plain: PhysicallyBasedMaterial
    private let detailed: GroundMaterial?

    init?(grid: SnowGrid, map: SnowColorMap, detailed: GroundMaterial?) {
        self.detailed = detailed
        let w = grid.columns, h = grid.rows, stride = MemoryLayout<Vertex>.stride
        var d = LowLevelMesh.Descriptor()
        d.vertexCapacity = w * h
        d.indexCapacity = (w - 1) * (h - 1) * 6
        d.indexType = .uint32
        d.vertexAttributes = [
            .init(semantic: .position, format: .float3, offset: 0),
            .init(semantic: .normal, format: .float3, offset: 12),
            .init(semantic: .uv0, format: .float2, offset: 24),
            .init(semantic: .tangent, format: .float3, offset: 32),
            .init(semantic: .bitangent, format: .float3, offset: 44),
        ]
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: stride)]
        guard let mesh = try? LowLevelMesh(descriptor: d) else { return nil }
        self.mesh = mesh
        mesh.withUnsafeMutableIndices { raw in
            let out = raw.bindMemory(to: UInt32.self)
            var n = 0
            for y in 0..<(h - 1) {
                for x in 0..<(w - 1) {
                    let a = UInt32(y * w + x), b = a + 1, c = a + UInt32(w)
                    for i in [a, c, b, b, c, c + 1] { out[n] = i; n += 1 }
                }
            }
        }
        let half = SIMD3<Float>(Float(w), 0, Float(h)) * grid.config.cellSize / 2
        mesh.parts.replaceAll([LowLevelMesh.Part(
            indexCount: d.indexCapacity, topology: .triangle,
            bounds: BoundingBox(min: [-half.x, -0.1, -half.z], max: [half.x, 4, half.z]))])

        relief = SnowRelief(grid: grid)

        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: .white, texture: .init(map.texture))
        material.roughness = 0.85
        material.metallic = 0.0
        plain = material
        guard let resource = try? MeshResource(from: mesh) else { return nil }
        entity = ModelEntity(mesh: resource, materials: [material])
        update(from: grid, rect: CellRect(minX: 0, maxX: w - 1, minY: 0, maxY: h - 1))
    }

    func apply(visualStep: Int, quality: GraphicsQuality, dawn: Float) {
        entity.model?.materials = [detailed?.street(visualStep: visualStep, quality: quality, dawn: dawn) ?? plain]
    }

    func update(from grid: SnowGrid, rect: CellRect) {
        // Normallar qonşudan asılıdır, ona görə bir xana artıq yazılır.
        guard let r = grid.clamped(rect.expanded(1)) else { return }
        let w = grid.columns, h = grid.rows, cell = grid.config.cellSize
        grid.thickness.withUnsafeBufferPointer { snow in
            func height(_ x: Int, _ y: Int) -> Float {
                let i = min(max(y, 0), h - 1) * w + min(max(x, 0), w - 1)
                return relief.height(i, thickness: snow[i])
            }
            mesh.withUnsafeMutableBytes(bufferIndex: 0) { raw in
                let out = raw.bindMemory(to: Vertex.self)
                for y in r.minY...r.maxY {
                    for x in r.minX...r.maxX {
                        let p = grid.center(x, y)
                        let n = normalize(SIMD3<Float>(height(x - 1, y) - height(x + 1, y), 2 * cell, height(x, y - 1) - height(x, y + 1)))
                        let t = normalize(SIMD3<Float>(n.y, -n.x, 0)), b = cross(n, t)
                        out[y * w + x] = Vertex(x: p.x, y: height(x, y), z: p.y, nx: n.x, ny: n.y, nz: n.z,
                                                u: (Float(x) + 0.5) / Float(w), v: 1 - (Float(y) + 0.5) / Float(h),
                                                tx: t.x, ty: t.y, tz: t.z, bx: b.x, by: b.y, bz: b.z)
                    }
                }
            }
        }
    }
}
