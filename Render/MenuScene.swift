import CoreGraphics
import Metal
import RealityKit
import UIKit

/// Ana menyunun 3D əşyaları: qarlı başlıq, küçə lövhəsi, qaraj, qutu və poçt qutusu. Yeri `MenuStage`-dədir.
@MainActor
final class MenuScene {
    private struct Vertex { var x, y, z, nx, ny, nz, u, v, tx, ty, tz, bx, by, bz: Float }
    private struct Crumb { var entity: ModelEntity; var velocity: SIMD3<Float>; var life: Float }

    let root = Entity()
    private var spots: [MenuStage.Spot: Entity] = [:]
    private(set) var snow: TitleSnow
    private let mesh: LowLevelMesh?
    private var crumbs: [Crumb] = []
    private var nextCrumb = 0
    private var time: Float = 0
    private var visualStep = -1
    /// Basılan əşya bir az qabağa gəlir.
    var pressed: MenuStage.Spot?

    init() {
        let letters = Self.letterMask()
        snow = TitleSnow(letters: letters)
        mesh = Self.makeMesh()
        buildTitle(letters)
        for spot in MenuStage.Spot.allCases { build(spot) }
        buildLights()
        let shape = MeshResource.generateSphere(radius: 0.022)
        let white = SimpleMaterial(color: UIColor(red: 0.8, green: 0.86, blue: 0.95, alpha: 1), roughness: 1, isMetallic: false)
        crumbs = (0..<48).map { _ in
            let e = ModelEntity(mesh: shape, materials: [white])
            e.isEnabled = false
            root.addChild(e)
            return Crumb(entity: e, velocity: .zero, life: 0)
        }
    }

    func apply(visualStep: Int) {
        guard visualStep != self.visualStep else { return }
        self.visualStep = visualStep
        SurfaceLibrary.dress(root, visualStep: visualStep)
    }

    // MARK: Quruluş

    private func buildTitle(_ letters: [Float]) {
        let holder = Entity()
        holder.position = MenuStage.title
        holder.scale = SIMD3(repeating: MenuStage.titleScale)
        if let board = ModelLibrary.clone(.menuTitle) { holder.addChild(board) }
        let cream = UIColor(red: 1, green: 0.86, blue: 0.58, alpha: 1)
        for (word, y) in Self.words {
            let text = StreetScene.text(word, size: Self.letterSize, color: cream, depth: TitleSnow.letterDepth)
            text.position = [0, y, MenuStage.titleFace + TitleSnow.letterDepth / 2]
            holder.addChild(text)
        }
        if let mesh, let resource = try? MeshResource(from: mesh) {
            let cover = ModelEntity(mesh: resource, materials: [Self.snowMaterial(letters)])
            holder.addChild(cover)
            writeSnow()
        }
        root.addChild(holder)
    }

    private func build(_ spot: MenuStage.Spot) {
        let name: ModelLibrary.Name = switch spot {
        case .play: .menuSign
        case .tools: .menuGarage
        case .collection: .menuChest
        case .settings: .menuMailbox
        }
        let holder = Entity(), place = spot.place
        if let model = ModelLibrary.clone(name) { holder.addChild(model) }
        let text = StreetScene.text(spot.title, size: spot.caption.size, color: UIColor(red: 1, green: 0.96, blue: 0.86, alpha: 1), depth: 0.008)
        text.position = spot.caption.at
        holder.addChild(text)
        func put(_ file: String, _ at: SIMD3<Float>, scale: Float, turn: simd_quatf) {
            guard let model = ModelLibrary.clone(file: file) else { return }
            let e = Entity()
            e.addChild(model)
            (e.position, e.scale, e.orientation) = (at, SIMD3(repeating: scale), turn)
            holder.addChild(e)
        }
        if spot == .tools {
            // Qarajın içində divara söykənən alətlər.
            let lean = simd_quatf(angle: .pi / -2 + 0.12, axis: [1, 0, 0])
            put(ModelLibrary.Name.shovel.rawValue, [-0.36, 0.08, -0.62], scale: 0.62, turn: simd_quatf(angle: 0.25, axis: [0, 1, 0]) * lean)
            put(ModelLibrary.Name.breaker.rawValue, [0.42, 0.08, -0.62], scale: 0.62, turn: simd_quatf(angle: -0.2, axis: [0, 1, 0]) * lean)
        }
        if spot == .collection {
            let things: [(LostItemKind, SIMD3<Float>, Float)] = [(.toy, [-0.27, 0.37, -0.05], 0.9), (.watch, [0.05, 0.42, 0.06], 1.0), (.key, [0.3, 0.42, 0.08], 0.9), (.glove, [0.24, 0.42, -0.12], 0.8)]
            for (kind, at, scale) in things {
                let tilt = simd_quatf(angle: kind == .toy ? 0 : 0.75, axis: [1, 0, 0])
                put(ModelLibrary.item(kind), at, scale: scale, turn: tilt * simd_quatf(angle: at.x * 2, axis: [0, 1, 0]))
            }
        }
        holder.position = place.at
        holder.orientation = simd_quatf(angle: place.yaw, axis: [0, 1, 0])
        holder.scale = SIMD3(repeating: place.scale)
        root.addChild(holder)
        spots[spot] = holder
    }

