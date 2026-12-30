import CoreGraphics
import ImageIO
import Metal
import RealityKit
import UIKit

/// VISUAL_STEP 8: qarlı gecə göyü. Görünən göy, səhnənin işığı və əks olunan mənzərə eyni panoramadandır (`tools/blender/step8.py`).
/// 07:00-a yaxın hər üçü birlikdə səhərə keçir.
@MainActor
final class NightSky {
    let root = Entity()
    private let dome: ModelEntity
    private var material: CustomMaterial?
    private let probe = Entity()
    private var lights: (night: EnvironmentResource, dawn: EnvironmentResource)?
    private var isOn = false
    private var step = 0
    /// VISUAL_STEP 9: üfüqün 64 hissəyə bölünmüş rəngi, dumanın rəngi buradandır.
    private let air: GridTexture?
    private let bands: [SIMD4<UInt8>]
    private var dawn: Float = -1
    private var exposure: Float = 0

    /// İşığın gücü, 2-nin qüvvəti.
    static let nightExponent: Float = 2.1
    static let dawnExponent: Float = 2.0

    init() {
        let queue = MTLCreateSystemDefaultDevice()?.makeCommandQueue()
        air = queue.flatMap { GridTexture(columns: Self.airColumns, rows: 2, format: .rgba8Unorm_srgb, queue: $0) }
        bands = Self.airBands()
        SurfaceLibrary.air = air?.texture
        dome = ModelEntity(mesh: .generateSphere(radius: 150), materials: [])
        dome.components.set(DynamicLightShadowComponent(castsShadow: false))
        root.addChild(dome)
        root.addChild(probe)
        root.isEnabled = false
        guard let library = MTLCreateSystemDefaultDevice()?.makeDefaultLibrary(),
              let night = SurfaceLibrary.picture("sky_night_view"), let morning = SurfaceLibrary.picture("sky_dawn_view"),
              var material = try? CustomMaterial(surfaceShader: .init(named: "skySurface", in: library), lightingModel: .unlit) else { return }
        material.baseColor.texture = .init(night)
        material.emissiveColor.texture = .init(morning)
        material.custom.texture = air.map { .init($0.texture) }
        material.faceCulling = .none
        self.material = material
    }

    /// İşıq hazır olana qədər səhnə standart mühitlə işıqlanır.
    var isLit: Bool { isOn && lights != nil }

    func apply(visualStep: Int) {
        step = visualStep
        isOn = visualStep >= 8
        root.isEnabled = isOn
        dawn = -1
    }

    func load() async {
        guard let night = Self.panorama("sky_night"), let morning = Self.panorama("sky_dawn") else { return }
        do {
            lights = (try await EnvironmentResource(equirectangular: night, withName: "sky_night"),
                      try await EnvironmentResource(equirectangular: morning, withName: "sky_dawn"))
            dawn = -1
        } catch {
            assertionFailure("Göy oxunmadı: \(error)")
        }
    }

    /// Günbəz həmişə gözün ətrafındadır, ona görə göyə yaxınlaşmaq olmur.
    /// Yamacda üfüq yolla bir düz deyil. `slope` radian.
    func lean(_ slope: Float) { dome.orientation = simd_quatf(angle: -slope, axis: [1, 0, 0]) }

    func follow(_ eye: SIMD3<Float>) { dome.position = eye }

    /// Xəritənin fənərləri dumanda parlayır, `exposure` isə göyün işığına əlavədir.
    func show(lamps: [StreetLamp], light: MapLight) {
        exposure = light.sky
        dawn = -1
        guard let air else { return }
        for (i, pixel) in Self.lampPixels(lamps, light).enumerated() { air.pixels[Self.airColumns + i] = pixel }
    }

    /// x və z 0,1 m, y isə 0,02 m addımla yazılır; y = 0 fənər yoxdur (Air.h).
    static func lampPixels(_ lamps: [StreetLamp], _ light: MapLight) -> [SIMD4<UInt8>] {
        func byte(_ v: Float) -> UInt8 { UInt8(min(max(v.rounded(), 0), 255)) }
        let places = (0..<StreetLamp.limit).map { i -> SIMD4<UInt8> in
            guard i < lamps.count else { return [0, 0, 0, 255] }
            let p = lamps[i].head
            return [byte((p.x + 12.8) * 10), byte(p.y * 50), byte((p.z + 12.8) * 10), 255]
        }
        let c = light.lamp * SIMD3(0.95, 0.77, 0.60) * 255
        return places + [[byte(c.x), byte(c.y), byte(c.z), 255]]
    }

    /// 0 gecə, 1 səhər. Dəyişiklik gözə görünməyən kiçik pillələrlə yazılır.
    func show(dawn goal: Float) {
        guard isOn, abs(goal - dawn) > 0.004 || (goal != dawn && (goal == 0 || goal == 1)) else { return }
        dawn = goal
        if var material {
            material.custom.value = [goal, Float(step), 0, 0]
            dome.model?.materials = [material]
        }
        if let air, bands.count == Self.airColumns * 2 {
            for i in 0..<Self.airColumns { air.pixels[i] = Self.mix(bands[i], bands[i + Self.airColumns], goal) }
            air.upload()
        }
        if let lights {
            let exponent = Self.nightExponent + (Self.dawnExponent - Self.nightExponent) * goal + exposure * (1 - goal)
            let source: ImageBasedLightComponent.Source = goal == 0 ? .single(lights.night) : goal == 1 ? .single(lights.dawn)
                : .blend(lights.night, lights.dawn, goal)
            probe.components.set(ImageBasedLightComponent(source: source, intensityExponent: exponent))
        }
    }

    /// Göyün işığını hər model ayrıca qəbul edir, yeni yaranan əşyalar da buradan keçməlidir.
    func light(_ entity: Entity) {
        if entity === root { return }
        if entity.components.has(ModelComponent.self) {
            if isLit {
                entity.components.set(ImageBasedLightReceiverComponent(imageBasedLight: probe))
            } else {
                entity.components.remove(ImageBasedLightReceiverComponent.self)
            }
        }
        for child in entity.children { light(child) }
    }

    static let airColumns = 64

    static func mix(_ a: SIMD4<UInt8>, _ b: SIMD4<UInt8>, _ t: Float) -> SIMD4<UInt8> {
        SIMD4<UInt8>(simd_mix(SIMD4<Float>(a), SIMD4<Float>(b), SIMD4(repeating: t)), rounding: .toNearestOrEven)
    }

    /// `sky_air.png`: üst sətir gecə, alt sətir səhər.
    static func airBands() -> [SIMD4<UInt8>] {
        guard let url = Bundle.main.url(forResource: "sky_air", withExtension: "png"), let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return [] }
        var pixels = [SIMD4<UInt8>](repeating: .zero, count: image.width * image.height)
        pixels.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                      space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?
                .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return pixels
    }

    /// EXR: ayın həqiqi parlaqlığı itməsin deyə 16 bitlik xətti rəng.
    static func panorama(_ name: String) -> CGImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "exr"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options = [kCGImageSourceShouldAllowFloat: true, kCGImageSourceDecodeRequest: kCGImageSourceDecodeToHDR] as CFDictionary
        return CGImageSourceCreateImageAtIndex(source, 0, options)
    }
}
