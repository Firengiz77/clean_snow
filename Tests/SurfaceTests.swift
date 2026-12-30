import CoreGraphics
import RealityKit
import simd
import Testing
@testable import SehereQeder

@MainActor
struct SurfaceTests {
    private let layout = StreetLayout.first

    private var files: [String] {
        ModelLibrary.Name.allCases.map(\.rawValue) + LostItemKind.allCases.map(ModelLibrary.item) + PropKind.allCases.flatMap { kind in (0..<kind.templates).map { ModelLibrary.prop(kind, $0) } }
    }

    private func models(in e: Entity) -> [ModelComponent] {
        (e.components[ModelComponent.self].map { [$0] } ?? []) + e.children.flatMap(models)
    }

    // MARK: VISUAL_STEP 4

    /// Naxışlı materialların hamısı UV-li modeldədir və addım geri qayıdanda ilkin halına düşür.
    @Test func everyPatternedMaterialGetsNormalMap() throws {
        var seen = Set<String>()
        for file in files {
            let e = try #require(ModelLibrary.clone(file: file))
            for model in models(in: e) {
                for part in model.mesh.contents.models.flatMap({ Array($0.parts) }) {
                    #expect((part.textureCoordinates?.count ?? 0) == part.positions.count, "\(file)")
                }
            }
            let names = models(in: e).flatMap(\.materials).map(\.name)
            SurfaceLibrary.dress(e, visualStep: 3)
            SurfaceLibrary.dress(e, visualStep: 4)
            for (known, dressed) in zip(names, models(in: e).flatMap(\.materials)) {
                let name = try #require(known, "\(file)"), material = try #require(dressed as? PhysicallyBasedMaterial)
                #expect((material.normal.texture != nil) == (SurfaceLibrary.pattern(of: name) != nil), "\(file) \(name)")
                seen.insert(SurfaceLibrary.pattern(of: name) ?? "")
            }
            SurfaceLibrary.dress(e, visualStep: 3)
            #expect(models(in: e).flatMap(\.materials).allSatisfy { ($0 as? PhysicallyBasedMaterial)?.normal.texture == nil })
        }
        #expect(seen.isSuperset(of: ["snow", "brick", "wood", "metal", "fabric", "stone", "bark", "leaf"]))
    }

    @Test func groundShaderLoads() throws {
        let map = try #require(SnowColorMap(grid: SnowWorld(layout: layout).grid, layout: layout))
        let shade = try #require(StreetScene.shadeTexture(layout))
        let ground = try #require(GroundMaterial(map: map, shade: shade, isCobbled: false))
        #expect(ground.street(visualStep: 3, quality: .high) == nil && ground.street(visualStep: 4, quality: .high) != nil && ground.yard(visualStep: 4) != nil)
    }

    /// Cızıqlar kürəyin getdiyi istiqamətdədir, toxunulmamış qarda iz yoxdur.
    @Test func shovelLeavesTrailAlongItsPath() {
        var world = SnowWorld(layout: .first)
        world.touchDown(at: [-0.4, 8])
        world.target = [-0.4, 3]
        for _ in 0..<120 { world.update(dt: 1 / 60) }
        func trail(_ p: SIMD2<Float>) -> SIMD2<Float> { world.grid.freeIndex(at: p).map { world.grid.trail[$0] } ?? .zero }
        #expect(distance(trail([-0.4, 6]), [-1, 0]) < 0.1)   // z oxu boyunca: cos 2a = -1
        #expect(trail([-3.2, -9]) == .zero)
        #expect(SnowColorMap.state(thickness: 0, kind: .ice, trail: .zero) == [0, 255, 128, 128])
    }

    // MARK: VISUAL_STEP 5

    /// İşıq verənlərdən başqa heç bir səth tək rəngdə və tək parıltıda qalmır.
    @Test func everySurfaceIsStainedAtStepFive() throws {
        for file in files {
            let e = try #require(ModelLibrary.clone(file: file))
            let names = models(in: e).flatMap(\.materials).map(\.name)
            SurfaceLibrary.dress(e, visualStep: 5)
            for (known, dressed) in zip(names, models(in: e).flatMap(\.materials)) {
                let name = try #require(known), material = try #require(dressed as? PhysicallyBasedMaterial)
                let isLit = ["window", "bulb", "curtain", "screen"].contains(name)
                #expect((material.baseColor.texture != nil) != isLit && (material.roughness.texture != nil) != isLit, "\(file) \(name)")
            }
        }
    }

