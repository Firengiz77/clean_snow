/// Qarın və kürəyin bütün rəqəmləri. Uzunluqlar metr, vaxt saniyədir.
struct SnowConfig: Sendable {
    var columns = 128
    var rows = 256
    /// Bir xananın eni. 128 x 256 xana = 12 x 24 m küçə.
    var cellSize: Float = 12.0 / 128.0

    var initialThickness: Float = 0.10
    /// Başlanğıc qalınlığın dalğalanması (±).
    var initialVariation: Float = 0.015
    /// Bundan nazik qar təmiz sayılır.
    var clearThickness: Float = 0.02

    /// Qarın sürüşmədən dura bildiyi maili (hündürlük / məsafə).
    var stableSlope: Float = 1.1
    /// Bir keçiddə artıq qarın nə qədəri qonşuya axır (0...0.5).
    var slideRate: Float = 0.35
    var slideEpsilon: Float = 0.0005
    var slidePassesPerSubstep = 2
    var slidePassesPerFrame = 3

    var bladeWidth: Float = 1.6
    var bladeDepth: Float = 0.2
    /// Yükün ölçüldüyü sahə: tiyənin qabağında bu qədər məsafə.
    var loadReach: Float = 1.0

    /// Barmaqdan gecikmə (yüksüz) və ən böyük sürət.
    var followTime: Float = 0.09
    var maxSpeed: Float = 9
    /// Bu qədər yükdə (m³) kürək iki dəfə yavaşlayır.
    var heavyLoad: Float = 0.45
    var turnRate: Float = 12
    /// Bundan yavaş hərəkətdə istiqamət dəyişmir ki, kürək yerində fırlanmasın.
    var minTurnSpeed: Float = 0.25
    // Gözdən baxış: oyunçu kürəyin arxasında yeriyir.
    /// Bədəndən tiyənin ön kənarına qədər.
    var bodyReach: Float = 1.75
    var bodyRadius: Float = 0.22
    var walkSpeed: Float = 4.2
    var backSpeed: Float = 3.8
    var bodyTurnRate: Float = 2.8
    /// Yeriyən adam bədəni ilə itələyir, ona görə yük onu az yavaşladır.
    var bodyHeavyLoad: Float = 0.9
    /// Yerişin sürətlənmə və dayanma yumşaqlığı.
    var walkEase: Float = 0.12

    /// Bir alt-addım xananın yarısını keçmir, ona görə zolaqda boşluq qalmır.
    var maxSubstepCells: Float = 0.5
    var maxFrameTime: Float = 0.05
}
