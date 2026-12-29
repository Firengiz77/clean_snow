import simd

/// Qalınlıqdan görünən səthin hündürlüyü: qar + xırda dalğalar. Təmiz yerdə dalğa yoxdur.
struct SnowRelief: Sendable {
    private let ripple: [Float]

    init(grid: SnowGrid) {
        var random = SeededRandom(seed: 42)
        ripple = (0..<(grid.columns * grid.rows)).map { i in
            let p = grid.center(i % grid.columns, i / grid.columns)
            // İri külək dalğası, üstündə ondan xırdası və dənəvər pürüz.
            let drift = sin(p.x * 2.1 + sin(p.y * 1.3) * 1.5) * sin(p.y * 1.7 + 0.8)
            let wave = sin(p.x * 9 + sin(p.y * 5) * 1.3) * sin(p.y * 7.3 + sin(p.x * 4) * 1.6)
            return drift * 0.014 + wave * 0.011 + Float.random(in: -0.006...0.006, using: &random)
        }
    }

    func height(_ i: Int, thickness h: Float) -> Float {
        max(0, h + ripple[i] * min(h * 12, 1.9))
    }
}
