import Foundation
import Observation

/// Gecələr arasında qalan hər şey. Saf məlumatdır, qaydaları da buradadır.
struct Progress: Codable, Equatable, Sendable {
    var money = 0
    var respect = 0
    var tools: Set<Tool> = [.shovel]
    var tool = Tool.shovel
    /// Gecənin nömrəsi: ən yaxşı ulduz sayı.
    var stars: [Int: Int] = [:]
    /// Hansı əşya neçə dəfə tapılıb.
    var found: [String: Int] = [:]
    var knowsBasics = false

    init() {}

    /// Yeni sahələr əlavə olunanda köhnə yaddaş da oxunur.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        money = max(0, try c.decodeIfPresent(Int.self, forKey: .money) ?? 0)
        respect = max(0, try c.decodeIfPresent(Int.self, forKey: .respect) ?? 0)
        tools = Set((try c.decodeIfPresent([String].self, forKey: .tools) ?? []).compactMap(Tool.init(rawValue:))).union([.shovel])
        tool = (try c.decodeIfPresent(String.self, forKey: .tool)).flatMap(Tool.init(rawValue:)) ?? .shovel
        if !tools.contains(tool) { tool = .shovel }
        stars = try c.decodeIfPresent([Int: Int].self, forKey: .stars) ?? [:]
        found = try c.decodeIfPresent([String: Int].self, forKey: .found) ?? [:]
        knowsBasics = try c.decodeIfPresent(Bool.self, forKey: .knowsBasics) ?? false
    }

    // MARK: Mağaza

    enum Offer: Equatable { case owned, affordable, missing(Int) }

    func offer(_ item: Tool) -> Offer {
        tools.contains(item) ? .owned : money >= item.price ? .affordable : .missing(item.price - money)
    }

    /// Alınan alət dərhal ələ götürülür.
    mutating func buy(_ item: Tool) -> Bool {
        guard offer(item) == .affordable else { return false }
        money -= item.price
        tools.insert(item)
        tool = item
        return true
    }

    mutating func equip(_ item: Tool) {
        if tools.contains(item) { tool = item }
    }

    // MARK: Gecələr

    enum Gate: Equatable { case open, needsNight(Int), needsRespect(Int) }

    func isDone(_ number: Int) -> Bool { stars[number, default: 0] > 0 }

    func gate(_ plan: NightPlan) -> Gate {
        // Bir dəfə keçilən gecə həmişə açıqdır.
        if isDone(plan.number) { return .open }
        if plan.number > 1, !isDone(plan.number - 1) { return .needsNight(plan.number - 1) }
        return respect >= plan.street.respect ? .open : .needsRespect(plan.street.respect)
    }

    /// Növbəti oynanacaq gecə: açıq olan ilk bitməmiş, yoxdursa ən son açıq gecə.
    func current(in plans: [NightPlan]) -> NightPlan? {
        let open = plans.filter { gate($0) == .open }
        return open.first { !isDone($0.number) } ?? open.last
    }

    mutating func finish(_ plan: NightPlan, _ result: NightResult, items: [LostItem]) {
        money += result.money
        respect += result.respect
        stars[plan.number] = max(stars[plan.number, default: 0], result.stars)
        for item in items where item.state != .hidden { found[item.kind.rawValue, default: 0] += 1 }
    }

    func count(_ kind: LostItemKind) -> Int { found[kind.rawValue, default: 0] }
}

/// İrəliləyişi faylda saxlayır.
struct ProgressStore: Sendable {
    let url: URL

    static let standard = ProgressStore(url: URL.applicationSupportDirectory.appending(path: "progress.json"))

    /// Fayl yoxdursa yeni oyun. Oxunmursa, köhnəsi itməsin deyə kənara qoyulur.
    func load() -> Progress {
        guard let data = try? Data(contentsOf: url) else { return Progress() }
        do {
            return try JSONDecoder().decode(Progress.self, from: data)
        } catch {
            let broken = url.appendingPathExtension("broken")
            try? FileManager.default.removeItem(at: broken)
            try? FileManager.default.moveItem(at: url, to: broken)
            return Progress()
        }
    }

    func save(_ progress: Progress) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        // atomic: yazılış yarımçıq kəsilsə, köhnə fayl qalır.
        try encoder.encode(progress).write(to: url, options: .atomic)
    }
}

/// On gecəlik oyunun gedişi: planlar və saxlanan irəliləyiş.
@MainActor @Observable
final class Campaign {
    private(set) var progress: Progress
    let plans: [NightPlan]
    /// Menyuda seçilən gecə.
    var selected: Int
    @ObservationIgnored private let store: ProgressStore
    @ObservationIgnored private var countedNight = -1

    init(store: ProgressStore = .standard, plans: [NightPlan]? = nil) {
        self.store = store
        do {
            self.plans = try plans ?? NightPlan.load()
        } catch {
            assertionFailure("nights.json oxunmadı: \(error)")
            self.plans = [.practice]
        }
        progress = store.load()
        selected = 1
        selected = progress.current(in: self.plans)?.number ?? 1
    }

    var plan: NightPlan { plans.first { $0.number == selected } ?? plans[0] }
    var next: NightPlan? { plans.first { $0.number == selected + 1 } }
    var pages: [NightPlan] { plans.filter { progress.isDone($0.number) } }

    /// Eyni gecə təkrar başlayanda xəritə yenidən tanıdılmır.
    func start(_ session: GameSession, showsIntro: Bool = true) {
        guard progress.gate(plan) == .open else { return }
        session.startNight(plan, tool: progress.tool, teaches: !progress.knowsBasics, showsIntro: showsIntro)
    }

    /// Nəticə bir dəfə sayılır.
    func collect(_ session: GameSession) {
        guard session.phase == .result, let result = session.result, countedNight != session.nightID else { return }
        countedNight = session.nightID
        change { $0.finish(session.plan, result, items: session.items) }
    }

    @discardableResult
    func buy(_ tool: Tool) -> Bool {
        var isBought = false
        change { isBought = $0.buy(tool) }
        return isBought
    }

    /// Gecənin ortasında alınmış alətə keçir və onu yadda saxlayır.
    @discardableResult
    func swap(to tool: Tool, in session: GameSession) -> Bool {
        guard progress.tools.contains(tool), session.change(to: tool) else { return false }
        equip(tool)
        return true
    }

    func equip(_ tool: Tool) { change { $0.equip(tool) } }
    func learnedBasics() { change { $0.knowsBasics = true } }

    #if DEBUG
    func replace(_ new: Progress) {
        change { $0 = new }
        selected = progress.current(in: plans)?.number ?? 1
    }
    #endif

    private func change(_ edit: (inout Progress) -> Void) {
        let old = progress
        edit(&progress)
        guard progress != old else { return }
        do { try store.save(progress) } catch { print("İrəliləyiş yazılmadı: \(error)") }
    }
}
