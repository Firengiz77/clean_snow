/// Gecənin rəqəmləri.
struct NightRules: Sendable {
    /// 04:00-07:00 real olaraq bu qədər saniyə çəkir.
    var duration: Float = 240
    /// Bütün gecələri qısaldır (UI testləri üçün).
    var forcedDuration: Float?
    var startMinute = 4 * 60
    var endMinute = 7 * 60
    /// Maşının ətrafında təmizlənməli olan zolaq.
    var carMargin: Float = 0.4
    var starPercents = [50, 75, 90]
    /// Gözdən baxışda yeriməyə də vaxt gedir, hədlər aşağıdır.
    var walkingStarPercents = [35, 55, 75]
    var respectPerStar = 5
    var slipPenalty = 5
    var roofSnowDepth: Float = 0.14
    var roofSlideTime: Float = 0.9
    /// Yerə düşən qar qatının eni.
    var roofLandingWidth: Float = 0.7
    /// Səhər adamlar küçəni bu müddətdə keçir.
    var walkTime: Float = 6
    var slipTime: Float = 1.6
    /// Bundan qalın qarda adam sürüşür.
    var slipThickness: Float = 0.06

    func adapted(to plan: NightPlan) -> NightRules {
        var rules = self
        rules.duration = forcedDuration ?? plan.duration
        rules.starPercents = plan.stars
        rules.walkingStarPercents = plan.walkingStars
        return rules
    }

    func stars(percent: Int) -> Int { starPercents.count { percent >= $0 } }
}

struct GameClock: Sendable {
    let rules: NightRules
    private(set) var elapsed: Float = 0

    init(rules: NightRules) { self.rules = rules }

    var isOver: Bool { elapsed >= rules.duration }

    /// Səhərin açılması: 06:00-a qədər 0, 07:00-da 1, arası yumşaq.
    var dawn: Float {
        let t = min(max((elapsed / rules.duration - 2.0 / 3) * 3, 0), 1)
        return t * t * (3 - 2 * t)
    }

    var minuteOfDay: Int {
        let share = min(elapsed / rules.duration, 1)
        return rules.startMinute + Int(share * Float(rules.endMinute - rules.startMinute))
    }

    var text: String {
        let m = minuteOfDay
        return (m / 60 < 10 ? "0" : "") + "\(m / 60):" + (m % 60 < 10 ? "0" : "") + "\(m % 60)"
    }

    mutating func advance(_ dt: Float) { elapsed = min(elapsed + max(dt, 0), rules.duration) }
}

/// Faiz yalnız yol, qapılar və maşınların ətrafından hesablanır.
struct Coverage {
    let cells: [Int]

    init(grid: SnowGrid, layout: StreetLayout, rules: NightRules) {
        let zones = layout.doors + layout.cars.map { $0.expanded(by: rules.carMargin) }
        cells = (0..<grid.thickness.count).filter { i in
            guard !grid.blocked[i] else { return false }
            let p = grid.center(i % grid.columns, i / grid.columns)
            return (layout.isRoad(p) || zones.contains { $0.contains(p) }) && !layout.dumps.contains { $0.contains(p) }
        }
    }

    func percent(of grid: SnowGrid) -> Int {
        guard !cells.isEmpty else { return 100 }
        let clear = cells.count { grid.thickness[$0] < grid.config.clearThickness }
        return clear * 100 / cells.count
    }
}

struct NightResult: Equatable, Sendable {
    var percent: Int
    var stars: Int
    var money: Int
    var respect: Int
    var someoneSlipped: Bool

    init(percent: Int, items: [LostItem], someoneSlipped: Bool, rules: NightRules) {
        self.percent = percent
        self.someoneSlipped = someoneSlipped
        stars = rules.stars(percent: percent)
        // Hər faiz 1 ₼, üstəgəl satılan əşyalar.
        money = percent + items.filter { $0.state == .sold }.reduce(0) { $0 + $1.kind.price }
        let earned = items.filter { $0.state == .returned }.reduce(0) { $0 + $1.kind.respect } + stars * rules.respectPerStar
        respect = max(0, earned - (someoneSlipped ? rules.slipPenalty : 0))
    }
}
