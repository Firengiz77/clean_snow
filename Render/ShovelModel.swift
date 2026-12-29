import RealityKit
import UIKit

/// Kürək və onu tutan əllər. Yerli -z irəlidir, mərkəz tiyənin ön kənarıdır,
/// oyunçunun gözü (0, 1.65, bodyReach) nöqtəsindədir.
@MainActor
final class ShovelModel {
    let root = Entity()
    /// Yuxarıdan baxanda bədən görünmür, ona görə qollar gizlədilir.
    let arms = Entity()
    private var boxes = Entity()
    private let boxArms = Entity()
    private var model = Entity()
    private var modelArms: Entity?
    /// Qarüfürənin dönən borusu və onun oxu.
    private let chute = Entity()
    private var chuteAngle: Float = 0
    private(set) var tool: Tool?
    private var isModelled = false

    private static let handleStart = SIMD3<Float>(0, 0.14, 0.08)
    private static let handleEnd = SIMD3<Float>(0.03, 0.93, 1.2)

    init(bodyReach: Float) {
        // Sol əl sapın ortasında, sağ əl ucunda.
        addArm(hand: point(0.4), shoulder: [-0.34, 1.25, bodyReach + 0.05], isLeft: true)
        addArm(hand: point(0.94), shoulder: [0.4, 1.2, bodyReach + 0.1], isLeft: false)
        root.addChild(arms)
        arms.addChild(boxArms)
        chute.position = [0, 0, 0.24]
        show(.shovel)
    }

    /// Əldəki aləti dəyişir. Dəyişibsə true qaytarır: yeni model işıq və material istəyir.
    @discardableResult
    func show(_ tool: Tool) -> Bool {
        guard tool != self.tool else { return false }
        self.tool = tool
        boxes.removeFromParent()
        model.removeFromParent()
        modelArms?.removeFromParent()
        chute.children.removeAll()
        chute.removeFromParent()
        boxes = Self.makeBoxes(tool)
        model = Entity()
        root.addChild(boxes)
        root.addChild(model)
        let names = ModelLibrary.tool(tool)
        if let body = ModelLibrary.clone(names.body), let hands = ModelLibrary.clone(names.arms) {
            model.addChild(body)
            if tool == .blower, let pipe = ModelLibrary.clone(.chute) {
                chute.addChild(pipe)
                model.addChild(chute)
            }
            arms.addChild(hands)
            modelArms = hands
        } else {
            modelArms = nil
        }
        apply(isModelled: isModelled)
        return true
    }

    /// Borunun ağzı `heading`-ə baxan alətdə `target` nöqtəsinə tərəf yumşaq dönür.
    func aim(at target: SIMD2<Float>, from p: SIMD2<Float>, heading: SIMD2<Float>, dt: Float) {
        guard tool == .blower else { return }
        let d = target - p, right = SIMD2<Float>(-heading.y, heading.x)
        // Boru modeldə +z-ə (oyunçuya) baxır.
        let goal = atan2(dot(d, right), -dot(d, heading))
        let turn = atan2(sin(goal - chuteAngle), cos(goal - chuteAngle))
        chuteAngle += turn * (1 - exp(-dt / 0.18))
        chute.orientation = simd_quatf(angle: chuteAngle, axis: [0, 1, 0])
    }

    /// Borunun ağzının dünyadakı yeri.
    var mouth: SIMD3<Float> { chute.convert(position: [0, 0.97, 0.22], to: nil) }

    /// Qaldırılanda alətin yerdən hündürlüyü: qarüfürən yalnız burnunu qaldırır.
    var raise: Float { tool == .blower ? 0.07 : 0.3 }

    func apply(isModelled: Bool) {
        self.isModelled = isModelled
        let usesModel = isModelled && modelArms != nil
        boxes.isEnabled = !usesModel
        boxArms.isEnabled = !usesModel
        model.isEnabled = usesModel
        modelArms?.isEnabled = usesModel
    }

    /// VISUAL_STEP 0-1.
    private static func makeBoxes(_ tool: Tool) -> Entity {
        let boxes = Entity(), w = tool.config.bladeWidth
        let color = switch tool {
        case .shovel: UIColor(red: 0.12, green: 0.34, blue: 0.62, alpha: 1)
        case .wide: UIColor(white: 0.55, alpha: 1)
        case .breaker: UIColor(red: 0.55, green: 0.1, blue: 0.08, alpha: 1)
        case .blower: UIColor(red: 0.85, green: 0.35, blue: 0.08, alpha: 1)
        }
        boxes.addChild(StreetScene.box([w, 0.42, 0.04], color, at: [0, 0.21, 0.04], corner: 0.015))
        boxes.addChild(StreetScene.box([w, 0.05, 0.07], UIColor(white: 0.75, alpha: 1), at: [0, 0.025, 0.035], corner: 0.01))
        boxes.addChild(StreetScene.box([w, 0.04, 0.09], color, at: [0, 0.42, 0.05], corner: 0.015))
        for side: Float in [-1, 1] {
            boxes.addChild(limb([side * w * 0.31, 0.3, 0.06], simd_mix(handleStart, handleEnd, SIMD3(repeating: 0.16)), 0.014, .darkGray))
        }
        if tool == .blower {
            boxes.addChild(StreetScene.box([w, 0.5, 0.36], color, at: [0, 0.26, 0.2], corner: 0.03))
            boxes.addChild(StreetScene.box([0.4, 0.5, 0.3], .darkGray, at: [0, 0.4, 0.62], corner: 0.03))
        }
        boxes.addChild(limb(handleStart, handleEnd, 0.024, UIColor(red: 0.5, green: 0.32, blue: 0.17, alpha: 1)))
        boxes.addChild(limb(handleEnd + [-0.07, 0, 0], handleEnd + [0.07, 0, 0], 0.018, UIColor(white: 0.1, alpha: 1)))
        return boxes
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
