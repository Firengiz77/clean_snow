import Metal
import RealityKit
import UIKit

/// Yer səthinin şeyderləri (Ground.metal) və onların teksturaları.
@MainActor
final class GroundMaterial {
    private let streetBase: CustomMaterial
    private let yardBase: CustomMaterial

    private let paving: Float

    /// `isCobbled`: yol daş döşənib.
    init?(map: SnowColorMap, shade: TextureResource, isCobbled: Bool) {
        paving = isCobbled ? 1 : 0
        guard let library = MTLCreateSystemDefaultDevice()?.makeDefaultLibrary(),
              var street = try? CustomMaterial(surfaceShader: .init(named: "streetSurface", in: library), lightingModel: .lit),
              var yard = try? CustomMaterial(surfaceShader: .init(named: "yardSurface", in: library), lightingModel: .lit),
              let snow = SurfaceLibrary.detail("ground_snow"), let asphalt = SurfaceLibrary.detail("ground_asphalt"),
              let scratch = SurfaceLibrary.detail("ground_scratch"), let ice = SurfaceLibrary.detail("ground_ice") else { return nil }
        // Yuvaların adı şərtidir: hansının nə daşıdığı Ground.metal-da oxunur.
        street.baseColor.texture = .init(map.texture)
        street.custom.texture = .init(map.state)
        street.emissiveColor.texture = .init(map.ground)
        street.normal.texture = .init(snow)
        street.roughness.texture = .init(asphalt)
        street.metallic.texture = .init(scratch)
        street.ambientOcclusion.texture = .init(ice)
        street.specular.texture = .init(shade)
        yard.normal.texture = .init(snow)
        yard.specular.texture = .init(shade)
        if let air = SurfaceLibrary.air { yard.custom.texture = .init(air) }
        yard.baseColor.tint = StreetScene.yardColor
        streetBase = street
        yardBase = yard
    }

    /// Normal map-dən əvvəlki addımlarda nil.
    func street(visualStep: Int, quality: GraphicsQuality, dawn: Float = 0) -> CustomMaterial? { Self.tune(streetBase, visualStep, quality, dawn, paving) }
    func yard(visualStep: Int) -> CustomMaterial? { Self.tune(yardBase, visualStep, .high) }

    private static func tune(_ base: CustomMaterial, _ step: Int, _ quality: GraphicsQuality, _ dawn: Float = 0, _ paving: Float = 0) -> CustomMaterial? {
        guard step >= 4 else { return nil }
        var material = base
        material.custom.value = [Float(step), quality == .low ? 1 : 0, dawn, paving]
        return material
    }
}
