import Foundation

/// Menyunun musiqisi: yumşaq piano, zənglər və yüngül lo-fi ritm. Notlar buradadır, səs kodla qurulur, fayl yoxdur.
/// Sonu əvvəlinə bağlanır: sönən notlar və əks-səda dövrənin əvvəlinə keçir, ona görə təkrar eşidilmir.
struct MenuTune: Sendable {
    /// 72 vuruş/dəq: bir vuruş düz 20 000 nümunədir, dövrə tam ədədlə bitir.
    static let rate = 24_000, beat = 20_000, bars = 16
    static let length = beat * 4 * bars

    private(set) var left = [Float](repeating: 0, count: length)
    private(set) var right = [Float](repeating: 0, count: length)

    private enum Voice { case piano, bell, bass }

    /// Hər xanə: bas və akkordun səsləri (MIDI).
    private static let chords: [(bass: Int, notes: [Int])] = [
        (41, [57, 60, 64, 67]), (38, [57, 60, 64, 65]), (46, [57, 58, 62, 65]), (36, [58, 62, 65, 67]),
        (41, [57, 60, 64, 67]), (45, [55, 60, 64, 67]), (46, [57, 58, 62, 65]), (36, [58, 62, 64, 69]),
        (38, [57, 60, 64, 65]), (45, [55, 60, 64, 67]), (46, [57, 58, 62, 65]), (45, [57, 60, 65, 67]),
        (43, [58, 62, 65, 69]), (36, [58, 62, 65, 67]), (41, [57, 60, 64, 67]), (36, [58, 60, 65, 67]),
    ]
    /// Melodiya: xanə, vuruş, not, uzunluq (vuruş).
    private static let melody: [(bar: Int, beat: Float, note: Int, length: Float)] = [
        (0, 0.5, 72, 0.5), (0, 1, 77, 0.5), (0, 1.5, 79, 0.5), (0, 2, 84, 2.5), (1, 1, 81, 1), (1, 2, 79, 1), (1, 3, 77, 1.5),
        (2, 0.5, 74, 0.5), (2, 1, 77, 0.5), (2, 1.5, 79, 0.5), (2, 2, 81, 1.5), (2, 3.5, 79, 2), (3, 2, 74, 1), (3, 3, 76, 1.5),
        (4, 0.5, 72, 0.5), (4, 1, 77, 0.5), (4, 1.5, 79, 0.5), (4, 2, 86, 2.5), (5, 1, 84, 1), (5, 2, 79, 1), (5, 3, 76, 1.5),
        (6, 0.5, 74, 0.5), (6, 1, 77, 0.5), (6, 1.5, 81, 0.5), (6, 2, 79, 1), (6, 3, 77, 1), (7, 0, 79, 3),
        (8, 0, 81, 1.5), (8, 1.5, 77, 0.5), (8, 2, 74, 2), (9, 0, 79, 1.5), (9, 1.5, 76, 0.5), (9, 2, 72, 2),
        (10, 0, 77, 1.5), (10, 1.5, 74, 0.5), (10, 2, 70, 1), (10, 3, 72, 1), (11, 0, 72, 2), (11, 2, 69, 1), (11, 3, 72, 1),
        (12, 0.5, 70, 0.5), (12, 1, 74, 0.5), (12, 1.5, 77, 0.5), (12, 2, 81, 1.5), (12, 3.5, 79, 0.5), (13, 0, 79, 2), (13, 2, 77, 1), (13, 3, 74, 1),
        (14, 0, 77, 3.5), (15, 2, 74, 1), (15, 3, 72, 1),
    ]
    /// Zənglər melodiyanın boş yerlərinə düşür.
    private static let bells: [(bar: Int, beat: Float, note: Int)] = [
        (0, 2, 96), (1, 3.5, 89), (3, 0, 91), (3, 0.5, 86), (4, 2, 98), (5, 3.5, 91), (7, 1.5, 93), (7, 2, 91), (7, 2.5, 86),
        (9, 3, 88), (11, 1, 84), (11, 1.5, 89), (13, 1, 91), (14, 1, 89), (14, 1.5, 91), (14, 2, 96), (15, 0, 93), (15, 0.5, 91), (15, 1, 86),
    ]

