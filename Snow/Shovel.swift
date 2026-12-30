import simd

/// Bir kadrda kürəyin nə etdiyi: səs, titrəyiş və görüntü üçün.
struct ShovelContact: Equatable, Sendable {
    var speed: Float = 0
    /// Tiyənin qabağındakı qar, m³.
    var load: Float = 0
    /// Bu kadrda ilk dəfə qoparılan qar, növlər üzrə m³.
    var fresh: Float = 0
    var hard: Float = 0
    var ice: Float = 0
    /// Qarüfürənin bu kadrda udduğu qar, m³.
    var thrown: Float = 0
}

/// Barmağın ardınca gedən kürək. Qarı itələyir, özündə saxlamır.
struct Shovel {
    private(set) var position: SIMD2<Float>
    /// Baxdığı istiqamət, vahid vektor.
    private(set) var heading: SIMD2<Float> = [0, -1]
    private(set) var isDown = false
    private(set) var contact = ShovelContact()
    private var walk: Float = 0
    private var spin: Float = 0
    let config: SnowConfig

    init(position: SIMD2<Float>, config: SnowConfig) {
        self.position = position
        self.config = config
    }

    /// Eyni yerdə başqa alət. Geniş tiyə maşının yanına sığmırsa, ən yaxın sığan yerə çəkilir. Yer yoxdursa nil.
    func swapped(to config: SnowConfig, isWalking: Bool, on grid: SnowGrid) -> Shovel? {
        var new = Shovel(position: position, config: config)
        new.heading = heading
        if new.fits(position, heading, grid) { return new }

        let start = body
        /// Oyunçu maşının içindən keçib o biri tərəfə düşməməlidir.
        func isReachable(_ p: SIMD2<Float>) -> Bool {
            guard isWalking else { return true }
            guard new.bodyFits(p, grid) else { return false }
            let n = max(1, Int((distance(start, p) / config.cellSize).rounded(.up)))
            return !bodyFits(start, grid) || (0...n).allSatisfy { grid.freeIndex(at: start + (p - start) * Float($0) / Float(n)) != nil }
        }
        var best = Float.infinity
        for turn in 0...24 {
            // 0, 15, -15, 30, ... dərəcə: mümkün qədər az dönür.
            let angle = Float((turn + 1) / 2) * .pi / 12 * (turn % 2 == 0 ? -1 : 1)
            let h = SIMD2<Float>(heading.x * cos(angle) - heading.y * sin(angle), heading.x * sin(angle) + heading.y * cos(angle))
            for ring in 0...20 {
                let far = Float(ring) * 0.15, cost = far + abs(angle) * 0.6
                guard cost < best else { break }
                for k in 0..<(ring == 0 ? 1 : 16) {
                    let a = Float(k) * .pi / 8
                    // Gözdən baxışda adam yerində qalır, alət onun ətrafında dönür.
                    let shift = SIMD2(cos(a), sin(a)) * far, p = isWalking ? start + shift + h * config.bodyReach : position + shift
                    guard new.fits(p, h, grid), isReachable(p - h * config.bodyReach) else { continue }
                    new.position = p
                    new.heading = h
                    best = cost
                    break
                }
            }
        }
        return best.isFinite ? new : nil
    }

    private var side: SIMD2<Float> { [-heading.y, heading.x] }

    /// Barmaq toxunanda kürək oraya qoyulur. Maneənin üstünə qoyulmur.
    @discardableResult
    mutating func place(at p: SIMD2<Float>, on grid: SnowGrid) -> Bool {
        for candidate in [heading, [0, -1], [1, 0], [0, 1], [-1, 0]] where fits(p, candidate, grid) {
            position = p
            heading = candidate
            isDown = true
            return true
        }
        return false
    }

    mutating func lift(from grid: SnowGrid) {
        guard isDown else { return }
        isDown = false
        contact = ShovelContact()
        grid.activate(box(on: grid, reach: config.loadReach))
    }

    mutating func update(dt rawDt: Float, target: SIMD2<Float>?, on grid: SnowGrid) {
        let dt = min(max(rawDt, 0), config.maxFrameTime)
        guard isDown, let target, dt > 0 else { contact = ShovelContact(); return }

        contact = ShovelContact(load: measureLoad(on: grid))
        let start = position
        // Yük artdıqca həm gecikmə böyüyür, həm sürət azalır.
        let weight = (1 + contact.load / config.heavyLoad) * (1 + grip(on: grid))
        var step = (target - position) * (1 - exp(-dt / (config.followTime * weight * (isOnIce(grid) ? 2.2 : 1))))
        let limit = config.maxSpeed / weight * hill(target - position, grid) * dt
        if length(step) > limit { step = normalize(step) * limit }

        let distance = length(step)
        guard distance > 1e-5 else { return }
        turn(toward: step / distance, speed: distance / dt, dt: dt, on: grid)

        let count = max(1, Int((distance / (config.cellSize * config.maxSubstepCells)).rounded(.up)))
        let part = step / Float(count)
        for _ in 0..<count {
            guard advance(part, on: grid) else { break }
            sweep(on: grid, travel: distance / Float(count))
        }
        contact.speed = length(position - start) / dt
    }

