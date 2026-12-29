import simd

/// Səhər küçədən keçən bir adam.
struct Walker {
    struct Pose {
        var position: SIMD2<Float>
        var heading: SIMD2<Float>
        /// 0 ayaq üstə, 1 yerdə uzanıb.
        var fall: Float
    }

    let path: [SIMD2<Float>]
    let length: Float
    /// Yolun hansı məsafəsində sürüşür.
    var slipAt: Float?
    private(set) var time: Float = 0

    init(path: [SIMD2<Float>]) {
        self.path = path
        length = zip(path, path.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
    }

    mutating func advance(_ dt: Float) { time += dt }

    func isDone(_ rules: NightRules) -> Bool { time >= rules.walkTime + (slipAt == nil ? 0 : rules.slipTime) }

    func pose(_ rules: NightRules) -> Pose {
        let speed = length / rules.walkTime
        var walked = time * speed, fall: Float = 0
        if let slipAt, walked > slipAt {
            let t = (time - slipAt / speed) / rules.slipTime
            walked = max(slipAt, walked - rules.slipTime * speed)
            // Tez yıxılır, bir az uzanır, yavaş qalxır.
            if t < 1 { fall = min(1, t / 0.2) * min(1, (1 - t) / 0.35) }
        }
        return point(at: walked, fall: fall)
    }

    private func point(at walked: Float, fall: Float) -> Pose {
        var left = walked
        var heading = SIMD2<Float>(0, 1)
        for (a, b) in zip(path, path.dropFirst()) {
            let d = distance(a, b)
            guard d > 0 else { continue }
            heading = (b - a) / d
            if left <= d { return Pose(position: a + heading * left, heading: heading, fall: fall) }
            left -= d
        }
        return Pose(position: path.last ?? .zero, heading: heading, fall: fall)
    }
}

/// Adamlar üçün ən təmiz yolu tapır.
enum MorningPlan {
    private static let block = 4

    static func walkers(grid: SnowGrid, layout: StreetLayout, rules: NightRules) -> [Walker] {
        var walkers = layout.walks.compactMap { walk in
            path(from: walk.from, to: walk.to, grid: grid).map(Walker.init(path:))
        }
        // Qara rast gələn ilk adam sürüşür, qalanları yıxılmır.
        for i in walkers.indices {
            if let d = firstSnow(on: walkers[i].path, grid: grid, limit: rules.slipThickness) {
                walkers[i].slipAt = d
                break
            }
        }
        return walkers
    }

    static func firstSnow(on path: [SIMD2<Float>], grid: SnowGrid, limit: Float) -> Float? {
        var walked: Float = 0
        for (a, b) in zip(path, path.dropFirst()) {
            if grid.thickness(at: b) > limit { return walked + distance(a, b) }
            walked += distance(a, b)
        }
        return nil
    }

    /// 32 x 64 böyük xanada Dijkstra: qar yolu bahalaşdırır.
    static func path(from: SIMD2<Float>, to: SIMD2<Float>, grid: SnowGrid) -> [SIMD2<Float>]? {
        let w = grid.columns / block, h = grid.rows / block
        var cost = [Float](repeating: 0, count: w * h)
        for y in 0..<h {
            for x in 0..<w {
                var sum: Float = 0
                for dy in 0..<block {
                    for dx in 0..<block {
                        let i = (y * block + dy) * grid.columns + x * block + dx
                        sum += grid.blocked[i] ? .infinity : grid.thickness[i]
                    }
                }
                cost[y * w + x] = 1 + sum / Float(block * block) * 60
            }
        }
        func node(_ p: SIMD2<Float>) -> Int {
            let c = grid.cell(at: p)
            return min(max(c.y / block, 0), h - 1) * w + min(max(c.x / block, 0), w - 1)
        }
        let start = node(from), goal = node(to)
        guard cost[start].isFinite, cost[goal].isFinite else { return nil }

        var best = [Float](repeating: .infinity, count: w * h)
        var previous = [Int](repeating: -1, count: w * h)
        var open: Set<Int> = [start]
        best[start] = 0
        while let current = open.min(by: { (best[$0], $0) < (best[$1], $1) }) {
            if current == goal { break }
            open.remove(current)
            let x = current % w, y = current / w
            for dy in -1...1 {
                for dx in -1...1 where dx != 0 || dy != 0 {
                    let nx = x + dx, ny = y + dy
                    guard nx >= 0, nx < w, ny >= 0, ny < h else { continue }
                    // Maşının küncündən çəpəki keçmək olmaz.
                    guard cost[y * w + nx].isFinite, cost[ny * w + x].isFinite else { continue }
                    let n = ny * w + nx
                    let total = best[current] + cost[n] * (dx != 0 && dy != 0 ? 1.414 : 1)
                    if total < best[n] {
                        best[n] = total
                        previous[n] = current
                        open.insert(n)
                    }
                }
            }
        }
        guard best[goal].isFinite else { return nil }
        var nodes = [goal]
        while let last = nodes.last, last != start { nodes.append(previous[last]) }
        let size = Float(block) * grid.config.cellSize
        return nodes.reversed().map {
            [(Float($0 % w) + 0.5 - Float(w) / 2) * size, (Float($0 / w) + 0.5 - Float(h) / 2) * size]
        }
    }
}