    @Test func finishesMatchRealMaterials() throws {
        func finish(_ name: String) throws -> SurfaceLibrary.Finish { try #require(SurfaceLibrary.finish(of: name)) }
        #expect(try finish("steel").metallic == 1 && finish("blade").metallic == 1 && finish("snow").metallic == 0)
        #expect(try finish("ice").roughness < 0.2 && finish("snow").roughness > 0.9 && finish("sleeve").roughness > 0.9)
        #expect(try finish("paint_red").clearcoat == 1 && finish("brick").clearcoat == 0)
    }

    /// Nazik qar 8 bitdə də dəqiq qalır: təmiz sayılan hədd aydın seçilir.
    @Test func stateKeepsThinSnowPrecise() {
        for h: Float in [0.004, 0.02, 0.1, 0.5] {
            let r = Float(SnowColorMap.state(thickness: h, kind: .fresh, trail: .zero).x) / 255
            #expect(abs(r * r * SnowColorMap.fullThickness - h) < 0.002 + h * 0.01)
        }
    }

    // MARK: VISUAL_STEP 6

    /// Kamera azca tərpənəndə xəritə ya yerində qalır, ya tam addımla sürüşür: kölgə kənarı titrəmir.
    @Test func shadowMapMovesInWholeSteps() {
        let (right, up) = MoonShadow.axes
        for i in 0..<200 {
            let t = Float(i) * 0.013
            let pose = ViewPose.eyes(body: [t, 9 - t * 2], heading: normalize([sin(t), -cos(t)]), bob: 0.01)
            let area = MoonShadow.area(for: pose), step = area.size / 128
            for axis in [right, up] {
                let cells = dot(area.origin, axis) / step
                #expect(abs(cells - cells.rounded()) < 0.01)
            }
        }
    }

    /// Kürək və oyunçunun ayağının altı həmişə xəritədədir, yuxarıdan baxışda bütün küçə.
    @Test func shadowMapCoversWhatMatters() {
        let (right, up) = MoonShadow.axes
        func covers(_ area: MoonShadow.Area, _ p: SIMD3<Float>) -> Bool {
            max(abs(dot(p - area.origin, right)), abs(dot(p - area.origin, up))) < area.size / 2
        }
        for i in 0..<16 {
            let a = Float(i) * .pi / 8, h = SIMD2<Float>(sin(a), -cos(a)), tip = h * SnowConfig().bodyReach
            let area = MoonShadow.area(for: .eyes(body: .zero, heading: h, bob: 0))
            #expect(covers(area, [0, 0, 0]) && covers(area, [tip.x, 0.4, tip.y]) && covers(area, [h.x * 10, 0, h.y * 10]))
        }
        let b = layout.bounds, rig = CameraRig(aspect: 0.46, bounds: b)
        let top = MoonShadow.area(for: ViewPose(eye: rig.eye, forward: normalize(rig.target - rig.eye), fovDegrees: 32))
        for car in layout.cars { #expect(covers(top, [car.center.x, 1, car.center.y])) }
        #expect(covers(top, [b.minX, 0, b.minZ]) && covers(top, [b.maxX, 0, b.maxZ]))
    }

    // MARK: VISUAL_STEP 7

    /// Maşının altı və divar dibi tündləşir, yolun açıq yeri isə tam işıqlı qalır.
    @Test func groundDarkensOnlyAtContacts() throws {
        let shade = GroundShade(layout: layout, props: PropPlan.make(layout: layout), lamps: [])
        let car = try #require(layout.cars.first), house = try #require(layout.houses.first)
        #expect(shade[car.center] < 0.2)
        #expect(shade[[car.minX - 0.1, car.center.y]] < 0.75 && shade[[car.minX - 0.1, car.center.y]] > shade[car.center])
        #expect(shade[[house.maxX + 0.1, house.center.y]] < 0.65)
        #expect(shade[[-0.4, 5]] > 0.97 && shade[[-0.4, -9]] > 0.97)
    }

    /// Hər modelin ikinci UV-si və AO teksturası var, addım geri qayıdanda adi material bərpa olunur.
    @Test func everyModelHasBakedShade() throws {
        for file in files {
            let e = try #require(ModelLibrary.clone(file: file))
            for model in models(in: e) {
                for part in model.mesh.contents.models.flatMap({ Array($0.parts) }) {
                    #expect(part.buffers.keys.contains { $0.name == "st1" }, "\(file)")
                }
            }
            SurfaceLibrary.dress(e, visualStep: 7)
            for material in models(in: e).flatMap(\.materials) {
                #expect((material as? CustomMaterial)?.ambientOcclusion.texture != nil, "\(file)")
            }
            SurfaceLibrary.dress(e, visualStep: 6)
            #expect(models(in: e).flatMap(\.materials).allSatisfy { $0 is PhysicallyBasedMaterial })
        }
    }

    // MARK: VISUAL_STEP 8

    /// HDRI-nin ən parlaq nöqtəsi ay işığının gəldiyi yerdir və parlaqlığı 1-də kəsilməyib.
    @Test func moonInSkyMatchesMoonlight() throws {
        let image = try #require(NightSky.panorama("sky_night")), w = image.width, h = image.height
        var pixels = [Float](repeating: 0, count: w * h * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.extendedLinearSRGB))
        let info = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        pixels.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 32, bytesPerRow: w * 16, space: space, bitmapInfo: info)?
                .draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        let best = try #require((0..<(w * h)).max { pixels[$0 * 4 + 1] < pixels[$1 * 4 + 1] })
        #expect(pixels[best * 4 + 1] > 4)
        let turn = ((Float(best % w) + 0.5) / Float(w) - 0.5) * 2 * .pi, rise = (0.5 - (Float(best / w) + 0.5) / Float(h)) * .pi
        #expect(dot(MoonShadow.toMoon, [sin(turn) * cos(rise), sin(rise), -cos(turn) * cos(rise)]) > cos(2 * .pi / 180))
    }

