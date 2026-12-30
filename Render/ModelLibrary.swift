import RealityKit
import Foundation

/// `tools/blender` skriptlərinin yaratdığı USDZ modelləri. Hər biri bir dəfə oxunur, sonra surəti çıxarılır.
@MainActor
enum ModelLibrary {
    enum Name: String, CaseIterable {
        case carSedan = "car_sedan", carHatch = "car_hatch", carWagon = "car_wagon"
        case carSedanSnow = "car_sedan_snow", carHatchSnow = "car_hatch_snow", carWagonSnow = "car_wagon_snow"
        case houseBrick = "house_brick", houseSiding = "house_siding", housePlaster = "house_plaster"
        case lamp, shovel, arms
        case menuTitle = "menu_title", menuSign = "menu_sign", menuGarage = "menu_garage", menuChest = "menu_chest", menuMailbox = "menu_mailbox"
        case wide = "tool_wide", breaker = "tool_breaker", blower = "tool_blower", chute = "tool_blower_chute", blowerArms = "arms_blower"
    }

    private static var cache: [String: Entity] = [:]

    static func car(_ i: Int) -> Name { [.carSedan, .carHatch, .carWagon][i % 3] }
    static func carSnow(_ i: Int) -> Name { [.carSedanSnow, .carHatchSnow, .carWagonSnow][i % 3] }

    /// Step 3 qəlibləri: tree_a, tree_b, ...
    static func prop(_ kind: PropKind, _ template: Int) -> String {
        kind.rawValue + "_" + ["a", "b", "c", "d", "e"][template]
    }

    /// Alətin modeli və onu tutan əllər.
    static func tool(_ tool: Tool) -> (body: Name, arms: Name) {
        switch tool {
        case .shovel: (.shovel, .arms)
        case .wide: (.wide, .arms)
        case .breaker: (.breaker, .arms)
        case .blower: (.blower, .blowerArms)
        }
    }

    static func item(_ kind: LostItemKind) -> String { "item_" + kind.rawValue }

    /// Modeli oyunu dayandırmadan əvvəlcədən oxuyur.
    static func warm(_ name: Name) async { await warm(file: name.rawValue) }

    static func warm(file name: String) async {
        guard cache[name] == nil, let loaded = try? await Entity(named: name, in: .main) else { return }
        if cache[name] == nil { cache[name] = loaded }
    }

    static func clone(_ name: Name) -> Entity? { clone(file: name.rawValue) }

    static func clone(file name: String) -> Entity? {
        if cache[name] == nil {
            do {
                cache[name] = try Entity.load(named: name, in: .main)
            } catch {
                assertionFailure("Model oxunmadı: \(name): \(error)")
            }
        }
        let copy = cache[name]?.clone(recursive: true)
        copy?.components.set(BakedShade(texture: "ao_" + name))
        return copy
    }
}

/// İçində işıq yanmayan bina: pəncərələri qaranlıqdır.
struct LightsOut: Component {}

/// Modelin hazır AO teksturasının adı (VISUAL_STEP 7).
struct BakedShade: Component {
    let texture: String
}
