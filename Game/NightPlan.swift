import Foundation
import simd

/// Oyunun küçələri. Növbəti küçə hörmətlə açılır.
enum Street: String, CaseIterable, Codable, Sendable {
    case old, narrow, market, last
    /// Xəritəsi `Resources/maps.json`-dadır.
    case quiet, bakery, school

    var name: String {
        switch self {
        case .old: "Köhnə küçə"
        case .narrow: "Dar döngə"
        case .market: "Bazar küçəsi"
        case .last: "Son ev"
        case .quiet, .bakery, .school: StreetMap.all[self]?.name ?? ""
        }
    }

    /// Bu qədər hörmət yığanda açılır.
    var respect: Int {
        switch self {
        case .old, .quiet, .bakery, .school: 0
        case .narrow: 40
        case .market: 110
        case .last: 200
        }
    }

    var layout: StreetLayout {
        switch self {
        case .old: .first
        case .narrow: .narrow
        case .market: .market
        case .last: .last
        case .quiet, .bakery, .school: StreetMap.all[self]?.layout ?? .first
        }
    }

    /// Xəritənin öz çətinliyi. Köhnə küçələrdə yoxdur.
    var challenge: String? { StreetMap.all[self]?.challenge }
}

/// Bir gecənin planı, `Resources/nights.json`-dan oxunur.
struct NightPlan: Codable, Sendable, Identifiable, Equatable {
    struct Page: Codable, Sendable, Equatable {
        var title: String
        var text: String
    }

    var number: Int
    var title: String
    /// Gecənin yeniliyi: gecə başlayanda göstərilir.
    var news: String
    var street: Street
    /// Qarın başlanğıc qalınlığı, metr.
    var snow: Float
    /// Təkər izlərində bərk qar.
    var hard: Bool
    var ice: Bool
    /// Şaxta: bütün yol bərkiyib.
    var crust: Bool
    /// Gecə boyu yağan qar, metr.
    var fall: Float
    /// 0 sakit, 1 çovğun.
    var wind: Float
    var duration: Float
    /// Yuxarıdan və gözdən baxışda ulduz hədləri, faiz.
    var stars: [Int]
    var walkingStars: [Int]
    var items: [LostItemKind]
    /// Naməlum adamın ayaq izləri: hər biri [x, z] nöqtələrindən keçən yol.
    var prints: [[SIMD2<Float>]]
    /// Gecə ən azı bir ulduzla bitəndə açılan hekayə səhifəsi.
    var story: Page

    var id: Int { number }

    var layout: StreetLayout {
        var layout = street.layout
        if !hard { layout.tyreTracks = [] }
        if !ice { layout.icePatches = [] }
        layout.isCrusted = crust
        return layout
    }

    static func load(from bundle: Bundle = .main) throws -> [NightPlan] {
        guard let url = bundle.url(forResource: "nights", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode([NightPlan].self, from: Data(contentsOf: url))
    }

    /// Hekayədən kənar gecə: testlər və şəkil səhnələri üçün.
    static let practice = NightPlan(
        number: 0, title: "Məşq", news: "Qarı yaşıl sahələrə tök. Maşının üstündəki qarı barmaqla kənara it.", street: .old,
        snow: 0.10, hard: true, ice: true, crust: false, fall: 0, wind: 0, duration: 240,
        stars: [50, 75, 90], walkingStars: [35, 55, 75], items: [.key, .glove, .phone, .ring, .toy], prints: [],
        story: Page(title: "", text: ""))
}

/// Qarda qalan ayaq izləri.
enum Footprints {
    static let stride: Float = 0.62

    /// İzlərin yeri: sol və sağ ayaq növbə ilə.
    static func steps(along path: [SIMD2<Float>]) -> [(position: SIMD2<Float>, heading: SIMD2<Float>)] {
        var all: [(position: SIMD2<Float>, heading: SIMD2<Float>)] = []
        var left = stride / 2, isLeft = true
        for (a, b) in zip(path, path.dropFirst()) {
            let d = distance(a, b)
            guard d > 0 else { continue }
            let h = (b - a) / d, side = SIMD2<Float>(-h.y, h.x)
            while left <= d {
                all.append((a + h * left + side * (isLeft ? -0.12 : 0.12), h))
                isLeft.toggle()
                left += stride
            }
            left -= d
        }
        return all
    }
}
