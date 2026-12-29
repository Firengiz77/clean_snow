/// Mağazadakı alətlər. Hərəsi qarla başqa cür davranır, səsi və titrəyişi də ayrıdır.
enum Tool: String, CaseIterable, Codable, Sendable, Identifiable {
    case shovel, wide, breaker, blower

    var id: Self { self }

    var name: String {
        switch self {
        case .shovel: "Kürək"
        case .wide: "Geniş kürək"
        case .breaker: "Buz qıran"
        case .blower: "Qarüfürən"
        }
    }

    var detail: String {
        switch self {
        case .shovel: "Hər işə yarayır. Bərk qar iki-üç keçid istəyir, buz daha çox."
        case .wide: "Təzə qarı 2 metr enində aparır. Ağırdır, yavaş dönür, buza gücü çatmır."
        case .breaker: "Dar və itidir. Buzu və bərk qarı bir keçidə qırır."
        case .blower: "Qarı udur və özü ən yaxın yaşıl sahəyə atır. Buzda zəifdir."
        }
    }

    var symbol: String {
        switch self {
        case .shovel: "rectangle.bottomhalf.filled"
        case .wide: "rectangle.split.3x1.fill"
        case .breaker: "hammer.fill"
        case .blower: "fan.fill"
        }
    }

    /// Qiymət (₼). Kürək əvvəldən var.
    var price: Int {
        switch self {
        case .shovel: 0
        case .breaker: 120
        case .wide: 200
        case .blower: 700
        }
    }

    var lowerLabel: String { self == .blower ? "Qarüfürəni endir" : self == .breaker ? "Buz qıranı endir" : "Kürəyi endir" }
    var raiseLabel: String { self == .blower ? "Qarüfürəni qaldır" : self == .breaker ? "Buz qıranı qaldır" : "Kürəyi qaldır" }

    var config: SnowConfig {
        var c = SnowConfig()
        switch self {
        case .shovel:
            (c.hardBite, c.iceBite, c.hardDrag, c.iceDrag) = (6, 2, 0.35, 0.7)
        case .wide:
            (c.hardBite, c.iceBite, c.hardDrag, c.iceDrag) = (3.5, 1.2, 0.5, 0.9)
            c.bladeWidth = 2.1
            c.bodyTurnRate = 2.1
            c.turnRate = 8
            c.followTime = 0.12
        case .breaker:
            (c.hardBite, c.iceBite, c.hardDrag, c.iceDrag) = (40, 25, 0.1, 0.25)
            c.bladeWidth = 0.9
        case .blower:
            (c.hardBite, c.iceBite, c.hardDrag, c.iceDrag) = (14, 2, 0.3, 0.9)
            c.bladeWidth = 1.2
            c.throwReach = 6
            c.walkSpeed = 3
            c.backSpeed = 3
            c.bodyTurnRate = 2.2
            c.maxSpeed = 5
        }
        return c
    }
}
