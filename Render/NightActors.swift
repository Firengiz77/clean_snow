import RealityKit
import UIKit

/// Gecə boyu dəyişən əşyalar: dam qarı, itmiş əşyalar, səhər adamları.
@MainActor
final class NightActors {
    let root = Entity()
    private var roofs: [Entity] = []
    private var items: [LostItemKind: Entity] = [:]
    private var walkers: [Entity] = []
    private var nightID = -1

    /// VISUAL_STEP 2-dən sonra qar qatı maşının modelinə uyğun formadadır.
    private var isModelled: Bool { visualStep >= 2 }
    var visualStep = 0 { didSet { if visualStep != oldValue { dressItemsAndRoofs() } } }

    private func dressItemsAndRoofs() {
        for roof in roofs { SurfaceLibrary.dress(roof.children[1], visualStep: visualStep) }
        for item in items.values where item.children.count > 1 {
            item.children[0].isEnabled = !isModelled
            item.children[1].isEnabled = isModelled
            SurfaceLibrary.dress(item.children[1], visualStep: visualStep)
        }
    }

    /// Yeni əşya yarananda true qaytarır.
    @discardableResult
    func update(from session: GameSession) -> Bool {
        let before = (nightID, walkers.count)
        if nightID != session.nightID { rebuild(session) }
        for (entity, roof) in zip(roofs, session.roofs) {
            place(entity, roof)
            entity.children[0].isEnabled = !isModelled
            entity.children[1].isEnabled = isModelled
        }
        for item in session.items { items[item.kind]?.isEnabled = item.state == .found }
        updateWalkers(session)
        return before != (nightID, walkers.count)
    }

    private func rebuild(_ session: GameSession) {
        nightID = session.nightID
        root.children.removeAll()
        walkers = []
        let depth = session.rules.roofSnowDepth
        roofs = session.layout.cars.enumerated().map { i, car in
            let holder = Entity(), slab = Entity(), s = car.size
            let white = UIColor(red: 0.86, green: 0.91, blue: 1, alpha: 1)
            // Kapot, dam və baqaj: qat maşının formasını təkrarlayır, havada qalmır.
            slab.addChild(StreetScene.box([s.x * 0.9, depth, s.y * 0.54], white, at: [0, 1.35 + depth / 2, 0], corner: 0.06))
            for z: Float in [-1, 1] {
                slab.addChild(StreetScene.box([s.x * 0.96, depth, s.y * 0.23], white, at: [0, 0.85 + depth / 2, z * s.y * 0.38], corner: 0.06))
            }
            holder.addChild(slab)
            holder.addChild(ModelLibrary.clone(ModelLibrary.carSnow(i)) ?? slab.clone(recursive: true))
            root.addChild(holder)
            return holder
        }
        items = [:]
        for item in session.items {
            let entity = Entity()
            entity.addChild(Self.model(item.kind))
            if let model = ModelLibrary.clone(file: ModelLibrary.item(item.kind)) { entity.addChild(model) }
            entity.position = [item.position.x, 0.012, item.position.y]
            // Hər əşya başqa cür düşüb, amma ön tərəfi küçənin aşağısına yaxındır.
            entity.orientation = simd_quatf(angle: sin(item.position.x * 7 + item.position.y * 3) * 0.7, axis: [0, 1, 0])
            entity.isEnabled = false
            root.addChild(entity)
            items[item.kind] = entity
        }
        dressItemsAndRoofs()
    }

    private func place(_ entity: Entity, _ roof: RoofSnow) {
        let c = roof.car.center
        var position = SIMD3<Float>(c.x, 0, c.y)
        entity.isEnabled = roof.state != .landed
        if case .falling(let t) = roof.state {
            // Əvvəl yavaş sürüşür, kənara çatanda düşür.
            let side = roof.direction, reach = abs(dot(side, roof.car.size)) * (side.x != 0 ? 0.95 : 0.6)
            let slide = t * t
            position += [side.x * reach * slide, -1.3 * max(0, (t - 0.65) / 0.35) * max(0, (t - 0.65) / 0.35), side.y * reach * slide]
        }
        entity.position = position
    }

