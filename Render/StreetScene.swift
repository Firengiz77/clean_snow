import Metal
import RealityKit
import UIKit

/// Kutulardan qurulan küçə.
@MainActor
final class StreetScene {
    let root = AnchorEntity(world: .zero)
    let camera = PerspectiveCamera()
    let shovel: ShovelModel
    /// VISUAL_STEP 0-1: kutular, 2-dən sonra Blender modelləri.
    private var boxes = Entity()
    private var models = Entity()
    /// Küçəyə aid hər şey. Növbəti gecənin küçəsi başqadırsa, yenidən qurulur.
    private var town = Entity()
    /// Hər iki tərəfdən divarla bağlı xəritədə yuxarıdan baxanda alçalan binalar.
    private var walls: [Entity] = []
    private var covers: [Entity] = []
    /// VISUAL_STEP 3. Ondan əvvəl səkidəki əşyalar kutu kimi görünür, çünki toqquşmaları var.
    private var props = Entity()
    private var furnitureBoxes = Entity()
    private var flatSnow: Entity?
    private var surface: SnowSurface?
    private var ground: GroundMaterial?
    private var yards: [ModelEntity] = []
    private var behind: [Entity] = []
    private var lift: Float = 0
    private let moon = DirectionalLight()
    let sky = NightSky()
    /// VISUAL_STEP 10.
    let particles = ParticleCloud()
    private var hasShadow = false
    private var shadowSize: Float = 0
    private var hasSky = false
    private var shownDawn: Float = -1
    /// Qar materialına yazılan səhər payı: pillələrlə dəyişir ki, material hər kadrda qurulmasın.
    private var snowDawn: Float = 0
    private(set) var layout: StreetLayout
    private(set) var street: Street
    private var visualStep = 0
    private var quality = GraphicsQuality.high

    init(layout: StreetLayout, street: Street = .old) {
        self.layout = layout
        self.street = street
        shovel = ShovelModel(bodyReach: SnowConfig().bodyReach)
        camera.camera.fieldOfViewInDegrees = CameraRig.fovDegrees
        camera.camera.fieldOfViewOrientation = .vertical
        root.addChild(camera)
        root.addChild(sky.root)
        buildLights()
        root.addChild(shovel.root)
        if let particles { root.addChild(particles.entity) }
        buildTown()
    }

    private func buildTown() {
        root.addChild(town)
        town.addChild(boxes)
        town.addChild(models)
        buildGround()
        buildHouses()
        buildCars()
        buildSurroundings()
        buildModels()
        buildProps()
        buildDumpSigns()
    }

    /// Kamera, göy, ay və alət qalır, qalan hər şey yeni plana görə qurulur.
    func change(to street: Street, layout: StreetLayout, map: SnowColorMap, grid: SnowGrid) {
        self.street = street
        self.layout = layout
        town.removeFromParent()
        (town, boxes, models, props, furnitureBoxes) = (Entity(), Entity(), Entity(), Entity(), Entity())
        (flatSnow, surface, ground, yards, walls, behind) = (nil, nil, nil, [], [], [])
        covers = []
        buildTown()
        showSnow(map, grid: grid)
        apply(visualStep: visualStep, quality: quality)
    }

    /// Mağazadan seçilən alət ələ götürülür.
    func hold(_ tool: Tool) {
        guard shovel.show(tool) else { return }
        SurfaceLibrary.dress(shovel.root, visualStep: visualStep)
        sky.light(shovel.root)
    }

    /// Alətlərin modeli və teksturası əvvəlcədən hazırlanır ki, gecənin ortasında dəyişəndə kadr ilişməsin.
    func warmTools() async {
        for tool in Tool.allCases {
            let names = ModelLibrary.tool(tool)
            for name in [names.body, names.arms] + (tool == .blower ? [.chute] : []) {
                await ModelLibrary.warm(name)
                if let copy = ModelLibrary.clone(name) { SurfaceLibrary.dress(copy, visualStep: visualStep) }
                await Task.yield()
            }
        }
    }

