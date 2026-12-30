import RealityKit
import UIKit

/// Qarajdakı alətlər və qutudakı əşyalar. Bölmə açılanda bəzək vəziyyətindən öz yerinə keçir.
@MainActor
final class MenuExhibits {
    private struct Pose { var at: SIMD3<Float>, scale: Float, turn: simd_quatf }
    private struct Exhibit { let entity: Entity; let rest: Pose?; let shown: Pose; var open: Float = 0; var lift: Float = 0 }

    private var tools: [Tool: Exhibit] = [:]
    private var items: [LostItemKind: Exhibit] = [:]
    private var mounds: [LostItemKind: Entity] = [:]
    private var time: Float = 0
    /// Alətlərə qabaqdan düşən işıq, yalnız qaraj açıq olanda.
    private let glow = PointLight()

    init(garage: Entity, chest: Entity) {
        (glow.light.color, glow.light.intensity, glow.light.attenuationRadius) = (UIColor(red: 1, green: 0.9, blue: 0.76, alpha: 1), 0, 2.6)
        glow.position = [0.1, 1.35, 0.75]
        garage.addChild(glow)
        let lean = simd_quatf(angle: .pi / -2 + 0.12, axis: [1, 0, 0])
        let leaning: [Tool: Pose] = [
            .shovel: Pose(at: [-0.36, 0.08, -0.62], scale: 0.62, turn: simd_quatf(angle: 0.25, axis: [0, 1, 0]) * lean),
            .breaker: Pose(at: [0.42, 0.08, -0.62], scale: 0.62, turn: simd_quatf(angle: -0.2, axis: [0, 1, 0]) * lean),
        ]
        for tool in Tool.allCases {
            guard let model = ModelLibrary.clone(ModelLibrary.tool(tool).body) else { continue }
            let e = Entity()
            e.addChild(model)
            if tool == .blower, let chute = ModelLibrary.clone(.chute) { e.addChild(chute) }
            // Sapı yuxarı durur.
            let box = e.visualBounds(relativeTo: e), turn = simd_quatf(angle: -0.9, axis: [1, 0, 0]), size = MenuStage.hookSize
            let scale = min(size.x / box.extents.x, size.y / (box.extents.z * sin(0.9) + box.extents.y * cos(0.9)))
            let shown = Pose(at: MenuStage.hook(tool) - turn.act(box.center) * scale, scale: scale, turn: turn)
            garage.addChild(e)
            tools[tool] = Exhibit(entity: e, rest: leaning[tool], shown: shown)
        }

        func resting(_ at: SIMD3<Float>, _ scale: Float, tilt: Float = 0.75) -> Pose {
            Pose(at: at, scale: scale, turn: simd_quatf(angle: tilt, axis: [1, 0, 0]) * simd_quatf(angle: at.x * 2, axis: [0, 1, 0]))
        }
        let decor: [LostItemKind: Pose] = [.toy: resting([-0.27, 0.37, -0.05], 0.9, tilt: 0), .watch: resting([0.05, 0.42, 0.06], 1.0),
                                           .key: resting([0.3, 0.42, 0.08], 0.9), .glove: resting([0.24, 0.42, -0.12], 0.8)]
        let round = MeshResource.generateSphere(radius: 0.075)
        let white = SimpleMaterial(color: UIColor(red: 0.78, green: 0.85, blue: 0.96, alpha: 1), roughness: 1, isMetallic: false)
        for kind in LostItemKind.allCases {
            let cell = MenuStage.cell(kind)
            let mound = Entity(), n = Float(MenuStage.cell(kind).x * 40)
            for (k, size) in [Float(1), 0.7, 0.55].enumerated() {
                let lump = ModelEntity(mesh: round, materials: [white]), a = n + Float(k) * 2.4
                lump.scale = [size, size * 0.75, size * 0.9]
                lump.position = k == 0 ? .zero : [cos(a) * 0.045, -0.004, sin(a) * 0.04]
                mound.addChild(lump)
            }
            mound.position = cell - [0, 0.035, 0]
            chest.addChild(mound)
            mounds[kind] = mound
            guard let model = ModelLibrary.clone(file: ModelLibrary.item(kind)) else { continue }
            let e = Entity()
            e.addChild(model)
            let box = e.visualBounds(relativeTo: e), size = MenuStage.cellSize, turn = simd_quatf(angle: 0.35, axis: [1, 0, 0])
            let scale = min(size.x / box.extents.x, size.y / box.extents.z)
            chest.addChild(e)
            items[kind] = Exhibit(entity: e, rest: decor[kind], shown: Pose(at: cell - turn.act(box.center) * scale, scale: scale, turn: turn))
        }
        update(dt: 1, shelf: MenuShelf(), isStill: true)
    }