    private func updateWalkers(_ session: GameSession) {
        while walkers.count < session.walkers.count {
            let person = Self.person(walkers.count)
            root.addChild(person)
            walkers.append(person)
        }
        for (entity, walker) in zip(walkers, session.walkers) {
            let pose = walker.pose(session.rules)
            let turn = simd_quatf(angle: atan2(pose.heading.x, pose.heading.y), axis: [0, 1, 0])
            entity.orientation = turn * simd_quatf(angle: -pose.fall * .pi / 2, axis: [1, 0, 0])
            let step = pose.fall > 0 || walker.isDone(session.rules) ? 0 : abs(sin(walker.time * 8)) * 0.05
            // Uzananda bədənin yarı qalınlığı qədər qalxır ki, yerə girməsin.
            entity.position = [pose.position.x, step + pose.fall * 0.2, pose.position.y]
        }
    }

    private static func person(_ index: Int) -> Entity {
        let coats: [UIColor] = [.systemPurple, .systemGreen, .systemPink]
        let e = Entity()
        e.addChild(StreetScene.box([0.42, 0.7, 0.3], .darkGray, at: [0, 0.35, 0], corner: 0.05))
        e.addChild(StreetScene.box([0.56, 0.75, 0.36], coats[index % coats.count], at: [0, 1.05, 0], corner: 0.08))
        e.addChild(StreetScene.box([0.32, 0.32, 0.32], UIColor(red: 0.9, green: 0.72, blue: 0.6, alpha: 1), at: [0, 1.6, 0], corner: 0.1))
        return e
    }

    /// Yuxarıdan görünsün deyə əşyalar real ölçüsündən iridir.
    private static func model(_ kind: LostItemKind) -> Entity {
        let e = Entity()
        func add(_ size: SIMD3<Float>, _ color: UIColor, _ p: SIMD3<Float>) {
            let part = StreetScene.box(size, color, at: p, corner: 0.02)
            part.model?.materials = [UnlitMaterial(color: color)]
            e.addChild(part)
        }
        switch kind {
        case .key:
            add([0.2, 0.06, 0.2], .systemYellow, [0, 0.03, -0.15])
            add([0.07, 0.06, 0.35], .systemYellow, [0, 0.03, 0.1])
        case .glove:
            add([0.24, 0.1, 0.34], .systemRed, [0, 0.05, 0])
            add([0.1, 0.1, 0.16], .systemRed, [0.16, 0.05, 0.02])
        case .phone:
            add([0.24, 0.05, 0.44], .black, [0, 0.025, 0])
            add([0.2, 0.02, 0.38], .systemCyan, [0, 0.055, 0])
        case .ring:
            for a in [-1, 1] as [Float] {
                add([0.06, 0.08, 0.26], .systemYellow, [a * 0.1, 0.04, 0])
                add([0.26, 0.08, 0.06], .systemYellow, [0, 0.04, a * 0.1])
            }
            add([0.12, 0.12, 0.12], .white, [0, 0.08, -0.16])
        case .watch:
            add([0.2, 0.06, 0.2], .systemYellow, [0, 0.03, 0])
            add([0.15, 0.02, 0.15], .white, [0, 0.07, 0])
        case .wallet: add([0.27, 0.05, 0.19], .systemBrown, [0, 0.025, 0])
        case .scarf:
            add([0.14, 0.05, 0.3], .systemRed, [0, 0.025, -0.1])
            add([0.14, 0.05, 0.2], .white, [0.04, 0.025, 0.14])
        case .letter:
            add([0.32, 0.03, 0.22], .white, [0, 0.015, 0])
            add([0.06, 0.02, 0.06], .systemRed, [0, 0.035, 0])
        case .badge:
            add([0.26, 0.04, 0.26], .systemYellow, [0, 0.02, 0])
            add([0.16, 0.02, 0.16], .systemRed, [0, 0.05, 0])
        case .toy:
            add([0.3, 0.2, 0.26], .systemOrange, [0, 0.1, 0.08])
            add([0.22, 0.2, 0.2], .systemOrange, [0, 0.12, -0.14])
            add([0.08, 0.1, 0.08], .systemBrown, [-0.1, 0.22, -0.18])
            add([0.08, 0.1, 0.08], .systemBrown, [0.1, 0.22, -0.18])
        }
        return e
    }
}
