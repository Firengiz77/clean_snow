import RealityKit
import UIKit

/// Kürək və onu tutan əllər. Yerli -z irəlidir, mərkəz tiyənin ön kənarıdır,
/// oyunçunun gözü (0, 1.65, bodyReach) nöqtəsindədir.
@MainActor
final class ShovelModel {
    let root = Entity()
    /// Yuxarıdan baxanda bədən görünmür, ona görə qollar gizlədilir.
    let arms = Entity()
    private let boxes = Entity()
    private let boxArms = Entity()
    private let model = Entity()
    private var modelArms: Entity?

    private static let handleStart = SIMD3<Float>(0, 0.14, 0.08)
    private static let handleEnd = SIMD3<Float>(0.03, 0.93, 1.2)

    init(bodyReach: Float) {
        let steel = UIColor(red: 0.12, green: 0.34, blue: 0.62, alpha: 1)
        boxes.addChild(StreetScene.box([1.6, 0.42, 0.04], steel, at: [0, 0.21, 0.04], corner: 0.015))
        boxes.addChild(StreetScene.box([1.6, 0.05, 0.07], UIColor(white: 0.75, alpha: 1), at: [0, 0.025, 0.035], corner: 0.01))
        boxes.addChild(StreetScene.box([1.6, 0.04, 0.09], steel, at: [0, 0.42, 0.05], corner: 0.015))
        for x: Float in [-0.5, 0.5] {
            boxes.addChild(Self.limb([x, 0.3, 0.06], point(0.16), 0.014, .darkGray))
        }
        boxes.addChild(Self.limb(Self.handleStart, Self.handleEnd, 0.024, UIColor(red: 0.5, green: 0.32, blue: 0.17, alpha: 1)))
        boxes.addChild(Self.limb(Self.handleEnd + [-0.07, 0, 0], Self.handleEnd + [0.07, 0, 0], 0.018, UIColor(white: 0.1, alpha: 1)))

        // Sol əl sapın ortasında, sağ əl ucunda.
        addArm(hand: point(0.4), shoulder: [-0.34, 1.25, bodyReach + 0.05], isLeft: true)
        addArm(hand: point(0.94), shoulder: [0.4, 1.2, bodyReach + 0.1], isLeft: false)
        root.addChild(boxes)
        root.addChild(model)
        root.addChild(arms)
        arms.addChild(boxArms)
        if let shovel = ModelLibrary.clone(.shovel), let hands = ModelLibrary.clone(.arms) {
            model.addChild(shovel)
            arms.addChild(hands)
            modelArms = hands
        }
        apply(isModelled: false)
    }

    func apply(isModelled: Bool) {
        let usesModel = isModelled && modelArms != nil
        boxes.isEnabled = !usesModel
        boxArms.isEnabled = !usesModel
        model.isEnabled = usesModel
        modelArms?.isEnabled = usesModel
    }

    private func point(_ t: Float) -> SIMD3<Float> { simd_mix(Self.handleStart, Self.handleEnd, SIMD3(repeating: t)) }

    static func limb(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ radius: Float, _ color: UIColor) -> ModelEntity {
        let e = ModelEntity(mesh: .generateCylinder(height: distance(a, b), radius: radius),
                            materials: [SimpleMaterial(color: color, roughness: 0.85, isMetallic: false)])
        e.position = (a + b) / 2
        e.orientation = simd_quatf(from: [0, 1, 0], to: normalize(b - a))
        return e
    }

    private static func ball(_ p: SIMD3<Float>, _ radius: Float, _ color: UIColor) -> ModelEntity {
        let e = ModelEntity(mesh: .generateSphere(radius: radius), materials: [SimpleMaterial(color: color, roughness: 0.85, isMetallic: false)])
        e.position = p
        return e
    }

    /// Əlcəkli əl: ovuc sapın üstündə, dörd barmaq sapı dolayır, baş barmaq içəridən.
    private func addArm(hand: SIMD3<Float>, shoulder: SIMD3<Float>, isLeft: Bool) {
        let glove = UIColor(red: 0.62, green: 0.16, blue: 0.13, alpha: 1)
        let cuff = UIColor(red: 0.88, green: 0.85, blue: 0.78, alpha: 1)
        let sleeve = UIColor(red: 0.16, green: 0.24, blue: 0.36, alpha: 1)
        let along = normalize(Self.handleEnd - Self.handleStart)
        let out = SIMD3<Float>(isLeft ? -1 : 1, 0, 0)
        let up = normalize(cross(along, [1, 0, 0])) * (cross(along, SIMD3<Float>(1, 0, 0)).y < 0 ? -1 : 1)

        let palm = StreetScene.box([0.075, 0.05, 0.12], glove, at: hand + up * 0.045 + out * 0.028, corner: 0.022)
        palm.orientation = simd_quatf(from: [0, 0, 1], to: along)
        boxArms.addChild(palm)
        for i in 0..<4 {
            let base = hand + along * (Float(i) * 0.031 - 0.047)
            let knuckle = base + up * 0.05 - out * 0.008
            let middle = base + up * 0.022 - out * 0.047
            let tip = base - up * 0.03 - out * 0.03
            boxArms.addChild(Self.limb(knuckle, middle, 0.0165, glove))
            boxArms.addChild(Self.limb(middle, tip, 0.0155, glove))
            for (p, r) in [(knuckle, 0.0175), (middle, 0.0165), (tip, 0.0155)] as [(SIMD3<Float>, Float)] { boxArms.addChild(Self.ball(p, r, glove)) }
        }
        let thumbBase = hand + up * 0.03 + out * 0.045 - along * 0.035
        let thumbTip = hand + up * 0.036 - along * 0.095
        boxArms.addChild(Self.limb(thumbBase, thumbTip, 0.018, glove))
        boxArms.addChild(Self.ball(thumbTip, 0.018, glove))

        let wrist = hand + up * 0.05 + out * 0.05 + along * 0.06
        let elbowGoal = simd_mix(wrist, shoulder, SIMD3(repeating: 0.5)) + out * 0.2 - [0, 0.16, 0]
        let toShoulder = normalize(elbowGoal - wrist)
        let cuffEnd = wrist + toShoulder * 0.09
        boxArms.addChild(Self.limb(wrist - toShoulder * 0.05, wrist + toShoulder * 0.03, 0.03, glove))
        boxArms.addChild(Self.limb(wrist + toShoulder * 0.015, cuffEnd, 0.04, cuff))
        // Dirsək bayıra və aşağı bükülür.
        let elbow = elbowGoal
        boxArms.addChild(Self.limb(cuffEnd - toShoulder * 0.01, elbow, 0.044, sleeve))
        boxArms.addChild(Self.ball(elbow, 0.048, sleeve))
        boxArms.addChild(Self.limb(elbow, shoulder, 0.052, sleeve))
    }
}
