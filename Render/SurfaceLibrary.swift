import Metal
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
    /// VISUAL_STEP 9: dumanın rəngi (NightSky).
    static var air: TextureResource? { didSet { cache = cache.filter { !($0.value is CustomMaterial) } } }
    private static var cache: [String: any Material] = [:]

    /// Materialın naxışı (`step4.py`-dəki ad). Hamar səthlər (boya, şüşə, plastik) üçün nil.
    static func pattern(of name: String) -> String? {
        switch name {
        case "snow": "snow"
        case "brick", "brick_dark": "brick"
        case "wood", "wood_old", "siding", "trim", "door_a", "door_b": "wood"
        case "steel", "iron", "blade", "gold", "bronze": "metal"
        case "glove", "cuff", "sleeve", "cloth_red", "cloth_cream", "cloth_green", "fur": "fabric"
        case "stone", "plaster", "roof", "limestone", "plaster_white", "rock": "stone"
        case "bark", "birch": "bark"
        case "needles", "leaves": "leaf"
        default: nil
        }
    }

    /// VISUAL_STEP 5: səthin nədən olduğu. `roughness` `_r` teksturasına vurulur.
    struct Finish {
        var stains: String
        var roughness: Float
        var metallic: Float = 0
        var clearcoat: Float = 0
    }

    static func finish(of name: String) -> Finish? {
        switch name {
        case "window", "bulb", "curtain", "screen": nil   // işıq verənlər
        case "paint_red", "paint_teal", "paint_amber", "paint_orange": Finish(stains: "paint", roughness: 0.75, clearcoat: 1)
        case "glass": Finish(stains: "smooth", roughness: 0.14, clearcoat: 1)
        case "ice": Finish(stains: "smooth", roughness: 0.12, clearcoat: 1)
        case "headlight", "taillight": Finish(stains: "smooth", roughness: 0.2, clearcoat: 1)
        case "plastic", "bin_green": Finish(stains: "smooth", roughness: 0.75)
        case "plate": Finish(stains: "smooth", roughness: 0.6)
        case "rubber": Finish(stains: "smooth", roughness: 1.3)
        case "steel": Finish(stains: "metal", roughness: 0.5, metallic: 1)
        case "gold": Finish(stains: "metal", roughness: 0.45, metallic: 1)
        case "bronze": Finish(stains: "metal", roughness: 0.8, metallic: 0.8)
        case "leather": Finish(stains: "smooth", roughness: 0.9)
        case "paper": Finish(stains: "smooth", roughness: 1.2)
        case "bread": Finish(stains: "smooth", roughness: 1.1)
        case "sign_blue", "sign_red", "sign_teal": Finish(stains: "painted", roughness: 0.7, clearcoat: 0.2)
        case "iron": Finish(stains: "metal", roughness: 0.75, metallic: 0.6)
        case "blade": Finish(stains: "blade", roughness: 0.85, metallic: 1)
        case "door_a", "door_b": Finish(stains: "painted", roughness: 0.6, clearcoat: 0.3)
        case "wood": Finish(stains: "wood", roughness: 0.7)
        case "trim", "siding": Finish(stains: "painted", roughness: 0.95)
        default: pattern(of: name).map { Finish(stains: $0, roughness: 1) }
        }
    }

    static func detail(_ name: String) -> TextureResource? { texture(name, .raw) }

    static func picture(_ name: String) -> TextureResource? { texture(name, .color) }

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
    static func dress(_ entity: Entity, visualStep: Int, shade: String? = nil, isDark: Bool = false) {
        let isDark = isDark || entity.components.has(LightsOut.self)
        let shade = entity.components[BakedShade.self]?.texture ?? shade
        if var model = entity.components[ModelComponent.self] {
            let originals = entity.components[Originals.self] ?? Originals(materials: model.materials.map { ($0.name, $0) })
            entity.components.set(originals)
            model.materials = originals.materials.map { isDark && Self.lights.contains($0.name ?? "") ? Self.unlitPane : dressed($0.material, name: $0.name, visualStep, shade) }
            entity.components.set(model)
        }
        for child in entity.children { dress(child, visualStep: visualStep, shade: shade, isDark: isDark) }
    }

    private static let lights: Set<String> = ["window", "bulb", "curtain", "screen"]
    private static let unlitPane = SimpleMaterial(color: UIColor(red: 0.05, green: 0.07, blue: 0.13, alpha: 1), roughness: 0.35, isMetallic: false)

    private static func dressed(_ original: any Material, name: String?, _ step: Int, _ shade: String?) -> any Material {
        guard step >= 4, let name, var material = original as? PhysicallyBasedMaterial else { return original }
        if step >= 7, let shade { return shaded(original, name: name, step, shade) }
        let key = "\(name)-\(min(step, 5))"
        if let known = cache[key] { return known }
        if let pattern = pattern(of: name), let normal = texture(pattern + "_n", .normal) {
            material.normal = .init(texture: .init(normal))
        }
        if step >= 5, let finish = finish(of: name) { apply(finish, name: name, to: &material) }
        cache[key] = material
        return material
    }

    /// VISUAL_STEP 7: 5-ci addımın materialı `Model.metal` şeyderinə keçir, hazır AO oradadır.
    private static func shaded(_ original: any Material, name: String, _ step: Int, _ shade: String) -> any Material {
        let step = min(step, 9), key = "\(name)-\(step)-\(shade)"
        if let known = cache[key] { return known }
        guard let plain = dressed(original, name: name, 5, nil) as? PhysicallyBasedMaterial, let library, let ao = texture(shade, .raw),
              var material = try? CustomMaterial(from: plain, surfaceShader: .init(named: "modelSurface", in: library)) else { return original }
        material.ambientOcclusion.texture = .init(ao)
        if let air { material.custom.texture = .init(air) }
        let isLit = finish(of: name) == nil
        let has = (plain.normal.texture == nil ? 0 : 1) + (plain.metallic.texture == nil ? 0 : 2) + (plain.clearcoatRoughness.texture == nil ? 0 : 4)
        material.custom.value = [Float(step), isLit ? max(plain.emissiveIntensity, 0.01) : 0, Float(has), 0]
        cache[key] = material
        return material
    }

    private static let library = MTLCreateSystemDefaultDevice()?.makeDefaultLibrary()

    private static func apply(_ finish: Finish, name: String, to material: inout PhysicallyBasedMaterial) {
        guard let color = texture(finish.stains + "_c", .color), let rough = texture(finish.stains + "_r", .raw) else { return }
        // Tiyənin teksturasında boya ilə polad bir yerdədir, ona görə rəng ondan gəlir.
        let tint = finish.stains == "blade" ? .white : material.baseColor.tint
        material.baseColor = .init(tint: tint, texture: .init(color))
        material.roughness = .init(scale: finish.roughness, texture: .init(rough))
        if finish.stains == "blade", let bare = texture("blade_m", .raw) {
            material.metallic = .init(scale: 1, texture: .init(bare))
        } else {
            material.metallic = .init(floatLiteral: finish.metallic)
        }
        if finish.clearcoat > 0 {
            material.clearcoat = .init(floatLiteral: finish.clearcoat)
            if finish.stains == "paint", let coat = texture("paint_coat_r", .raw) {
                material.clearcoatRoughness = .init(scale: 1, texture: .init(coat))
            } else {
                material.clearcoatRoughness = 0.06
            }
        }
    }
}