    /// Səhər 06:00-dan sonra başlayır, sıçrayışsız artır və 07:00-da tam açılır.
    @Test func dawnComesSmoothlyBeforeSeven() {
        var clock = GameClock(rules: NightRules()), last: Float = 0
        while !clock.isOver {
            clock.advance(1 / 30)
            #expect(clock.dawn >= last && clock.dawn - last < 0.002)
            if clock.minuteOfDay < 6 * 60 { #expect(clock.dawn == 0) }
            last = clock.dawn
        }
        #expect(last == 1)
    }

    /// Göyün işığını bütün modellər alır, 8-dən əvvəlki addımlarda heç biri almır.
    @Test func skyLightsEveryModel() async {
        let scene = StreetScene(layout: layout)
        func lit(_ e: Entity) -> [Bool] {
            e === scene.sky.root ? [] : (e.components.has(ModelComponent.self) ? [e.components.has(ImageBasedLightReceiverComponent.self)] : []) + e.children.flatMap(lit)
        }
        await scene.loadSky()
        scene.apply(visualStep: 8)
        #expect(!lit(scene.root).isEmpty && lit(scene.root).allSatisfy { $0 })
        scene.apply(visualStep: 7)
        #expect(lit(scene.root).allSatisfy { !$0 })
    }

    // MARK: VISUAL_STEP 9

    /// Air.h-dakı sabitlər küçənin planı ilə eynidir: duman oyun sahəsinə girmir, istilik fənərlərin üstündədir.
    @Test func airMatchesStreet() {
        let b = layout.bounds
        #expect(b.center == .zero && b.size / 2 == [6, 12])
        // Fənərlər teksturada 5 sm-dən dəqiq qalır (Air.h eyni hesabla açır).
        for layout in Street.allCases.map(\.layout) {
            #expect((3...StreetLamp.limit).contains(layout.lamps.count))
            let pixels = NightSky.lampPixels(layout.lamps, layout.light)
            for (lamp, c) in zip(layout.lamps, pixels) {
                #expect(distance(SIMD3(Float(c.x) / 10 - 12.8, Float(c.y) / 50, Float(c.z) / 10 - 12.8), lamp.head) < 0.08)
            }
            #expect(pixels.count == StreetLamp.limit + 1 && (layout.lamps.count == 4 || pixels[3].y == 0))
        }
    }

    /// Dumanın rəngi göyün üfüqüdür: gecə tünd, dan yerinin tərəfində isti.
    @Test func airColorComesFromSky() throws {
        let bands = NightSky.airBands(), n = NightSky.airColumns
        try #require(bands.count == n * 2)
        func light(_ c: SIMD4<UInt8>) -> Int { Int(c.x) + Int(c.y) + Int(c.z) }
        for i in 0..<n { #expect(light(bands[i]) < light(bands[i + n])) }
        // Dan yeri -28 dərəcədədir, panoramanın ortası isə -z.
        let sunrise = bands[n + Int((0.5 - 28.0 / 360) * Double(n))], back = bands[n + Int((0.5 - 28.0 / 360 + 0.5) * Double(n)) % n]
        #expect(Int(sunrise.x) - Int(sunrise.z) > 40 && Int(back.x) - Int(back.z) < 10)
        #expect(NightSky.mix([0, 100, 200, 255], [100, 100, 0, 255], 0.5) == [50, 100, 100, 255])
    }
}
