import Foundation

/// Qrafika səviyyəsi. Görüntünün üslubu eyni qalır, yalnız ağır işlər yüngülləşir.
enum GraphicsQuality: Int, CaseIterable, Comparable, Sendable {
    case low, medium, high

    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    /// Ekranın öz piksellərinin nə qədəri çəkilir (hər tərəf üzrə).
    var renderScale: Double {
        switch self {
        case .high: 1
        case .medium: 0.8
        case .low: 0.6
        }
    }

    /// Yağan qarın, tozun və çovğun pərdələrinin payı.
    var particleShare: Float {
        switch self {
        case .high: 1
        case .medium: 0.7
        case .low: 0.4
        }
    }

    var hasBloom: Bool { self > .low }
    /// Aşağı səviyyədə kölgəni yalnız kürək, əllər və maşınlar salır.
    var hasPropShadows: Bool { self > .low }

    var lowered: Self { Self(rawValue: rawValue - 1) ?? .low }

    /// Telefonun qrafika nəslinə görə başlanğıc: 9 = A17 Pro, 7 = A14, 5 = A12. nil tanınmayan cihaz və simulyatordur.
    static func suited(toAppleFamily family: Int?) -> Self {
        guard let family else { return .high }
        return family >= 9 ? .high : family >= 7 ? .medium : .low
    }
}

/// Ayarlardakı seçim.
enum QualityChoice: String, CaseIterable, Sendable {
    case automatic, high, medium, low

    var name: String {
        switch self {
        case .automatic: "Avtomatik"
        case .high: "Yüksək"
        case .medium: "Orta"
        case .low: "Aşağı"
        }
    }

    var fixed: GraphicsQuality? {
        switch self {
        case .automatic: nil
        case .high: .high
        case .medium: .medium
        case .low: .low
        }
    }
}

/// Avtomatik rejim: oyun ləngiyəndə və ya telefon qızanda səviyyəni endirir.
struct QualityGovernor: Sendable {
    /// Bir pəncərədə kadrların orta sürəti bundan aşağıdırsa, pəncərə ləng sayılır.
    static let slowFPS: Float = 52
    static let window: Float = 3
    /// Ardıcıl bu qədər ləng pəncərədən sonra səviyyə enir. Tək bir ilişmə heç nəyi dəyişmir.
    static let patience = 2

    let base: GraphicsQuality
    private(set) var slowSteps = 0
    private var isHot = false
    private var time: Float = 0
    private var frames = 0
    private var slowWindows = 0

    init(base: GraphicsQuality) { self.base = base }

    var quality: GraphicsQuality {
        (0..<(slowSteps + (isHot ? 1 : 0))).reduce(base) { q, _ in q.lowered }
    }

    /// Qızanda bir pillə enir, yalnız tam soyuyanda qayıdır ki, səviyyə o yan-bu yana atılmasın.
    mutating func heat(_ state: ProcessInfo.ThermalState) {
        switch state {
        case .serious, .critical: isHot = true
        case .nominal: isHot = false
        default: break
        }
    }

    /// Oyun gedərkən hər kadrda çağırılır.
    mutating func frame(_ dt: Float) {
        // Tətbiq arxa plandan qayıdanda gələn uzun kadr ölçü deyil.
        guard dt > 0, dt < 0.5 else { return rest() }
        time += dt
        frames += 1
        guard time >= Self.window else { return }
        slowWindows = Float(frames) / time < Self.slowFPS ? slowWindows + 1 : 0
        time = 0
        frames = 0
        if slowWindows >= Self.patience, quality > .low {
            slowSteps += 1
            slowWindows = 0
        }
    }

    /// Fasilə və menyu: yarımçıq pəncərə sayılmır.
    mutating func rest() {
        time = 0
        frames = 0
        slowWindows = 0
    }
}