    private var seed: UInt32 = 0x51ED_270B

    init() {
        for (bar, chord) in Self.chords.enumerated() {
            let start = Float(bar * 4)
            play(.bass, chord.bass, at: start, length: 2.2, level: 0.20, pan: 0.5)
            play(.bass, chord.bass, at: start + 2.5, length: 1.3, level: 0.13, pan: 0.5)
            // Akkord yığcam arpeciodur, ikinci yarıda yuxarı iki səs təkrar olunur.
            for (i, note) in chord.notes.enumerated() {
                play(.piano, note, at: start + Float(i) * 0.045, length: 3.4, level: 0.062, pan: 0.32 + 0.1 * Float(i))
            }
            for (i, note) in chord.notes.suffix(2).enumerated() {
                play(.piano, note, at: start + 2.5 + Float(i) * 0.5, length: 1.4, level: 0.040, pan: 0.38 + 0.12 * Float(i))
            }
        }
        for n in Self.melody { play(.piano, n.note, at: Float(n.bar * 4) + swing(n.beat), length: n.length, level: 0.125 + 0.02 * random(), pan: 0.56) }
        for n in Self.bells { play(.bell, n.note, at: Float(n.bar * 4) + swing(n.beat), length: 3, level: 0.026, pan: n.note % 2 == 0 ? 0.24 : 0.78) }
        drums()
        room()
        master()
    }

    /// Yarım vuruş bir az gecikir: lo-fi yellənməsi.
    private func swing(_ beat: Float) -> Float { beat.truncatingRemainder(dividingBy: 1) == 0.5 ? beat + 0.07 : beat }

    /// 0..<1
    private mutating func random() -> Float {
        seed ^= seed << 13
        seed ^= seed >> 17
        seed ^= seed << 5
        return Float(seed >> 8) / Float(1 << 24)
    }

    private mutating func play(_ voice: Voice, _ note: Int, at beat: Float, length: Float, level: Float, pan: Float) {
        // İnsan əli: vaxt bir neçə millisaniyə oynayır.
        let start = Int(beat * Float(Self.beat)) + Int(random() * 200), rate = Float(Self.rate)
        let hz = 440 * exp2((Float(note) - 69) / 12), seconds = length * Float(Self.beat) / rate
        let partials: [(ratio: Float, level: Float, fade: Float)] = switch voice {
        case .piano: [(1, 1, 1.5), (2.001, 0.42, 1.0), (3.004, 0.17, 0.65), (4.01, 0.08, 0.42), (5.02, 0.035, 0.3), (1.003, 0.35, 1.8)]
        case .bell: [(1, 1, 1.3), (2.76, 0.28, 0.5), (5.4, 0.08, 0.16), (1.004, 0.4, 1.6)]
        case .bass: [(1, 1, 1.1), (2, 0.22, 0.6), (3, 0.05, 0.3)]
        }
        // Alçaq not uzun, uca not qısa səslənir.
        let stretch = min(max(sqrt(330 / hz), 0.6), 1.7), rise: Float = voice == .bass ? 0.018 : voice == .piano ? 0.007 : 0.003
        let count = Int((seconds + 1.1) * rate), hold = Int(seconds * rate), release = exp(-1 / (0.28 * rate)), attack = exp(-1 / (rise * rate))
        let l = level * sqrt(1 - pan), r = level * sqrt(pan)
        left.withUnsafeMutableBufferPointer { outL in
            right.withUnsafeMutableBufferPointer { outR in
                for p in partials where hz * p.ratio < rate * 0.42 {
                    let turn = 2 * Float.pi * hz * p.ratio / rate, c = cos(turn), s = sin(turn), fade = exp(-1 / (p.fade * stretch * rate))
                    var x: Float = 0, y: Float = 1, env = p.level, open: Float = 1, i = start % Self.length
                    for n in 0..<count {
                        (x, y) = (x * c + y * s, y * c - x * s)
                        env *= n > hold ? fade * release : fade
                        open *= attack
                        let v = x * env * (1 - open)
                        outL[i] += v * l
                        outR[i] += v * r
                        i += 1
                        if i == Self.length { i = 0 }
                    }
                }
            }
        }
    }

