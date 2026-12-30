#if DEBUG
import Foundation

/// Əvvəl/sonra şəkilləri üçün təkrarlanan səhnə: `-demo push|wall|again|turn|car|back|ice|roof|find|walk`.
/// `-freeze 140` həmin kadrda vaxtı dayandırır: hərəkətin ortası da hər dəfə eyni çəkilir.
/// Kadr vaxtı sabitdir, ona görə kamera hər dəfə eyni yerdə dayanır.
@MainActor
final class DemoScript {
    private let moves: [(input: SIMD2<Float>, frames: Int)]
    private var frame = 0
    private let raised: Bool
    /// Bu kadrda kürək yerə endirilir.
    private var lowersAt = -1
    /// Bu kadrda 2-ci maşının qarı yola itələnir.
    private var pushesRoofAt = -1
    private var findsItem = false
    /// Bu kadrda gecə "Yenidən" düyməsi ilə olduğu kimi təzədən başlayır.
    private var restartsAt = -1
    private let freeze = UserDefaults.standard.integer(forKey: "freeze")

    init?() {
        guard let name = UserDefaults.standard.string(forKey: "demo") else { return nil }
        raised = !["push", "find", "wall", "again"].contains(name)
        switch name {
        case "push": moves = [([0, 1], 110), ([0, -1], 26)]
        // Uzun itələmə: yığın göz səviyyəsinə qalxır.
        case "wall": moves = [([0, 1], 420)]
        case "again":
            moves = [([0, 1], 215)]
            restartsAt = 110
        case "turn": moves = [([0, 1], 70), ([1, 0], 38)]
        case "car": moves = [([0, 1], 60), ([-1, 0], 40)]
        case "ice":
            moves = [([0, 1], 190)]
            lowersAt = 125
        case "find":
            // İlk əşyanın üstündən keçir və geri çəkilib ona baxır.
            moves = [([0, 1], 45), ([0, -1], 70)]
            findsItem = true
        case "roof":
            moves = [([0, 1], 62)]
            pushesRoofAt = 90
        case "back": moves = [([1, 0], 74)]
        // Hərəkətdə titrəməni görmək üçün dayanmadan gəzir.
        default: moves = [([0, 1], 150), ([0.8, 0.3], 60), ([0, 1], 90), ([-1, 0], 60)]
        }
    }

    func step(_ game: GameSession) -> Float {
        if frame == 0 {
            // `-night 4 -tool blower`: hekayə gecəsi və alət.
            let number = UserDefaults.standard.integer(forKey: "night")
            let plan = (try? NightPlan.load())?.first { $0.number == number } ?? .practice
            let tool = UserDefaults.standard.string(forKey: "tool").flatMap(Tool.init(rawValue:)) ?? .shovel
            game.startNight(plan, tool: tool, seed: 1)
            game.isShovelRaised = raised
            if findsItem { game.hideItemsAhead() }
        }
        if freeze > 0, frame >= freeze { return 0 }
        if frame == restartsAt { game.startNight(seed: 1) }
        if frame == lowersAt { game.isShovelRaised = false }
        if frame == pushesRoofAt { game.pushRoof(car: 1, swipe: [-1, 0]) }
        var left = frame
        let move = moves.first { left -= $0.frames; return left < 0 }
        game.steer(move?.input ?? .zero)
        frame += 1
        return 1 / 60
    }
}
#endif