    func update(dt: Float, shelf: MenuShelf, isStill: Bool) {
        time += isStill ? 0 : dt
        let speed = isStill ? 1 : 1 - exp(-dt / 0.22)
        glow.light.intensity += ((shelf.section == .tools ? 5200 : 0) - glow.light.intensity) * speed
        glow.isEnabled = glow.light.intensity > 20
        for tool in tools.keys {
            let isPicked = shelf.section == .tools && shelf.tool == tool
            move(&tools[tool]!, isOpen: shelf.section == .tools, isThere: true, isPicked: isPicked, speed: speed, rise: [0, 0.02, 0.2], grow: 0.14)
        }
        for kind in items.keys {
            let isOpen = shelf.section == .collection, isFound = shelf.found.contains(kind)
            move(&items[kind]!, isOpen: isOpen, isThere: isFound, isPicked: isOpen && shelf.item == kind, speed: speed, rise: [0, 0.11, 0.03], grow: 0.35)
            guard let mound = mounds[kind] else { continue }
            let goal: Float = isOpen && !isFound ? (shelf.item == kind ? 1.18 : 1) : 0
            let size = mound.scale.x + (goal - mound.scale.x) * speed
            mound.isEnabled = size > 0.02
            mound.scale = [max(size, 0.001), max(size * 0.62, 0.001), max(size, 0.001)]
        }
    }

    private func move(_ x: inout Exhibit, isOpen: Bool, isThere: Bool, isPicked: Bool, speed: Float, rise: SIMD3<Float>, grow: Float) {
        x.open += ((isOpen ? 1 : 0) - x.open) * speed
        x.lift += ((isPicked ? 1 : 0) - x.lift) * speed
        // Bəzəkdə olmayan əşya yerindəcə böyüyür, tapılmayan isə kiçilib yox olur.
        let hidden = Pose(at: x.shown.at, scale: 0, turn: x.shown.turn)
        let from = x.rest ?? hidden, to = isThere ? x.shown : Pose(at: from.at, scale: 0, turn: from.turn), k = x.open
        let scale = (from.scale + (to.scale - from.scale) * k) * (1 + grow * x.lift)
        x.entity.isEnabled = scale > 0.02
        x.entity.position = simd_mix(from.at, to.at, SIMD3(repeating: k)) + rise * x.lift
        x.entity.scale = SIMD3(repeating: max(scale, 0.001))
        x.entity.orientation = simd_quatf(angle: sin(time * 1.1) * 0.16 * x.lift, axis: [0, 1, 0]) * simd_slerp(from.turn, to.turn, k)
    }
}

/// Gecələrin şəhərciyi: hər gecənin küçəsini tanıdan kiçik bina. Yalnız ilk dəfə açılanda qurulur.
@MainActor
final class MenuTown {
    let root = Entity()
    private var houses: [Int: Entity] = [:]
    private var lit: [Int: Bool] = [:]
    private var isLoading = false
    /// Yeni model əlavə olunub: göyün işığı və materiallar ona da verilməlidir.
    private(set) var isDirty = false
    private let lamp = PointLight()

    init() {
        (lamp.light.color, lamp.light.intensity, lamp.light.attenuationRadius) = (UIColor(red: 1, green: 0.76, blue: 0.46, alpha: 1), 1100, 0.9)
        root.addChild(lamp)
        root.isEnabled = false
    }

    func load(_ nights: [MenuShelf.Night]) {
        guard !isLoading, houses.isEmpty, !nights.isEmpty else { return }
        isLoading = true
        Task {
            for night in nights { await ModelLibrary.warm(file: MenuStage.model(of: night.street).name) }
            for night in nights { build(night) }
            path(nights.count)
            isDirty = true
        }
    }

    private func build(_ night: MenuShelf.Night) {
        let spec = MenuStage.model(of: night.street), holder = Entity(), scale = MenuStage.houseWidth / spec.width
        guard let model = ModelLibrary.clone(file: spec.name) else { return }
        model.scale *= scale
        // Modelin üzü +x-ə baxır, burada oyunçuya dönür.
        model.orientation = simd_quatf(angle: -.pi / 2, axis: [0, 1, 0]) * model.orientation
        holder.addChild(model)
        let box = model.visualBounds(relativeTo: holder)
        model.position -= [box.center.x, 0, box.center.z]
        holder.position = MenuStage.house(night.number)
        root.addChild(holder)
        houses[night.number] = holder
    }

    /// Evlərin arasında təmizlənmiş cığır.
    private func path(_ count: Int) {
        let stone = SimpleMaterial(color: UIColor(red: 0.16, green: 0.2, blue: 0.3, alpha: 1), roughness: 0.9, isMetallic: false)
        let mesh = MeshResource.generateCylinder(height: 0.012, radius: 0.026)
        for n in 1..<max(count, 1) {
            let a = MenuStage.house(n) + [0, 0, 0.22], b = MenuStage.house(n + 1) + [0, 0, 0.22]
            for k in 1..<7 {
                let t = Float(k) / 7, e = ModelEntity(mesh: mesh, materials: [stone])
                e.position = simd_mix(a, b, SIMD3(repeating: t)) + [0, 0.002, 0.035 * sin(t * 2 * .pi)]
                root.addChild(e)
            }
        }
    }

    func update(shelf: MenuShelf, visualStep: Int) {
        for night in shelf.nights where houses[night.number] != nil && lit[night.number] != night.isDone {
            guard let house = houses[night.number] else { continue }
            lit[night.number] = night.isDone
            if night.isDone { house.components.remove(LightsOut.self) } else { house.components.set(LightsOut()) }
            SurfaceLibrary.dress(house, visualStep: visualStep)
        }
        lamp.position = MenuStage.house(shelf.night) + [0, 0.24, 0.32]
    }

    func takeDirty() -> Bool {
        defer { isDirty = false }
        return isDirty
    }
}