    /// Qarın rəng xəritəsini göstərən düz səth.
    func showSnow(_ map: SnowColorMap, grid: SnowGrid) {
        let size = layout.bounds.size
        var material = UnlitMaterial(applyPostProcessToneMap: false)
        material.color = .init(texture: .init(map.texture))
        let plane = ModelEntity(mesh: .generatePlane(width: size.x, depth: size.y), materials: [material])
        plane.position = [layout.bounds.center.x, 0.005, layout.bounds.center.y]
        town.addChild(plane)
        flatSnow = plane
        if let shade = Self.shadeTexture(layout) { ground = GroundMaterial(map: map, shade: shade, isCobbled: layout.isCobbled) }
        if let surface = SnowSurface(grid: grid, map: map, detailed: ground) {
            town.addChild(surface.entity)
            self.surface = surface
        }
    }

    static func shadeTexture(_ layout: StreetLayout) -> TextureResource? {
        let lamps = layout.lamps.filter(\.hasPost).map { SIMD2<Float>($0.x, $0.z) }
        let shade = GroundShade(layout: layout, props: PropPlan.make(layout: layout), lamps: lamps)
        guard let queue = MTLCreateSystemDefaultDevice()?.makeCommandQueue(),
              let texture = GridTexture(columns: GroundShade.columns, rows: GroundShade.rows, format: .rgba8Unorm, queue: queue) else { return nil }
        for (i, open) in shade.open.enumerated() { texture.pixels[i] = SIMD4(repeating: UInt8((open * 255).rounded())) }
        texture.upload()
        return texture.texture
    }

    func updateSnow(_ grid: SnowGrid, changed: CellRect) {
        surface?.update(from: grid, rect: changed)
    }

    /// `sway` yerişdə və ağır yükdə əllərin yüngül tərpənməsidir.
    func moveShovel(to p: SIMD2<Float>, heading: SIMD2<Float>, isDown: Bool, sway: Float, dt: Float) {
        lift += ((isDown ? 0 : 1) - lift) * (1 - exp(-dt / 0.1))
        shovel.root.position = [p.x, lift * shovel.raise + (isDown ? 0 : sway), p.y]
        shovel.root.orientation = simd_quatf(angle: atan2(-heading.x, -heading.y), axis: [0, 1, 0])
            * simd_quatf(angle: lift * 0.05 + sway * 0.4, axis: [1, 0, 0])
    }

    func apply(_ pose: ViewPose) {
        camera.look(at: pose.eye + pose.forward, from: pose.eye, relativeTo: nil)
        camera.camera.fieldOfViewInDegrees = pose.fovDegrees
        moveShadow(pose)
        sky.follow(pose.eye)
    }

    /// VISUAL_STEP 8: səhərə yaxın ay zəifləyir, işıq göydən gəlir. Ayın yeri dəyişmir, kölgələr sürüşmür.
    func show(dawn: Float) {
        sky.show(dawn: dawn)
        guard hasSky, dawn != shownDawn else { return }
        shownDawn = dawn
        let part = (dawn * 32).rounded() / 32
        if part != snowDawn {
            snowDawn = part
            surface?.apply(visualStep: visualStep, quality: quality, dawn: part)
        }
        moon.light.intensity = simd_mix(MoonShadow.moonIntensity * layout.light.moonPower, MoonShadow.dawnIntensity, dawn)
        moon.light.color = Self.color(simd_mix(layout.light.moon, SIMD3(1, 0.88, 0.80), SIMD3(repeating: dawn)))
    }

    func loadSky() async {
        await sky.load()
        shownDawn = -1
        sky.light(root)
    }

    private static func color(_ c: SIMD3<Float>) -> UIColor { UIColor(red: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1) }

