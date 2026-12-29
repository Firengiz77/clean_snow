import RealityKit
import UIKit

/// Kutulardan qurulan küçə.
@MainActor
final class StreetScene {
    let root = AnchorEntity(world: .zero)
    let camera = PerspectiveCamera()
    let shovel = Entity()
    let layout: StreetLayout

    init(layout: StreetLayout) {
        self.layout = layout
        camera.camera.fieldOfViewInDegrees = CameraRig.fovDegrees
        camera.camera.fieldOfViewOrientation = .vertical
        root.addChild(camera)
        buildLights()
        buildGround()
        buildHouses()
        buildCars()
        buildShovel()
        buildDumpSigns()
    }

    /// Qarın rəng xəritəsini göstərən düz səth.
    func showSnow(_ map: SnowColorMap) {
        let size = layout.bounds.size
        var material = UnlitMaterial(applyPostProcessToneMap: false)
        material.color = .init(texture: .init(map.texture))
        let plane = ModelEntity(mesh: .generatePlane(width: size.x, depth: size.y), materials: [material])
        plane.position = [layout.bounds.center.x, 0.005, layout.bounds.center.y]
        root.addChild(plane)
    }

    func moveShovel(to p: SIMD2<Float>, heading: SIMD2<Float>, isDown: Bool) {
        shovel.position = [p.x, isDown ? 0 : 0.25, p.y]
        shovel.orientation = simd_quatf(angle: atan2(-heading.x, -heading.y), axis: [0, 1, 0])
    }

    func apply(_ rig: CameraRig) {
        camera.look(at: rig.target, from: rig.eye, relativeTo: nil)
    }

    /// Vizual addımlar (step 4) buradan açılıb-bağlanacaq. 0-da kutular qalır.
    func apply(visualStep: Int) {
        root.name = "VISUAL_STEP \(visualStep)"
    }

    static func box(_ size: SIMD3<Float>, _ color: UIColor, at position: SIMD3<Float>, corner: Float = 0) -> ModelEntity {
        let entity = ModelEntity(
            mesh: .generateBox(size: size, cornerRadius: corner),
            materials: [SimpleMaterial(color: color, roughness: 0.9, isMetallic: false)]
        )
        entity.position = position
        return entity
    }

    private func slab(_ r: GroundRect, _ color: UIColor, top: Float) {
        root.addChild(Self.box([r.size.x, 0.2, r.size.y], color, at: [r.center.x, top - 0.1, r.center.y]))
    }

    private func buildLights() {
        let moon = DirectionalLight()
        moon.light.color = UIColor(red: 0.72, green: 0.82, blue: 1, alpha: 1)
        moon.light.intensity = 1800
        moon.look(at: .zero, from: [-4, 10, 3], relativeTo: nil)
        root.addChild(moon)
    }

    private func buildGround() {
        slab(layout.bounds, UIColor(red: 0.13, green: 0.17, blue: 0.2, alpha: 1), top: -0.02)
        slab(layout.road, UIColor(white: 0.16, alpha: 1), top: -0.01)
        slab(layout.sidewalk, UIColor(white: 0.36, alpha: 1), top: -0.01)
    }

    /// Qar yerlərinin arxa kənarında lövhələr, kürəyin yoluna çıxmır.
    private func buildDumpSigns() {
        for dump in layout.dumps {
            let isRight = dump.center.x > 0
            let x = isRight ? dump.maxX - 0.15 : dump.minX + 0.4
            for z in isRight ? [-7, 0, 7] as [Float] : [dump.center.y] {
                root.addChild(Self.box([0.08, 1.7, 0.08], .gray, at: [x, 0.85, z]))
                root.addChild(Self.box([0.85, 0.5, 0.06], UIColor(red: 0.05, green: 0.45, blue: 0.35, alpha: 1), at: [x - (isRight ? 0.3 : 0), 1.8, z]))
                let mesh = MeshResource.generateText("QAR", extrusionDepth: 0.01, font: .boldSystemFont(ofSize: 0.3))
                let text = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: .white)])
                text.position = [x - (isRight ? 0.3 : 0) - mesh.bounds.center.x, 1.8 - mesh.bounds.center.y, z + 0.04]
                root.addChild(text)
            }
        }
    }

    private func buildHouses() {
        let walls = [UIColor(red: 0.45, green: 0.27, blue: 0.22, alpha: 1), UIColor(red: 0.28, green: 0.33, blue: 0.42, alpha: 1)]
        let h = StreetLayout.houseHeight
        for (i, house) in layout.houses.enumerated() {
            let c = house.center
            root.addChild(Self.box([house.size.x, h, house.size.y], walls[i % walls.count], at: [c.x, h / 2, c.y]))
            root.addChild(Self.box([house.size.x + 0.2, 0.2, house.size.y + 0.1], UIColor(white: 0.75, alpha: 1), at: [c.x, h + 0.1, c.y]))
            for door in layout.doors where house.minZ <= door.center.y && door.center.y <= house.maxZ {
                root.addChild(Self.box([0.08, 2, 1], .brown, at: [house.maxX + 0.02, 1, door.center.y]))
                for side: Float in [-2.2, 2.2] {
                    let window = Self.box([0.06, 0.9, 1.1], .yellow, at: [house.maxX + 0.02, 1.9, door.center.y + side])
                    window.model?.materials = [UnlitMaterial(color: UIColor(red: 1, green: 0.78, blue: 0.4, alpha: 1))]
                    root.addChild(window)
                }
            }
        }
    }

    private func buildCars() {
        let paints: [UIColor] = [.systemRed, .systemTeal, .systemOrange]
        for (i, car) in layout.cars.enumerated() {
            let c = car.center, s = car.size
            root.addChild(Self.box([s.x, 0.6, s.y], paints[i % paints.count], at: [c.x, 0.55, c.y], corner: 0.08))
            root.addChild(Self.box([s.x * 0.86, 0.5, s.y * 0.52], UIColor(white: 0.12, alpha: 1), at: [c.x, 1.1, c.y], corner: 0.08))
            for dx in [-1, 1] as [Float] {
                for dz in [-1, 1] as [Float] {
                    root.addChild(Self.box([0.2, 0.6, 0.6], .black, at: [c.x + dx * (s.x / 2 - 0.1), 0.3, c.y + dz * s.y * 0.32], corner: 0.09))
                }
            }
        }
    }

    /// Kürəyin ağzı yerli -z tərəfə baxır, mərkəzi tiyənin ön kənarıdır.
    private func buildShovel() {
        let blade = Self.box([1.6, 0.4, 0.08], .systemBlue, at: [0, 0.2, 0.05])
        let handle = Self.box([0.08, 0.08, 1.7], .brown, at: [0, 0.75, 0.8])
        handle.orientation = simd_quatf(angle: -0.6, axis: [1, 0, 0])
        shovel.addChild(blade)
        shovel.addChild(handle)
        root.addChild(shovel)
    }
}
