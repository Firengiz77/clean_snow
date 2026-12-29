enum LostItemKind: String, CaseIterable, Sendable {
    case key, glove, phone, ring, toy

    var name: String {
        switch self {
        case .key: "Açar"
        case .glove: "Əlcək"
        case .phone: "Telefon"
        case .ring: "Üzük"
        case .toy: "Oyuncaq"
        }
    }

    var symbol: String {
        switch self {
        case .key: "key.fill"
        case .glove: "hand.raised.fill"
        case .phone: "iphone"
        case .ring: "circle.circle"
        case .toy: "teddybear.fill"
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
