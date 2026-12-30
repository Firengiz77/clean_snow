import simd

/// Toxunulmamış qarın növü.
enum SnowKind: UInt8, CaseIterable, Sendable { case fresh, hard, ice }

struct CellRect: Equatable, Sendable {
    var minX, maxX, minY, maxY: Int  // hər iki uc daxildir

    func union(_ o: CellRect) -> CellRect {
        CellRect(minX: min(minX, o.minX), maxX: max(maxX, o.maxX), minY: min(minY, o.minY), maxY: max(maxY, o.maxY))
    }

    func expanded(_ n: Int) -> CellRect {
        CellRect(minX: minX - n, maxX: maxX + n, minY: minY - n, maxY: maxY + n)
    }
}

/// Qar qalınlığı xəritəsi. Qar burada yalnız yerini dəyişir, heç vaxt yox olmur.
final class SnowGrid {
    private(set) var config: SnowConfig
    let columns: Int
    let rows: Int
    private(set) var thickness: [Float]
    private(set) var kind: [SnowKind]
    /// Qalınlığın yerə bərkimiş hissəsi (bərk qar, buz): özü sürüşmür, onu yalnız alət qoparır.
    private(set) var bonded: [Float]
    /// Kürəyin və ya sürüşən qarın toxunduğu xanalar.
    private(set) var disturbed: [Bool]
    /// Kürəyin son keçdiyi istiqamət, ikiqat bucaqla (cos 2a, sin 2a): irəli və geri eyni izdir. Keçməyibsə sıfır.
    private(set) var trail: [SIMD2<Float>]
    /// Maşın və divarlar: bura qar girmir.
    let blocked: [Bool]
    /// Donmuş gölməçə: kürək sürüşür.
    let slick: [Bool]
    /// Hələ sürüşə bilən sahə.
    private(set) var active: CellRect?
    /// Görüntünün hələ oxumadığı dəyişiklik.
    private var changed: CellRect?
    private var slidePhase = 0
    /// Yağan qarın toxunduğu, görüntünün hələ oxumadığı sətirlər.
    private var snowed: CellRect?
    private var fallClock: Float = 0
    private var rowClock: [Float]
    private var nextRow = 0
    /// Gecə boyu göydən əlavə olunan qar, m³.
    private(set) var fallen: Double = 0

    init(config: SnowConfig = SnowConfig(), isBlocked: (SIMD2<Float>) -> Bool = { _ in false }, isSlick: (SIMD2<Float>) -> Bool = { _ in false }) {
        self.config = config
        columns = config.columns
        rows = config.rows
        let count = config.columns * config.rows
        thickness = Array(repeating: 0, count: count)
        kind = Array(repeating: .fresh, count: count)
        bonded = Array(repeating: 0, count: count)
        disturbed = Array(repeating: false, count: count)
        rowClock = Array(repeating: 0, count: config.rows)
        trail = Array(repeating: .zero, count: count)
        var mask = Array(repeating: false, count: count)
        for y in 0..<config.rows {
            for x in 0..<config.columns {
                mask[y * config.columns + x] = isBlocked(Self.center(x, y, config))
            }
        }
        blocked = mask
        slick = (0..<count).map { isSlick(Self.center($0 % config.columns, $0 / config.columns, config)) }
    }

    /// Başqa alət: dişi və atma məsafəsi dəyişir, qarın özü və gecənin qalınlığı qalır.
    func adopt(_ tool: SnowConfig) {
        var new = tool
        (new.columns, new.rows, new.cellSize) = (config.columns, config.rows, config.cellSize)
        (new.initialThickness, new.initialVariation, new.downhill) = (config.initialThickness, config.initialVariation, config.downhill)
        config = new
    }

    // MARK: Koordinatlar

    private static func center(_ x: Int, _ y: Int, _ c: SnowConfig) -> SIMD2<Float> {
        [(Float(x) + 0.5 - Float(c.columns) / 2) * c.cellSize, (Float(y) + 0.5 - Float(c.rows) / 2) * c.cellSize]
    }

    func center(_ x: Int, _ y: Int) -> SIMD2<Float> { Self.center(x, y, config) }

    func cell(at p: SIMD2<Float>) -> (x: Int, y: Int) {
        (Int((p.x / config.cellSize + Float(columns) / 2).rounded(.down)),
         Int((p.y / config.cellSize + Float(rows) / 2).rounded(.down)))
    }

    /// Şəbəkədən kənar və ya maneə olan yer üçün nil.
    func freeIndex(at p: SIMD2<Float>) -> Int? {
        let c = cell(at: p)
        guard c.x >= 0, c.x < columns, c.y >= 0, c.y < rows else { return nil }
        let i = c.y * columns + c.x
        return blocked[i] ? nil : i
    }

    func thickness(at p: SIMD2<Float>) -> Float { freeIndex(at: p).map { thickness[$0] } ?? 0 }

    func clamped(_ r: CellRect) -> CellRect? {
        let c = CellRect(minX: max(r.minX, 0), maxX: min(r.maxX, columns - 1), minY: max(r.minY, 0), maxY: min(r.maxY, rows - 1))
        return c.minX <= c.maxX && c.minY <= c.maxY ? c : nil
    }