    /// Vizual addımlar (step 4) buradan açılıb-bağlanır.
    /// 0 düz rəngli qar, 1 həqiqi hündürlük, 2 modellər, 3 küçənin əşyaları, 4 normal map, 5 PBR, 6 ay kölgəsi, 7 ambient occlusion, 8 HDRI göyü, 9 duman, 10 hissəciklər, 11 bloom, 12 rəng ayarı (PostEffects).
    func apply(visualStep: Int, quality: GraphicsQuality = .high) {
        self.visualStep = visualStep
        self.quality = quality
        particles?.apply(quality)
        // Birbaşa instancing modelləridir, hər növ bir şəbəkədir.
        for prop in props.children { prop.components.set(DynamicLightShadowComponent(castsShadow: quality.hasPropShadows)) }
        let isRaised = visualStep >= 1 && surface != nil
        surface?.entity.isEnabled = isRaised
        flatSnow?.isEnabled = !isRaised
        let isModelled = visualStep >= 2
        boxes.isEnabled = !isModelled
        models.isEnabled = isModelled
        shovel.apply(isModelled: isModelled)
        props.isEnabled = visualStep >= 3
        furnitureBoxes.isEnabled = visualStep < 3
        surface?.apply(visualStep: visualStep, quality: quality, dawn: snowDawn)
        particles?.entity.isEnabled = visualStep >= 10
        hasShadow = visualStep >= 6
        shadowSize = 0
        if !hasShadow { moon.shadow = nil }
        moon.light.intensity = (hasShadow ? MoonShadow.moonIntensity : 1800) * layout.light.moonPower
        moon.light.color = Self.color(layout.light.moon)
        hasSky = visualStep >= 8
        shownDawn = -1
        sky.apply(visualStep: visualStep)
        sky.show(lamps: layout.lamps, light: layout.light)
        sky.lean(layout.slope * .pi / 180)
        sky.light(root)
        for yard in yards { yard.model?.materials = [ground?.yard(visualStep: visualStep) ?? Self.yardPlain] }
        for part in [models, props, shovel.root] { SurfaceLibrary.dress(part, visualStep: visualStep) }
    }

    static func box(_ size: SIMD3<Float>, _ color: UIColor, at position: SIMD3<Float>, corner: Float = 0) -> ModelEntity {
        let entity = ModelEntity(
            mesh: .generateBox(size: size, cornerRadius: corner),
            materials: [SimpleMaterial(color: color, roughness: 0.9, isMetallic: false)]
        )
        entity.position = position
        return entity
    }

    @discardableResult
    private func slab(_ r: GroundRect, _ color: UIColor, top: Float) -> ModelEntity {
        let entity = Self.box([r.size.x, 0.2, r.size.y], color, at: [r.center.x, top - 0.1, r.center.y])
        town.addChild(entity)
        return entity
    }

    private func buildLights() {
        moon.light.color = UIColor(red: 0.72, green: 0.82, blue: 1, alpha: 1)
        moon.light.intensity = 1800
        moon.look(at: .zero, from: MoonShadow.toMoon * 12, relativeTo: nil)
        root.addChild(moon)
    }

    /// VISUAL_STEP 6: kölgə xəritəsi oyunçunun ətrafını, yuxarıdan baxışda isə bütün küçəni örtür.
    private func moveShadow(_ pose: ViewPose) {
        guard hasShadow else { return }
        let area = MoonShadow.area(for: pose)
        moon.position = area.origin
        guard area.size != shadowSize else { return }
        shadowSize = area.size
        moon.shadow = .init(shadowProjection: .fixed(zNear: 0.1, zFar: MoonShadow.depth, orthographicScale: area.size), depthBias: 1)
    }

    private func buildGround() {
        slab(layout.bounds, UIColor(red: 0.13, green: 0.17, blue: 0.2, alpha: 1), top: -0.02)
        slab(layout.road, UIColor(white: 0.16, alpha: 1), top: -0.01)
        slab(layout.sidewalk, UIColor(white: 0.36, alpha: 1), top: -0.01)
    }