    // MARK: Gözdən idarə

    /// Kürəyi tutan adamın durduğu yer.
    var body: SIMD2<Float> { position - heading * config.bodyReach }

    /// `input.y` irəli/geri, `input.x` sağa/sola (-1...1). Geri gedəndə kürək qalxır.
    mutating func drive(dt rawDt: Float, input: SIMD2<Float>, isRaised: Bool, on grid: SnowGrid) {
        let dt = min(max(rawDt, 0), config.maxFrameTime)
        guard dt > 0 else { return }
        if isRaised || input.y < -0.1 { lift(from: grid) } else if input.y > 0.1 { isDown = true }

        contact = ShovelContact(load: isDown ? measureLoad(on: grid) : 0)
        let weight = (1 + contact.load / config.bodyHeavyLoad) * (isDown ? 1 + grip(on: grid) : 1)
        // Buzun üstündə sürət yavaş yığılır və yavaş sönür.
        let ease = 1 - exp(-dt / config.walkEase), glide = 1 - exp(-dt / (config.walkEase * (isOnIce(grid) ? 5 : 1)))
        walk += (input.y * (input.y > 0 ? config.walkSpeed / weight : config.backSpeed) * hill(heading * input.y, grid) - walk) * glide
        spin += (input.x * config.bodyTurnRate / weight.squareRoot() - spin) * ease

        // Dönəndə tiyənin ucu ən uzağa gedir, alt-addım ona görə seçilir.
        let reach = config.bodyReach + config.bladeWidth / 2
        let travel = max(abs(walk), abs(spin) * reach) * dt
        guard travel > 1e-5 else { return }
        let count = max(1, Int((travel / (config.cellSize * config.maxSubstepCells)).rounded(.up)))
        let start = position
        for _ in 0..<count {
            swing(spin * dt / Float(count), on: grid)
            step(walk * dt / Float(count), on: grid)
            if isDown { sweep(on: grid, travel: travel / Float(count)) }
        }
        contact.speed = length(position - start) / dt
    }

    private func isOnIce(_ grid: SnowGrid) -> Bool { grid.freeIndex(at: position).map { grid.slick[$0] } ?? false }

    /// Yamacda yuxarı ağır, aşağı yüngül gedilir.
    private func hill(_ way: SIMD2<Float>, _ grid: SnowGrid) -> Float {
        let far = length(way)
        return far > 1e-4 ? 1 + 0.9 * grid.config.downhill * way.y / far : 1
    }

    private func stands(_ p: SIMD2<Float>, _ h: SIMD2<Float>, _ grid: SnowGrid) -> Bool {
        fits(p, h, grid) && (bodyFits(p - h * config.bodyReach, grid) || !bodyFits(body, grid))
    }

    private func bodyFits(_ p: SIMD2<Float>, _ grid: SnowGrid) -> Bool {
        let r = config.bodyRadius
        return [SIMD2(r, 0), SIMD2(-r, 0), SIMD2(0, r), SIMD2(0, -r)].allSatisfy { grid.freeIndex(at: p + $0) != nil }
    }

    /// Bədən yerində dönür. Yer yoxdursa bir az geri çəkilir və ya tiyənin ətrafında dolanır ki, ilişib qalmasın.
    private mutating func swing(_ angle: Float, on grid: SnowGrid) {
        guard abs(angle) > 1e-6 else { return }
        let h = normalize(SIMD2<Float>(heading.x * cos(angle) - heading.y * sin(angle), heading.x * sin(angle) + heading.y * cos(angle)))
        let back = heading * config.cellSize * config.maxSubstepCells
        for p in [body + h * config.bodyReach, body - back + h * config.bodyReach, position, position - back] where stands(p, h, grid) {
            position = p
            heading = h
            return
        }
    }

    /// Maneə çəpəkidirsə, onun boyunca sürüşür.
    private mutating func step(_ amount: Float, on grid: SnowGrid) {
        let move = heading * amount
        for option in [move, SIMD2(move.x, 0), SIMD2(0, move.y)] where option != .zero && stands(position + option, heading, grid) {
            position += option
            return
        }
    }

    // MARK: Hərəkət

    private mutating func turn(toward direction: SIMD2<Float>, speed: Float, dt: Float, on grid: SnowGrid) {
        guard speed > config.minTurnSpeed else { return }
        let cross = heading.x * direction.y - heading.y * direction.x
        let angle = atan2(cross, dot(heading, direction))
        // Yavaş hərəkətdə dönmə də yumşaq olur.
        let limit = config.turnRate * dt * min(1, speed / 1.5)
        let a = min(max(angle, -limit), limit)
        let turned = SIMD2<Float>(heading.x * cos(a) - heading.y * sin(a), heading.x * sin(a) + heading.y * cos(a))
        if fits(position, normalize(turned), grid) { heading = normalize(turned) }
    }

