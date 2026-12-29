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
    }

    private static var cache: [Name: Entity] = [:]

    static func car(_ i: Int) -> Name { [.carSedan, .carHatch, .carWagon][i % 3] }
    static func carSnow(_ i: Int) -> Name { [.carSedanSnow, .carHatchSnow, .carWagonSnow][i % 3] }

    static func clone(_ name: Name) -> Entity? {
        if cache[name] == nil {
            do {
                cache[name] = try Entity.load(named: name.rawValue, in: .main)
            } catch {
                assertionFailure("Model oxunmadı: \(name.rawValue): \(error)")
            }
        }
        return cache[name]?.clone(recursive: true)
    }
}