    /// Yumşaq vuruş, fırça və çox sakit çırtma. Ritm ilk dörd xanədə yarımçıqdır ki, dövrə nəfəs alsın.
    private mutating func drums() {
        for bar in 0..<Self.bars {
            let start = Float(bar * 4), isFull = bar >= 2
            kick(at: start, level: 0.20)
            if isFull { kick(at: start + 2.57, level: 0.13) }
            for b in [Float(1), 3] where isFull { brush(at: start + b, level: 0.050, fade: 0.075, cut: 2600) }
            for k in 0..<8 where bar >= 4 { brush(at: start + swing(Float(k) / 2), level: k % 2 == 0 ? 0.010 : 0.017, fade: 0.022, cut: 5200) }
        }
    }

    private mutating func kick(at beat: Float, level: Float) {
        let rate = Float(Self.rate), start = Int(beat * Float(Self.beat))
        var phase: Float = 0
        for n in 0..<Int(0.32 * rate) {
            let t = Float(n) / rate
            phase += 2 * .pi * (46 + 52 * exp(-t / 0.028)) / rate
            let v = sin(phase) * exp(-t / 0.085) * min(t / 0.004, 1) * level, i = (start + n) % Self.length
            left[i] += v
            right[i] += v
        }
    }

    private mutating func brush(at beat: Float, level: Float, fade: Float, cut: Float) {
        let rate = Float(Self.rate), start = Int(beat * Float(Self.beat) + random() * 180), k = 1 - exp(-2 * Float.pi * cut / rate)
        var low: Float = 0, body: Float = 0
        for n in 0..<Int(fade * 6 * rate) {
            let t = Float(n) / rate
            low += (random() * 2 - 1 - low) * k
            body += (low - body) * 0.12
            let v = (low - body) * exp(-t / fade) * min(t / 0.006, 1) * level, i = (start + n) % Self.length
            left[i] += v
            right[i] += v * 0.85
        }
    }

    /// Kiçik otağın əks-sədası. Dövrə iki dəfə keçir: ikinci keçid birincinin quyruğu ilə başlayır.
    private mutating func room() {
        let sizes = [1687, 1931, 2203, 2539]
        var lines = sizes.map { [Float](repeating: 0, count: $0) }, spots = [0, 0, 0, 0], soft = [Float](repeating: 0, count: 4)
        let dryL = left, dryR = right
        for pass in 0..<2 {
            for i in 0..<Self.length {
                var out = SIMD4<Float>()
                for k in 0..<4 { out[k] = lines[k][spots[k]] }
                let sum = out.sum() * 0.5
                for k in 0..<4 {
                    // Hər dövrədə yuxarı tezliklər sönür, səda isti qalır.
                    soft[k] += ((out[k] - sum) * 0.80 + (k % 2 == 0 ? dryL[i] : dryR[i]) * 0.5 - soft[k]) * 0.45
                    lines[k][spots[k]] = soft[k]
                    spots[k] = spots[k] + 1 == sizes[k] ? 0 : spots[k] + 1
                }
                if pass == 1 {
                    left[i] = dryL[i] + (out[0] + out[2]) * 0.30
                    right[i] = dryR[i] + (out[1] + out[3]) * 0.30
                }
            }
        }
    }

    /// Səviyyə: ən uca yer 0,5-dir, qarın səsinə yer qalır.
    private mutating func master() {
        var peak: Float = 0.0001
        for i in 0..<Self.length { peak = max(peak, abs(left[i]), abs(right[i])) }
        let k = 0.5 / peak
        for i in 0..<Self.length { left[i] *= k; right[i] *= k }
    }
}
