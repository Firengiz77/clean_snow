/// Kürəyin təmasını səs və titrəyiş üçün 0...1 aralığına çevirir.
struct ShovelFeel: Equatable, Sendable {
    /// Hərəkət: 0 dayanıb, 1 sürətli.
    var speed: Float = 0
    /// Yığılan qar: 0 boş, 1 ağır.
    var load: Float = 0
    var fresh: Float = 0
    var hard: Float = 0
    var ice: Float = 0

    init() {}

    init(_ c: ShovelContact) {
        speed = min(c.speed / 3.5, 1)
        load = min(c.load / 0.5, 1)
        let cut = c.fresh + c.hard + c.ice
        if cut > 1e-6 {
            // Bərk qar və buz zolağı tiyədən dardır, ona görə payı gücləndirilir.
            hard = min(c.hard / cut * 1.8, 1)
            ice = min(c.ice / cut * 1.8, 1)
            fresh = max(1 - hard - ice, 0.15)
        } else {
            // Köhnə yığın fışıldayır, təmiz yerdə yalnız yüngül sürtünmə qalır.
            fresh = 0.2 + 0.8 * min(load * 4, 1)
        }
    }

    var intensity: Float { speed * (0.45 + 0.55 * load) }
}