    /// Qar yerlərinin arxa kənarında lövhələr, kürəyin yoluna çıxmır.
    private func buildDumpSigns() {
        // Küçənin ortasındakı qar yerinin lövhəsi yolda durardı, onu yalnız rəngi göstərir.
        for dump in layout.dumps where dump.minX <= layout.bounds.minX + 0.1 || dump.maxX >= layout.bounds.maxX - 0.1 {
            let isRight = dump.center.x > 0
            let x = isRight ? dump.maxX - 0.15 : dump.minX + 0.4
            for z in isRight ? ([-7, 0, 7] as [Float]).filter({ $0 > dump.minZ + 0.3 && $0 < dump.maxZ - 0.3 }) : [dump.center.y] {
                let sign = Entity()
                sign.position = [x, 0, z]
                // Üzü küçəyə tərəf çəpəki.
                sign.orientation = simd_quatf(angle: isRight ? -.pi / 4 : .pi / 4, axis: [0, 1, 0])
                sign.addChild(Self.box([0.08, 1.7, 0.08], .gray, at: [0, 0.85, 0]))
                sign.addChild(Self.box([0.85, 0.5, 0.06], UIColor(red: 0.05, green: 0.45, blue: 0.35, alpha: 1), at: [0, 1.8, 0]))
                let mesh = MeshResource.generateText("QAR", extrusionDepth: 0.01, font: .boldSystemFont(ofSize: 0.3))
                let text = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: .white)])
                text.position = [-mesh.bounds.center.x, 1.8 - mesh.bounds.center.y, 0.04]
                sign.addChild(text)
                town.addChild(sign)
            }
        }
    }

    private func buildHouses() {
        let walls = [UIColor(red: 0.45, green: 0.27, blue: 0.22, alpha: 1), UIColor(red: 0.28, green: 0.33, blue: 0.42, alpha: 1)]
        let h = StreetLayout.houseHeight
        for (i, house) in layout.houses.enumerated() {
            let c = house.center
            boxes.addChild(Self.box([house.size.x, h, house.size.y], walls[i % walls.count], at: [c.x, h / 2, c.y]))
            boxes.addChild(Self.box([house.size.x + 0.2, 0.2, house.size.y + 0.1], UIColor(white: 0.75, alpha: 1), at: [c.x, h + 0.1, c.y]))
            for door in layout.doors where house.minZ <= door.center.y && door.center.y <= house.maxZ {
                boxes.addChild(Self.box([0.08, 2, 1], .brown, at: [house.maxX + 0.02, 1, door.center.y]))
                for side: Float in [-2.2, 2.2] {
                    let window = Self.box([0.06, 0.9, 1.1], .yellow, at: [house.maxX + 0.02, 1.9, door.center.y + side])
                    window.model?.materials = [UnlitMaterial(color: UIColor(red: 1, green: 0.78, blue: 0.4, alpha: 1))]
                    boxes.addChild(window)
                }
            }
        }
    }

    private func buildCars() {
        let paints: [UIColor] = [.systemRed, .systemTeal, .systemOrange]
        for (i, car) in layout.cars.enumerated() {
            let c = car.center, s = car.size
            boxes.addChild(Self.box([s.x, 0.6, s.y], paints[i % paints.count], at: [c.x, 0.55, c.y], corner: 0.08))
            boxes.addChild(Self.box([s.x * 0.86, 0.5, s.y * 0.52], UIColor(white: 0.12, alpha: 1), at: [c.x, 1.1, c.y], corner: 0.08))
            for dx in [-1, 1] as [Float] {
                for dz in [-1, 1] as [Float] {
                    boxes.addChild(Self.box([0.2, 0.6, 0.6], .black, at: [c.x + dx * (s.x / 2 - 0.1), 0.3, c.y + dz * s.y * 0.32], corner: 0.09))
                }
            }
        }
    }

    private func buildProps() {
        for item in layout.fixtures {
            furnitureBoxes.addChild(Self.box([item.area.size.x, item.height, item.area.size.y], .darkGray, at: [item.area.center.x, item.height / 2, item.area.center.y]))
        }
        for item in layout.furniture {
            let height: Float = item.kind == .bench ? 0.45 : 0.95
            furnitureBoxes.addChild(Self.box([item.area.size.x, height, item.area.size.y], .darkGray, at: [item.area.center.x, height / 2, item.area.center.y]))
        }
        props = StreetProps.build(PropPlan.make(layout: layout))
        town.addChild(furnitureBoxes)
        town.addChild(props)
    }

    /// Yuxarıdan baxışda damlar qar yerlərini örtməsin. `t`: 0 yuxarıdan, 1 gözdən.
    /// Menyunun kamerası küçənin arxasındadır: oradakı evlər onun qabağını kəsməsin.
    func hideBehind(_ isHidden: Bool) {
        for house in behind where house.isEnabled == isHidden { house.isEnabled = !isHidden }
    }

    func lowerWalls(_ t: Float) {
        for wall in walls { wall.scale.y = 0.4 + 0.6 * t }
        for cover in covers { cover.isEnabled = t > 0.5 }
    }

    @discardableResult
    private func addModel(_ name: ModelLibrary.Name, x: Float, z: Float, turn: Float = 0) -> Entity? { addModel(file: name.rawValue, x: x, z: z, turn: turn) }

    /// Yamacda bina və dirək şaquli durur, maşın isə yolla birlikdə mail olur.
    @discardableResult
    private func addModel(file: String, x: Float, z: Float, turn: Float = 0, isUpright: Bool = true) -> Entity? {
        guard let e = ModelLibrary.clone(file: file) else { return nil }
        let holder = Entity()
        holder.addChild(e)
        holder.position = [x, 0, z]
        if z > layout.bounds.maxZ + 2 { behind.append(holder) }
        holder.orientation = simd_quatf(angle: isUpright ? -layout.slope * .pi / 180 : 0, axis: [1, 0, 0]) * simd_quatf(angle: turn, axis: [0, 1, 0])
        models.addChild(holder)
        return holder
    }

    private func buildModels() {
        for (i, car) in layout.cars.enumerated() { addModel(file: ModelLibrary.car(i).rawValue, x: car.center.x, z: car.center.y, isUpright: false) }
        // Ön divar x = 0-dadır, dərinlik küçədən kənara gedir.
        for house in layout.placedBuildings {
            let model = addModel(file: house.model, x: house.x, z: house.z, turn: house.turn * .pi / 180)
            if let model, layout.houses.count > 2 { walls.append(model) }
            addSigns(house.model, to: model)
        }
        for item in layout.fixtures {
            addSigns(item.model, to: addModel(file: item.model, x: item.area.center.x, z: item.area.center.y, turn: item.turn * .pi / 180))
        }
        for cover in layout.covers {
            if let model = addModel(file: cover.model, x: cover.x, z: cover.z, turn: cover.turn * .pi / 180) { covers.append(model) }
        }
        let b = layout.bounds
        for house in layout.scenery ?? [] { addSigns(house.model, to: addModel(file: house.model, x: house.x, z: house.z, turn: house.turn * .pi / 180)) }
        if layout.scenery == nil { for (name, house) in zip([ModelLibrary.Name.housePlaster, .houseSiding, .houseBrick, .housePlaster], PropPlan.farHouses) {
            addModel(name, x: b.maxX + 3.2, z: house.0, turn: .pi)
        }
        for (name, x) in [(ModelLibrary.Name.houseSiding, -11.5), (.housePlaster, -0.6), (.houseBrick, 10.4)] as [(ModelLibrary.Name, Float)] {
            addModel(name, x: x, z: b.minZ - 10, turn: -.pi / 2)
            addModel(name, x: -x, z: b.maxZ + 10, turn: .pi / 2)
        } }
        // Modelin başı -x tərəfə uzanır.
        for lamp in layout.lamps where lamp.hasPost { addModel(.lamp, x: lamp.x, z: lamp.z, turn: (lamp.turn - 180) * .pi / 180) }
    }

    /// Modelin öz lövhələrindəki yazılar: yeri modelə nisbətən, `turn` 90 olanda üzü +x-ə baxır.
    private static let signs: [String: [(text: String, at: SIMD3<Float>, size: Float, turn: Float)]] = [
        "house_bakery": [("ÇÖRƏK", [0.085, 3.02, 1.2], 0.34, 90)],
        "school": [("MƏKTƏB", [0.105, 3.32, 0], 0.4, 90)],
        "hospital": [("XƏSTƏXANA", [0.145, 5.32, 0], 0.42, 90)],
        "ambulance": [("TƏCİLİ YARDIM", [0.985, 1.22, 0.15], 0.13, 90), ("TƏCİLİ YARDIM", [-0.985, 1.22, 0.15], 0.13, -90)],
        "market_gate": [("BAZAR", [0.145, 3.56, 0], 0.36, 90)],
        "fuel_shop": [("MAĞAZA", [0.14, 3.05, 0.6], 0.4, 90)],
        "totem": [("YANACAQ", [0, 3.3, 0.15], 0.1, 0), ("92   1,10", [0, 2.72, 0.155], 0.12, 0), ("95   1,60", [0, 2.2, 0.155], 0.12, 0), ("DT   1,00", [0, 1.68, 0.155], 0.12, 0)],
        "kiosk": [("QƏZET", [0.94, 2.42, 0], 0.2, 90)],
    ]

    private func addSigns(_ model: String, to parent: Entity?) {
        for sign in Self.signs[model] ?? [] {
            let label = Self.text(sign.text, size: sign.size, color: UIColor(red: 1, green: 0.93, blue: 0.78, alpha: 1))
            label.position = sign.at
            label.orientation = simd_quatf(angle: sign.turn * .pi / 180, axis: [0, 1, 0])
            parent?.addChild(label)
        }
    }

    /// Ortası sıfır nöqtəsində olan, üzü +z-ə baxan yazı. `size` baş hərfin hündürlüyüdür.
    static func text(_ string: String, size: Float, color: UIColor, depth: Float = 0.012) -> Entity {
        let plain = UIFont.systemFont(ofSize: CGFloat(size / 0.7), weight: .heavy)
        let font = plain.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 0) } ?? plain
        let mesh = MeshResource.generateText(string, extrusionDepth: depth, font: font)
        let label = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: color)]), holder = Entity()
        label.position = -mesh.bounds.center
        label.components.set(DynamicLightShadowComponent(castsShadow: false))
        holder.addChild(label)
        return holder
    }

    static let yardColor = UIColor(red: 0.42, green: 0.5, blue: 0.64, alpha: 1)
    private static let yardPlain = SimpleMaterial(color: yardColor, roughness: 0.9, isMetallic: false)

    /// Göz səviyyəsindən küçənin ardı boş qalmasın: uzaq yer, evlər və fənərlər.
    private func buildSurroundings() {
        let b = layout.bounds
        // Küçənin özünü örtməyən dörd zolaq.
        yards = [
            GroundRect(minX: -40, maxX: b.minX, minZ: -50, maxZ: 50), GroundRect(minX: b.maxX, maxX: 40, minZ: -50, maxZ: 50),
            GroundRect(minX: b.minX, maxX: b.maxX, minZ: -50, maxZ: b.minZ), GroundRect(minX: b.minX, maxX: b.maxX, minZ: b.maxZ, maxZ: 50),
        ].map { slab($0, Self.yardColor, top: 0.08) }

        let glow = UnlitMaterial(color: UIColor(red: 1, green: 0.76, blue: 0.4, alpha: 1))
        func house(_ c: SIMD2<Float>, _ size: SIMD3<Float>, _ shade: CGFloat, facing: SIMD2<Float>) {
            boxes.addChild(Self.box(size, UIColor(red: shade, green: shade * 1.05, blue: shade * 1.3, alpha: 1), at: [c.x, size.y / 2, c.y]))
            boxes.addChild(Self.box([size.x + 0.3, 0.25, size.z + 0.3], UIColor(white: 0.75, alpha: 1), at: [c.x, size.y + 0.12, c.y]))
            let along = SIMD2<Float>(-facing.y, facing.x)
            let front = c + facing * (abs(dot(facing, [size.x, size.z])) / 2 + 0.02)
            for (n, shift) in [-1.6, 0, 1.6].enumerated() where (Int(c.x * 3 + c.y) + n) % 3 != 0 {
                let p = front + along * Float(shift)
                let w = Self.box(facing.x != 0 ? [0.05, 0.9, 0.8] : [0.8, 0.9, 0.05], .yellow, at: [p.x, 1.9, p.y])
                w.model?.materials = [glow]
                boxes.addChild(w)
            }
        }
        for (i, z) in stride(from: Float(-21), through: 21, by: 7).enumerated() {
            house([10.5, z], [4, 3.4 + Float(i % 3) * 0.9, 5.4], 0.2 + CGFloat(i % 2) * 0.05, facing: [-1, 0])
        }
        for (i, x) in [Float(-9), -2.5, 4].enumerated() {
            house([x, -22], [5.6, 4 + Float(i % 2) * 1.4, 4], 0.22, facing: [0, 1])
            house([x, 22], [5.6, 4 + Float((i + 1) % 2) * 1.2, 4], 0.22, facing: [0, -1])
        }
        for post in layout.lamps.prefix(StreetLamp.limit) {
            let head = post.head
            if post.hasPost {
                boxes.addChild(ShovelModel.limb([post.x, 0, post.z], [post.x, 4, post.z], 0.05, .darkGray))
                boxes.addChild(ShovelModel.limb([post.x, 4, post.z], [head.x, 4.1, head.z], 0.035, .darkGray))
                let bulb = Self.box([0.4, 0.1, 0.22], .white, at: [head.x, 4.05, head.z], corner: 0.04)
                bulb.model?.materials = [UnlitMaterial(color: UIColor(red: 1, green: 0.87, blue: 0.65, alpha: 1))]
                boxes.addChild(bulb)
            }
            let lamp = PointLight()
            lamp.light.color = Self.color(layout.light.lamp)
            lamp.light.intensity = (post.hasPost || (post.y ?? 0) > 3 ? 24000 : 9000) * layout.light.lampPower
            lamp.light.attenuationRadius = post.hasPost || (post.y ?? 0) > 3 ? 9 : 6
            lamp.position = head
            town.addChild(lamp)
        }
    }
}