    var cellArea: Float { config.cellSize * config.cellSize }

    /// Ümumi qar, m³. Float yığılma xətası olmasın deyə Double ilə cəmlənir.
    var totalVolume: Double { thickness.reduce(0.0) { $0 + Double($1) } * Double(cellArea) }

    // MARK: Doldurma

    /// `depth` yerə görə qalınlığı dəyişir, `stuck` təzə qarın yerə yapışan alt qatıdır, metr.
    func fill(kind kindAt: (SIMD2<Float>) -> SnowKind = { _ in .fresh }, depth: (Float, SIMD2<Float>) -> Float = { h, _ in h }, stuck: Float = 0) {
        for y in 0..<rows {
            for x in 0..<columns {
                let i = y * columns + x
                guard !blocked[i] else { continue }
                let p = center(x, y)
                let wave = sin(p.x * 1.7 + p.y * 0.6) * 0.6 + sin(p.y * 2.3 - p.x * 0.9) * 0.4
                thickness[i] = depth(max(0, config.initialThickness + config.initialVariation * wave), p)
                kind[i] = kindAt(p)
                bonded[i] = kind[i] == .fresh ? min(stuck, thickness[i]) : thickness[i]
            }
        }
        markChanged(CellRect(minX: 0, maxX: columns - 1, minY: 0, maxY: rows - 1))
    }

    func set(_ value: Float, x: Int, y: Int) {
        let i = y * columns + x
        guard !blocked[i] else { return }
        thickness[i] = max(0, value)
        bonded[i] = min(bonded[i], thickness[i])
        activate(CellRect(minX: x, maxX: x, minY: y, maxY: y))
    }

    /// Həcmi verilən sahənin boş xanalarına bərabər paylayır. Boş xana yoxdursa false.
    @discardableResult
    func add(volume: Float, where isInside: (SIMD2<Float>) -> Bool) -> Bool {
        var cells: [Int] = []
        var touched: CellRect?
        for y in 0..<rows {
            for x in 0..<columns where !blocked[y * columns + x] && isInside(center(x, y)) {
                cells.append(y * columns + x)
                let r = CellRect(minX: x, maxX: x, minY: y, maxY: y)
                touched = touched?.union(r) ?? r
            }
        }
        guard let touched, volume > 0 else { return false }
        let each = volume / cellArea / Float(cells.count)
        for i in cells { thickness[i] += each; disturbed[i] = true }
        activate(touched)
        return true
    }

    func activate(_ r: CellRect) {
        active = active?.union(r) ?? r
        markChanged(r)
    }

    private func markChanged(_ r: CellRect) { changed = changed?.union(r) ?? r }

    /// Son çağırışdan bəri dəyişən sahə.
    func takeChanges() -> CellRect? {
        defer { changed = nil }
        return changed.flatMap(clamped)
    }

    // MARK: Hərəkət

    /// Bərkiməmiş, sərbəst qar.
    func loose(_ i: Int) -> Float { max(thickness[i] - bonded[i], 0) }

    /// Üstdə görünən qarın növü: qopmamış buzun üstü açıqdırsa buzdur, üstünə qar gəlibsə təzə qar.
    func surfaceKind(_ i: Int) -> SnowKind {
        if bonded[i] > 0.003 { return loose(i) < 0.012 ? kind[i] : .fresh }
        return disturbed[i] ? .fresh : kind[i]
    }

    /// Alətin `travel` metr sürtünməsi bərkimiş qatı qoparır. Qopan qalınlığı qaytarır.
    func loosen(_ i: Int, travel: Float) -> Float {
        let bond = bonded[i]
        guard bond > 0 else { return 0 }
        let bite = kind[i] == .ice ? config.iceBite : config.hardBite
        let left = bite.isInfinite ? 0 : bond * exp(-travel * bite)
        // Son nazik pərdə birdən qopur.
        bonded[i] = left < 0.004 ? 0 : left
        return bond - bonded[i]
    }

    /// Sərbəst qarı şəbəkədən götürür (qarüfürən), qalınlığı qaytarır.
    func take(_ i: Int) -> Float {
        let amount = loose(i)
        guard amount > 0 else { return 0 }
        thickness[i] = bonded[i]
        disturbed[i] = true
        let c = (i % columns, i / columns)
        activate(CellRect(minX: c.0, maxX: c.0, minY: c.1, maxY: c.1))
        return amount
    }

    /// Atılan qar nöqtənin ətrafına tökülür. Oranı maşın tutubsa, ən yaxın boş xanalara: qar itmir.
    func drop(volume: Float, at p: SIMD2<Float>, radius: Float) {
        guard volume > 0 else { return }
        var r = radius
        while r < 40 {
            let a = cell(at: p - SIMD2(repeating: r)), b = cell(at: p + SIMD2(repeating: r))
            if let box = clamped(CellRect(minX: a.x, maxX: b.x, minY: a.y, maxY: b.y)) {
                var cells: [Int] = []
                for y in box.minY...box.maxY {
                    for x in box.minX...box.maxX where !blocked[y * columns + x] && distance(center(x, y), p) <= r { cells.append(y * columns + x) }
                }
                if !cells.isEmpty {
                    let each = volume / cellArea / Float(cells.count)
                    for i in cells { thickness[i] += each; disturbed[i] = true }
                    activate(box)
                    return
                }
            }
            r *= 1.6
        }
    }