    /// Maneəyə dəyəndə onun boyunca sürüşür, mümkün deyilsə dayanır.
    private mutating func advance(_ step: SIMD2<Float>, on grid: SnowGrid) -> Bool {
        for option in [step, SIMD2(step.x, 0), SIMD2(0, step.y)] where option != .zero && fits(position + option, heading, grid) {
            position += option
            return true
        }
        return false
    }

    /// Tiyənin heç bir nöqtəsi maşına, divara və ya küçədən kənara düşmür.
    private func fits(_ p: SIMD2<Float>, _ h: SIMD2<Float>, _ grid: SnowGrid) -> Bool {
        let s = SIMD2<Float>(-h.y, h.x)
        let half = config.bladeWidth / 2
        let n = Int((config.bladeWidth / (config.cellSize * 0.8)).rounded(.up))
        for i in 0...n {
            let across = s * (-half + config.bladeWidth * Float(i) / Float(n))
            for back in [0, config.bladeDepth / 2, config.bladeDepth] where grid.freeIndex(at: p + across - h * back) == nil {
                return false
            }
        }
        return true
    }

    // MARK: Qar

    private func box(on grid: SnowGrid, reach: Float) -> CellRect {
        let r = config.bladeWidth / 2 + reach
        let a = grid.cell(at: position - SIMD2(repeating: r)), b = grid.cell(at: position + SIMD2(repeating: r))
        return CellRect(minX: a.x, maxX: b.x, minY: a.y, maxY: b.y)
    }

    private func forEachCell(on grid: SnowGrid, back: Float, front: Float, _ body: (Int, SIMD2<Float>, Float) -> Void) {
        guard let r = grid.clamped(box(on: grid, reach: max(back, front))) else { return }
        let half = config.bladeWidth / 2
        for y in r.minY...r.maxY {
            for x in r.minX...r.maxX {
                let p = grid.center(x, y)
                let along = dot(p - position, heading), across = dot(p - position, side)
                guard abs(across) <= half, along >= -back, along <= front else { continue }
                body(y * grid.columns + x, p, across)
            }
        }
    }

    /// Tiyənin altındakı qarı qabağa köçürür, artığı yanlara sürüşür.
    private mutating func sweep(on grid: SnowGrid, travel: Float) {
        var blade = Set<Int>()
        var moves: [(Int, SIMD2<Float>, Float)] = []
        forEachCell(on: grid, back: config.bladeDepth, front: 0) { i, p, across in
            blade.insert(i)
            grid.markTrail(i, heading: heading)
            if grid.thickness[i] > 0 { moves.append((i, p, across)) }
        }
        let cell = config.cellSize
        for (i, p, across) in moves {
            if grid.kind[i] == .fresh, grid.bonded[i] == 0 {
                if !grid.disturbed[i] { contact.fresh += grid.thickness[i] * grid.cellArea }
            } else {
                let freed = grid.loosen(i, travel: travel) * grid.cellArea
                if grid.kind[i] == .hard { contact.hard += freed } else { contact.ice += freed }
            }
            guard grid.loose(i) > 0 else { continue }
            if config.throwReach > 0 {
                contact.thrown += grid.take(i) * grid.cellArea
                continue
            }
            let ahead = p + heading * (cell - dot(p - position, heading))
            // Qabaq tutulubsa, qar yana çıxır. Heç yer yoxdursa, yerində qalır.
            let outward = side * (across < 0 ? -cell : cell)
            var destination: Int?
            for n in 0...Int(config.bladeWidth / cell) {
                let candidates = n == 0 ? [ahead] : [ahead + outward * Float(n), ahead - outward * Float(n)]
                destination = candidates.lazy.compactMap { grid.freeIndex(at: $0) }.first { !blade.contains($0) }
                if destination != nil { break }
            }
            if let destination { grid.move(from: i, to: destination) }
        }
        grid.activate(box(on: grid, reach: config.cellSize * 3))
        grid.slide(passes: config.slidePassesPerSubstep, wall: blade)
    }

    func bladeCells(on grid: SnowGrid) -> Set<Int> {
        var cells = Set<Int>()
        forEachCell(on: grid, back: config.bladeDepth, front: 0) { i, _, _ in cells.insert(i) }
        return cells
    }

    /// Qabaqdakı qopmamış buz və bərk qarın müqaviməti.
    private func grip(on grid: SnowGrid) -> Float {
        guard config.hardDrag > 0 || config.iceDrag > 0 else { return 0 }
        var sum: Float = 0, count: Float = 0
        forEachCell(on: grid, back: config.bladeDepth, front: config.cellSize) { i, _, _ in
            count += 1
            if grid.bonded[i] > 0 { sum += grid.kind[i] == .ice ? config.iceDrag : config.hardDrag }
        }
        return count > 0 ? sum / count : 0
    }

    private func measureLoad(on grid: SnowGrid) -> Float {
        var sum: Float = 0
        forEachCell(on: grid, back: 0, front: config.loadReach) { i, _, _ in sum += grid.thickness[i] }
        return sum * grid.cellArea
    }
}
