enum LostItemKind: String, CaseIterable, Codable, Sendable {
    case key, glove, phone, ring, toy, watch, wallet, scarf, letter, badge

    var name: String {
        switch self {
        case .key: "Açar"
        case .glove: "Əlcək"
        case .phone: "Telefon"
        case .ring: "Üzük"
        case .toy: "Oyuncaq"
        case .watch: "Cib saatı"
        case .wallet: "Pul kisəsi"
        case .scarf: "Şərf"
        case .letter: "Məktub"
        case .badge: "Köhnə nişan"
        }
    }

    var symbol: String {
        switch self {
        case .key: "key.fill"
        case .glove: "hand.raised.fill"
        case .phone: "iphone"
        case .ring: "circle.circle"
        case .toy: "teddybear.fill"
        case .watch: "stopwatch.fill"
        case .wallet: "wallet.bifold.fill"
        case .scarf: "wind"
        case .letter: "envelope.fill"
        case .badge: "rosette"
        }
    }

    /// Kolleksiyada əşyanın kiçik hekayəsi.
    var note: String {
        switch self {
        case .key: "Üstündəki parçada mənzil nömrəsi yazılıb: 7."
        case .glove: "Sol tay. Sağ tay hələ də sahibinin cibindədir."
        case .phone: "Ekranda bir mesaj qalıb: “Çatdın?”"
        case .ring: "İçində iki hərf və bir il həkk olunub."
        case .toy: "Bir qulağı çoxdan yenidən tikilib."
        case .watch: "Əqrəblər saat dörddə dayanıb."
        case .wallet: "Pul azdır, amma köhnə bir şəkil var."
        case .scarf: "Əl ilə toxunub, bir ilməsi səhvdir."
        case .letter: "Zərfin üstündə yalnız “Küçəyə” yazılıb."
        case .badge: "Qar dənəsi və ulduz. Bu küçəni əvvəl kürüyənin nişanı."
        }
    }

    /// Satanda qazanılan pul (₼).
    var price: Int {
        switch self {
        case .key: 5
        case .glove: 10
        case .phone: 120
        case .ring: 200
        case .toy: 15
        case .watch: 90
        case .wallet: 60
        case .scarf: 12
        case .letter: 2
        case .badge: 40
        }
    }

    /// Qaytaranda qazanılan hörmət.
    var respect: Int {
        switch self {
        case .key: 15
        case .glove: 5
        case .phone: 20
        case .ring: 30
        case .toy: 15
        case .watch: 20
        case .wallet: 20
        case .scarf: 8
        case .letter: 25
        case .badge: 40
        }
    }
}

struct LostItem: Identifiable, Equatable, Sendable {
    enum State: Sendable { case hidden, found, returned, sold }
    let kind: LostItemKind
    let position: SIMD2<Float>
    var state = State.hidden
    var id: LostItemKind { kind }
}