    /// Ayaq izi: çəkmənin altında qar basılır, dibi qalır.
    func stamp(at p: SIMD2<Float>, heading h: SIMD2<Float>) {
        let a = cell(at: p - 0.25), b = cell(at: p + 0.25)
        guard let r = clamped(CellRect(minX: a.x, maxX: b.x, minY: a.y, maxY: b.y)) else { return }
        for y in r.minY...r.maxY {
            for x in r.minX...r.maxX {
                let d = center(x, y) - p, i = y * columns + x
                let along = dot(d, h) / 0.19, across = (d.x * h.y - d.y * h.x) / 0.085
                guard !blocked[i], along * along + across * across <= 1 else { continue }
                thickness[i] = min(thickness[i], max(0.024, thickness[i] * 0.25))
                bonded[i] = min(bonded[i], thickness[i])
            }
        }
        markChanged(r)
    }

    /// Yağan qar `rate` (m/s) hər yeri örtür. Kadrda bir neçə sətir işlənir ki, bütün küçə birdən yenilənməsin.
    func snow(rate: Float, dt: Float) {
        guard rate > 0, dt > 0 else { return }
        fallClock += dt
        let count = 4, last = min(nextRow + count, rows) - 1
        for y in nextRow...last {
            let amount = rate * (fallClock - rowClock[y])
            rowClock[y] = fallClock
            for i in (y * columns)..<((y + 1) * columns) where !blocked[i] {
                thickness[i] += amount
                fallen += Double(amount * cellArea)
            }
        }
        let r = CellRect(minX: 0, maxX: columns - 1, minY: nextRow, maxY: last)
        snowed = snowed?.union(r) ?? r
        nextRow = last + 1 == rows ? 0 : last + 1
    }

    /// Son çağırışdan bəri qar yağan sətirlər.
    func takeSnowed() -> CellRect? {
        defer { snowed = nil }
        return snowed
    }

    /// Sərbəst qarı bir xanadan başqasına köçürür. Bərkimiş hissə yerində qalır.
    func move(from: Int, to: Int) {
        let amount = loose(from)
        thickness[to] += amount
        thickness[from] -= amount
        disturbed[from] = true
        disturbed[to] = true
        let a = (from % columns, from / columns), b = (to % columns, to / columns)
        activate(CellRect(minX: min(a.0, b.0), maxX: max(a.0, b.0), minY: min(a.1, b.1), maxY: max(a.1, b.1)))
    }

    func markTrail(_ i: Int, heading h: SIMD2<Float>) {
        trail[i] = [h.x * h.x - h.y * h.y, 2 * h.x * h.y]
    }

    /// Çox dik yerlərdə qarı aşağı qonşuya axıdır. `wall` xanaları (tiyə) keçilməzdir.
    func slide(passes: Int, wall: Set<Int> = []) {
        for _ in 0..<passes {
            guard let start = active, let r = clamped(start.expanded(1)) else { active = nil; return }
            let limit = config.stableSlope * config.cellSize
            let lean = config.downhill * config.cellSize
            let rate = config.slideRate, epsilon = config.slideEpsilon
            var next: CellRect?
            // Hər keçiddə istiqamət dəyişir ki, qar bir tərəfə meyl etməsin.
            slidePhase = (slidePhase + 1) & 3
            let flipX = slidePhase & 1 == 1, flipY = slidePhase & 2 == 2
            let hasWall = !wall.isEmpty

            thickness.withUnsafeMutableBufferPointer { h in
                func flow(_ i: Int, _ j: Int, _ x: Int, _ y: Int, _ lean: Float = 0) {
                    let diff = h[i] - h[j] + lean
                    let excess = abs(diff) - limit
                    guard excess > epsilon, !blocked[i], !blocked[j] else { return }
                    if hasWall && (wall.contains(i) || wall.contains(j)) { return }
                    let high = diff > 0 ? i : j, low = diff > 0 ? j : i
                    let amount = min(excess * rate, h[high] - bonded[high])
                    guard amount > 0 else { return }
                    h[high] -= amount
                    h[low] += amount
                    disturbed[low] = true
                    let c = CellRect(minX: x, maxX: x + 1, minY: y, maxY: y + 1)
                    next = next?.union(c) ?? c
                }
                for sy in r.minY...r.maxY {
                    let y = flipY ? r.maxY - (sy - r.minY) : sy
                    for sx in r.minX...r.maxX {
                        let x = flipX ? r.maxX - (sx - r.minX) : sx
                        let i = y * columns + x
                        if x + 1 < columns { flow(i, i + 1, x, y) }
                        if y + 1 < rows { flow(i, i + columns, x, y, lean) }
                    }
                }
            }
            active = next
            if let next { markChanged(next) }
        }
    }
}
