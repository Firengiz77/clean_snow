import RealityKit
import UIKit

/// Blender modellərinin materialları addım-addım zənginləşir. Material Blender-dəki adı ilə tanınır.
@MainActor
enum SurfaceLibrary {
    /// Modelin USDZ-dən gələn ilk materialları: addım geri qayıdanda bərpa olunur.
    /// Adlar ayrıca saxlanır, çünki material modelə yenidən yazılanda adını itirir.
    private struct Originals: Component {
        let materials: [(name: String?, material: any Material)]
    }

    private static var textures: [String: TextureResource] = [:]
    private static var cache: [String: any Material] = [:]

    /// Materialın naxışı (`step4.py`-dəki ad). Hamar səthlər (boya, şüşə, plastik) üçün nil.
    static func pattern(of name: String) -> String? {
        switch name {
        case "snow": "snow"
        case "brick", "brick_dark": "brick"
        case "wood", "wood_old", "siding", "trim", "door_a", "door_b": "wood"
        case "steel", "iron", "blade": "metal"
        case "glove", "cuff", "sleeve": "fabric"
        case "stone", "plaster", "roof": "stone"
        case "bark", "birch": "bark"
        case "needles", "leaves": "leaf"
        default: nil
        }
    }

    static func detail(_ name: String) -> TextureResource? { texture(name, .raw) }

    private static func texture(_ name: String, _ semantic: TextureResource.Semantic) -> TextureResource? {
        if let known = textures[name] { return known }
        do {
            let loaded = try TextureResource.load(named: name, in: .main, options: .init(semantic: semantic))
            textures[name] = loaded
            return loaded
        } catch {
            assertionFailure("Tekstura oxunmadı: \(name): \(error)")
            return nil
        }
    }

    /// Bütün alt modellərin materiallarını addıma uyğunlaşdırır.
    static func dress(_ entity: Entity, visualStep: Int) {
        if var model = entity.components[ModelComponent.self] {
            let originals = entity.components[Originals.self] ?? Originals(materials: model.materials.map { ($0.name, $0) })
            entity.components.set(originals)
            model.materials = originals.materials.map { dressed($0.material, name: $0.name, visualStep) }
            entity.components.set(model)
        }
        for child in entity.children { dress(child, visualStep: visualStep) }
    }

    private static func dressed(_ original: any Material, name: String?, _ step: Int) -> any Material {
        guard step >= 4, let name, var material = original as? PhysicallyBasedMaterial else { return original }
        let key = "\(name)-\(min(step, 5))"
        if let known = cache[key] { return known }
        if let pattern = pattern(of: name), let normal = texture(pattern + "_n", .normal) {
            material.normal = .init(texture: .init(normal))
        }
        cache[key] = material
        return material
    }
}
