import Foundation
import simd

/// Menyunun bölmələri: kamera həmin əşyanın yanına gedir, panel aşağıda açılır. RealityKit-dən asılı deyil.
extension MenuStage {
    enum Section: String, CaseIterable, Sendable {
        case tools, collection, settings, nights

        var spot: Spot? {
            switch self {
            case .tools: .tools
            case .collection: .collection
            case .settings: .settings
            case .nights: nil
            }
        }
    }

    /// Kamera `target`-ə `distance` metrdən baxır, hədəf ekranın yuxarıdan `height` payında görünür: aşağısı panelindir.
    private static func look(at target: SIMD3<Float>, from back: SIMD3<Float>, distance: Float, height: Float, fov: Float) -> ViewPose {
        let forward = -normalize(back), right = normalize(cross(forward, [0, 1, 0])), up = cross(right, forward)
        return ViewPose(eye: target - forward * distance - up * ((0.5 - height) * 2 * tan(fov * .pi / 360) * distance), forward: forward, fovDegrees: fov)
    }

    static func pose(of section: Section) -> ViewPose {
        func turned(_ v: SIMD3<Float>, _ yaw: Float) -> SIMD3<Float> { simd_quatf(angle: yaw, axis: [0, 1, 0]).act(v) }
        switch section {
        case .tools: return look(at: world([0, 1.0, -0.4], of: .tools), from: turned([0, 0.08, 1], Spot.tools.place.yaw), distance: 3.5, height: 0.42, fov: 60)
        case .collection: return look(at: world([0, 0.42, 0], of: .collection), from: turned([0, 1.45, 1], Spot.collection.place.yaw), distance: 2.85, height: 0.40, fov: 50)
        case .settings: return look(at: world([0, 1.15, 0.2], of: .settings), from: turned([0, 0.12, 1], -0.62), distance: 2.5, height: 0.27, fov: 50)
        case .nights: return look(at: [0, 0.25, townCenter], from: [0, 1.3, 1], distance: 4.6, height: 0.33, fov: 60)
        }
    }

    /// Əşyanın öz ölçüsündəki nöqtənin dünyadakı yeri.
    static func world(_ p: SIMD3<Float>, of spot: Spot) -> SIMD3<Float> {
        spot.place.at + simd_quatf(angle: spot.place.yaw, axis: [0, 1, 0]).act(p) * spot.place.scale
    }

    /// Qarajda alətin asıldığı yer: ortası, qarajın öz ölçüsü ilə. İki sıra, iki sütun.
    static func hook(_ tool: Tool) -> SIMD3<Float> {
        let i = Tool.allCases.firstIndex(of: tool) ?? 0
        return [i % 2 == 0 ? -0.40 : 0.40, i < 2 ? 1.0 : 0.42, -0.42]
    }
    static let hookSize = SIMD2<Float>(0.72, 0.46)

    /// Qutuda əşyanın xanası, qutunun öz ölçüsü ilə: beş sütun, iki sıra.
    static func cell(_ kind: LostItemKind) -> SIMD3<Float> {
        let i = LostItemKind.allCases.firstIndex(of: kind) ?? 0
        return [(Float(i % 5) - 2) * 0.178, 0.445, i < 5 ? -0.115 : 0.115]
    }
    static let cellSize = SIMD2<Float>(0.15, 0.19)

    /// Gecələrin şəhərciyi: evlər ilanvari yolun iki yanındadır, birinci gecə qabaqdadır. Əsas menyuda kameranın altında qalır.
    static let townCenter: Float = 21.1
    static let townGround: Float = 0.08
    static let houseWidth: Float = 0.52

    static func house(_ number: Int) -> SIMD3<Float> {
        [number % 2 == 1 ? -0.39 : 0.39, townGround, townCenter + 1.32 - Float(number - 1) * 0.31]
    }

    /// Hər gecənin küçəsini tanıdan bina və modelin eni, metr.
    static func model(of street: Street) -> (name: String, width: Float) {
        switch street {
        case .old, .quiet: ("house_brick", 9.8)
        case .bakery: ("house_bakery", 9.8)
        case .school: ("school", 12.2)
        case .hospital: ("hospital", 12.2)
        case .bazaar: ("stall_a", 3.2)
        case .park: ("gazebo", 3.4)
        case .fuel: ("fuel_shop", 9.9)
        case .oldtown: ("house_stone_a", 9.8)
        case .village: ("chalet_a", 6.6)
        case .square: ("town_hall", 12.2)
        }
    }

    /// Nöqtənin ekrandakı yeri, 0...1.
    static func screen(_ p: SIMD3<Float>, in section: Section, aspect: Float) -> SIMD2<Float> { project(p, pose: pose(of: section), aspect: aspect) }
}

/// Menyunun səhnəsinin göstərməli olduğu hər şey: irəliləyişdən və seçimdən hesablanır.
struct MenuShelf: Equatable, Sendable {
    struct Night: Equatable, Sendable {
        var number: Int
        var street: Street
        /// Bitən gecənin evi işıqlıdır, qalanı qaranlıqdır.
        var isDone: Bool
    }

    var section: MenuStage.Section?
    var tool = Tool.shovel
    var found: Set<LostItemKind> = []
    var item: LostItemKind?
    var nights: [Night] = []
    var night = 1
}
