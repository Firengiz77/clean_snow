import simd

/// İlk gecənin qısa öyrətməsi. Hər addım oyunçu hərəkəti edəndə, ya da vaxt keçəndə bitir.
struct Tutorial: Equatable, Sendable {
    enum Step: CaseIterable, Sendable { case push, turn, dump, roof }

    private(set) var step: Step? = .push
    private var time: Float = 0
    private var amount: Float = 0
    private let isFirstPerson: Bool

    /// Oyunçu etməsə də, addım bundan çox gözləmir.
    static let patience: Float = 14

    init(isFirstPerson: Bool) { self.isFirstPerson = isFirstPerson }

    /// Bir kadrda nə baş verdi.
    struct Frame {
        var pushed: Float = 0
        var turned: Float = 0
        var dumped: Float = 0
        var didPushRoof = false
    }

    mutating func advance(_ frame: Frame, dt: Float) {
        guard let step else { return }
        time += dt
        let isDone: Bool
        switch step {
        case .push: amount += frame.pushed; isDone = amount > 1.6
        case .turn: amount += frame.turned; isDone = amount > 0.7
        case .dump: amount += frame.dumped; isDone = amount > 0.12
        case .roof: isDone = frame.didPushRoof
        }
        if isDone || time > Self.patience { next(after: step) }
    }

    private mutating func next(after old: Step) {
        time = 0
        amount = 0
        // Yuxarıdan baxışda kürək barmağın ardınca özü dönür.
        step = switch old {
        case .push: isFirstPerson ? .turn : .dump
        case .turn: .dump
        case .dump: .roof
        case .roof: nil
        }
    }

    /// Ekrandakı izah.
    static func text(_ step: Step, isFirstPerson: Bool) -> String {
        switch step {
        case .push: isFirstPerson ? "Barmağı yuxarı sürüşdür və saxla: qarı itələyirsən" : "Barmağı qarın üstü ilə sürüşdür: kürək ardınca gedir"
        case .turn: "Barmağı yana sürüşdür: dönürsən. Aşağı: geri çəkilirsən"
        case .dump: "Qar yox olmur. Onu yaşıl sahəyə apar"
        case .roof: isFirstPerson ? "Maşına yaxınlaş və üstündəki qarı barmaqla kənara it" : "Maşının üstündəki qarı barmaqla kənara it"
        }
    }
}
