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
    let config: SnowConfig
    let columns: Int
    let rows: Int
    private(set) var thickness: [Float]
    private(set) var kind: [SnowKind]
    /// Kürəyin və ya sürüşən qarın toxunduğu xanalar.
    private(set) var disturbed: [Bool]
    /// Kürəyin son keçdiyi istiqamət, ikiqat bucaqla (cos 2a, sin 2a): irəli və geri eyni izdir. Keçməyibsə sıfır.
    private(set) var trail: [SIMD2<Float>]
    /// Maşın və divarlar: bura qar girmir.
    let blocked: [Bool]
    /// Hələ sürüşə bilən sahə.
    private(set) var active: CellRect?
    /// Görüntünün hələ oxumadığı dəyişiklik.
    private var changed: CellRect?
    private var slidePhase = 0

    init(config: SnowConfig = SnowConfig(), isBlocked: (SIMD2<Float>) -> Bool = { _ in false }) {
        self.config = config
        columns = config.columns
        rows = config.rows
        let count = config.columns * config.rows
        thickness = Array(repeating: 0, count: count)
        kind = Array(repeating: .fresh, count: count)
        disturbed = Array(repeating: false, count: count)
        trail = Array(repeating: .zero, count: count)
        var mask = Array(repeating: false, count: count)
        for y in 0..<config.rows {
            for x in 0..<config.columns {
                mask[y * config.columns + x] = isBlocked(Self.center(x, y, config))
            }
        }
        blocked = mask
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

    func fill(kind kindAt: (SIMD2<Float>) -> SnowKind = { _ in .fresh }) {
        for y in 0..<rows {
            for x in 0..<columns {
                let i = y * columns + x
                guard !blocked[i] else { continue }
                let p = center(x, y)
                let wave = sin(p.x * 1.7 + p.y * 0.6) * 0.6 + sin(p.y * 2.3 - p.x * 0.9) * 0.4
                thickness[i] = max(0, config.initialThickness + config.initialVariation * wave)
                kind[i] = kindAt(p)
            }
        }
        markChanged(CellRect(minX: 0, maxX: columns - 1, minY: 0, maxY: rows - 1))
    }

    func set(_ value: Float, x: Int, y: Int) {
        let i = y * columns + x
        guard !blocked[i] else { return }
        thickness[i] = max(0, value)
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

    /// Qarı bir xanadan başqasına köçürür.
    func move(from: Int, to: Int) {
        thickness[to] += thickness[from]
        thickness[from] = 0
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
            let rate = config.slideRate, epsilon = config.slideEpsilon
            var next: CellRect?
            // Hər keçiddə istiqamət dəyişir ki, qar bir tərəfə meyl etməsin.
            slidePhase = (slidePhase + 1) & 3
            let flipX = slidePhase & 1 == 1, flipY = slidePhase & 2 == 2
            let hasWall = !wall.isEmpty

            thickness.withUnsafeMutableBufferPointer { h in
                func flow(_ i: Int, _ j: Int, _ x: Int, _ y: Int) {
                    let diff = h[i] - h[j]
                    let excess = abs(diff) - limit
                    guard excess > epsilon, !blocked[i], !blocked[j] else { return }
                    if hasWall && (wall.contains(i) || wall.contains(j)) { return }
                    let high = diff > 0 ? i : j, low = diff > 0 ? j : i
                    let amount = min(excess * rate, h[high])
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
                        if y + 1 < rows { flow(i, i + columns, x, y) }
                    }
                }
            }
            active = next
            if let next { markChanged(next) }
        }
    }
}