    private func buildLights() {
        func light(_ p: SIMD3<Float>, _ color: UIColor, _ intensity: Float, _ radius: Float) {
            let e = PointLight()
            (e.light.color, e.light.intensity, e.light.attenuationRadius) = (color, intensity, radius)
            e.position = p
            root.addChild(e)
        }
        let warm = UIColor(red: 1, green: 0.74, blue: 0.44, alpha: 1)
        light([-1.1, 1.3, 12.7], warm, 5000, 3)
        light([0.1, 3.0, 18.7], warm, 14000, 6)
        // Başlığı böyürdən işıqlandırır ki, qarın qabarığı görünsün.
        light([-2.2, 4.9, 14.0], UIColor(red: 0.86, green: 0.92, blue: 1, alpha: 1), 26000, 6)
        light([-0.6, 5.2, 17.2], UIColor(red: 0.8, green: 0.88, blue: 1, alpha: 1), 9000, 5)
    }

    // MARK: Başlığın qarı

    private static let words: [(String, Float)] = [("CLEAN", 3.90), ("SNOW", 3.30)]
    private static let letterSize: Float = 0.44

    /// Hərflərin lövhədəki yeri, qar onların üstündə qabarır.
    private static func letterMask() -> [Float] {
        let w = TitleSnow.columns, h = TitleSnow.rows, area = MenuStage.titleArea, k = CGFloat(Float(w) / area.size.x)
        var pixels = [UInt8](repeating: 0, count: w * h)
        pixels.withUnsafeMutableBytes { raw in
            guard let c = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            c.translateBy(x: 0, y: CGFloat(h))
            c.scaleBy(x: 1, y: -1)
            UIGraphicsPushContext(c)
            let plain = UIFont.systemFont(ofSize: CGFloat(letterSize / 0.7) * k, weight: .heavy)
            let font = plain.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 0) } ?? plain
            for (word, y) in words {
                let text = NSAttributedString(string: word, attributes: [.font: font, .foregroundColor: UIColor.white])
                let size = text.size()
                // Baş hərfin ortası y-dədir.
                let middle = CGFloat(area.maxZ - y) * k
                text.draw(at: CGPoint(x: (CGFloat(w) - size.width) / 2, y: middle + font.capHeight / 2 - font.ascender))
            }
            UIGraphicsPopContext()
        }
        return pixels.map { Float($0) / 255 }
    }

    /// Hərfin üstündəki qar ağdır, aralar göyümtül: yazı silinməmiş də oxunur.
    private static func snowMaterial(_ letters: [Float]) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        let w = TitleSnow.columns, h = TitleSnow.rows
        var pixels = letters.map { m -> SIMD4<UInt8> in
            let c = simd_mix(SIMD3<Float>(150, 176, 218), SIMD3<Float>(250, 252, 255), SIMD3(repeating: m))
            return SIMD4(UInt8(c.x), UInt8(c.y), UInt8(c.z), 255)
        }
        let image = pixels.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?.makeImage()
        }
        if let image, let texture = try? TextureResource(image: image, options: .init(semantic: .color)) { material.baseColor = .init(texture: .init(texture)) }
        material.roughness = 0.95
        material.metallic = 0.0
        return material
    }

    private static func makeMesh() -> LowLevelMesh? {
        let w = TitleSnow.columns, h = TitleSnow.rows, area = MenuStage.titleArea
        var d = LowLevelMesh.Descriptor()
        d.vertexCapacity = w * h
        d.indexCapacity = (w - 1) * (h - 1) * 6
        d.indexType = .uint32
        d.vertexAttributes = [
            .init(semantic: .position, format: .float3, offset: 0), .init(semantic: .normal, format: .float3, offset: 12), .init(semantic: .uv0, format: .float2, offset: 24),
            .init(semantic: .tangent, format: .float3, offset: 32), .init(semantic: .bitangent, format: .float3, offset: 44),
        ]
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: MemoryLayout<Vertex>.stride)]
        guard let mesh = try? LowLevelMesh(descriptor: d) else { return nil }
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
        mesh.parts.replaceAll([LowLevelMesh.Part(indexCount: d.indexCapacity, topology: .triangle,
                                                 bounds: BoundingBox(min: [area.minX, area.minZ, -0.1], max: [area.maxX, area.maxZ, 0.3]))])
        return mesh
    }

    private func writeSnow() {
        guard let mesh, snow.takeDirty() else { return }
        let w = TitleSnow.columns, h = TitleSnow.rows, area = MenuStage.titleArea
        let dx = area.size.x / Float(w), dy = area.size.y / Float(h)
        snow.thickness.withUnsafeBufferPointer { t in
            // Təmiz yerdə səth lövhənin arxasına keçir. Çərçivədə qar sıfıra enir.
            func high(_ x: Int, _ y: Int) -> Float {
                let x = min(max(x, 0), w - 1), y = min(max(y, 0), h - 1), v = t[y * w + x]
                let edge = min(min(x, w - 1 - x), min(y, h - 1 - y))
                return (v <= 0 ? -0.02 : v) * min(Float(edge) / 3, 1)
            }
            mesh.withUnsafeMutableBytes(bufferIndex: 0) { raw in
                let out = raw.bindMemory(to: Vertex.self)
                for y in 0..<h {
                    for x in 0..<w {
                        let p = TitleSnow.point(x, y)
                        let n = normalize(SIMD3<Float>((high(x - 1, y) - high(x + 1, y)) / (2 * dx), (high(x, y + 1) - high(x, y - 1)) / (2 * dy), 1))
                        let tangent = normalize(SIMD3<Float>(n.z, 0, -n.x)), b = cross(n, tangent)
                        out[y * w + x] = Vertex(x: p.x, y: p.y, z: MenuStage.titleFace + high(x, y), nx: n.x, ny: n.y, nz: n.z,
                                                u: (Float(x) + 0.5) / Float(w), v: 1 - (Float(y) + 0.5) / Float(h),
                                                tx: tangent.x, ty: tangent.y, tz: tangent.z, bx: b.x, by: b.y, bz: b.z)
                    }
                }
            }
        }
    }

    /// Barmaq lövhədə `a`-dan `b`-yə çəkilir. Qar düşübsə true.
    @discardableResult
    func wipe(from a: SIMD2<Float>, to b: SIMD2<Float>) -> Bool {
        let fallen = snow.wipe(from: a, to: b)
        guard fallen > 0.02 else { return false }
        for _ in 0..<min(Int(fallen * 6) + 1, 6) {
            let i = nextCrumb
            nextCrumb = (nextCrumb + 1) % crumbs.count
            let e = crumbs[i].entity
            e.position = MenuStage.title + SIMD3(b.x + .random(in: -0.1...0.1), b.y + .random(in: -0.08...0.08), MenuStage.titleFace + 0.07) * MenuStage.titleScale
            e.scale = SIMD3(repeating: .random(in: 0.5...1.6))
            e.isEnabled = true
            crumbs[i].velocity = [.random(in: -0.25...0.25) + (b.x - a.x) * 2, .random(in: -0.1...0.3), .random(in: 0.1...0.45)]
            crumbs[i].life = 1.6
        }
        return true
    }

    func update(dt: Float) {
        time += dt
        snow.update(dt: dt)
        writeSnow()
        for i in crumbs.indices where crumbs[i].life > 0 {
            crumbs[i].life -= dt
            crumbs[i].velocity.y -= 5 * dt
            let e = crumbs[i].entity
            e.position += crumbs[i].velocity * dt
            if crumbs[i].life <= 0 || e.position.y < 0.05 { crumbs[i].life = 0; e.isEnabled = false }
        }
        for (spot, e) in spots {
            let goal = spot.place.scale * (pressed == spot ? 1.05 : 1)
            e.scale += (SIMD3(repeating: goal) - e.scale) * (1 - exp(-dt / 0.06))
        }
    }
}
