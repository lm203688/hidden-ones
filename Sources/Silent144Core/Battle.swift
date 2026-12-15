import Foundation
import CoreGraphics

/// The whole battle: waves, movement, targeting, economy. Pure logic, no UI, so
/// it runs faster than real time in tests.
public final class Battle {
    public enum Phase: Equatable {
        case preparing
        case wave
        case won
        case lost
    }

    public let map: SilenceMap
    public let difficulty: Difficulty
    public let waves: [WaveSpec]

    public private(set) var towers: [Tower] = []
    public private(set) var enemies: [Enemy] = []
    public private(set) var shots: [Shot] = []
    public private(set) var phase: Phase = .preparing
    public private(set) var silence: Double
    public private(set) var integrity: Double
    public private(set) var wavesStarted: Int = 0
    public private(set) var elapsed: Double = 0
    public private(set) var kills: Int = 0

    public private(set) var freezeRemaining: Double = 0
    public private(set) var abilityCooldown: Double = 0

    private var nextEnemyID = 1
    private var nextTowerID = 1
    private var nextShotID = 1

    private var currentWave: WaveSpec?
    private var pendingSpawns = 0
    private var spawnTimer: Double = 0

    public init(map: SilenceMap, difficulty: Difficulty) {
        self.map = map
        self.difficulty = difficulty
        self.waves = WaveSpec.table(mapIndex: map.id, difficulty: difficulty.multiplier)
        self.silence = 90
        self.integrity = difficulty.integrity
    }

    // MARK: - Queries

    public var startSilence: Double { 90 }

    public var totalWaves: Int { waves.count }

    public var nextWaveNumber: Int { min(wavesStarted + 1, totalWaves) }

    public var canStartWave: Bool {
        phase == .preparing && wavesStarted < totalWaves
    }

    public func padPosition(_ index: Int) -> CGPoint {
        map.pads[index]
    }

    public func tower(atPad index: Int) -> Tower? {
        towers.first { $0.padIndex == index }
    }

    public func position(of tower: Tower) -> CGPoint {
        map.pads[tower.padIndex]
    }

    // MARK: - Building

    public func placeTower(atPad padIndex: Int, kind: TowerKind) -> Bool {
        guard phase != .won, phase != .lost else { return false }
        guard padIndex >= 0, padIndex < map.pads.count else { return false }
        guard tower(atPad: padIndex) == nil else { return false }
        guard silence >= kind.cost else { return false }
        silence -= kind.cost
        towers.append(Tower(id: nextTowerID, padIndex: padIndex, kind: kind))
        nextTowerID += 1
        return true
    }

    public func upgradeTower(id: Int) -> Bool {
        guard let index = towers.firstIndex(where: { $0.id == id }) else { return false }
        let tower = towers[index]
        guard !tower.isMaxed else { return false }
        guard silence >= tower.upgradeCost else { return false }
        silence -= tower.upgradeCost
        towers[index].level += 1
        return true
    }

    // MARK: - Ability

    public func triggerSilence() -> Bool {
        guard abilityCooldown <= 0, phase == .wave else { return false }
        freezeRemaining = 3.0
        abilityCooldown = 40
        return true
    }

    // MARK: - Waves

    @discardableResult
    public func startWave() -> Bool {
        guard canStartWave else { return false }
        let spec = waves[wavesStarted]
        currentWave = spec
        pendingSpawns = spec.count
        spawnTimer = 0
        wavesStarted += 1
        phase = .wave
        return true
    }

    // MARK: - Simulation

    /// Test hook: drop one enemy at a given distance so armour and targeting can
    /// be asserted without waiting for the right wave.
    func spawnEnemy(kind: EnemyKind, health: Double, at distance: Double) {
        enemies.append(Enemy(id: nextEnemyID, kind: kind, distance: distance, health: health))
        nextEnemyID += 1
    }

    public func tick(_ dt: Double) {
        guard dt > 0, phase != .won, phase != .lost else { return }
        let step = min(dt, 0.1)
        elapsed += step

        if abilityCooldown > 0 { abilityCooldown = max(0, abilityCooldown - step) }
        if freezeRemaining > 0 { freezeRemaining = max(0, freezeRemaining - step) }

        updateSpawning(step)
        updateEnemies(step)
        updateTowers(step)
        updateShots(step)
        resolveOutcome()
    }

    private func updateSpawning(_ dt: Double) {
        guard phase == .wave, let spec = currentWave, pendingSpawns > 0 else { return }
        spawnTimer -= dt
        if spawnTimer <= 0 {
            spawnTimer += spec.interval
            pendingSpawns -= 1
            let enemy = Enemy(id: nextEnemyID,
                              kind: spec.kind,
                              distance: 0,
                              health: spec.health)
            nextEnemyID += 1
            enemies.append(enemy)
        }
    }

    private func updateEnemies(_ dt: Double) {
        guard !enemies.isEmpty else { return }
        let frozen = freezeRemaining > 0
        var survivors: [Enemy] = []
        survivors.reserveCapacity(enemies.count)

        for var enemy in enemies {
            let slowFactor = enemy.slowed > 0 ? 0.5 : 1.0
            let speed = enemy.kind.speed * slowFactor * (frozen ? 0 : 1)
            enemy.distance += speed * dt
            if enemy.slowed > 0 { enemy.slowed = max(0, enemy.slowed - dt) }

            if enemy.distance >= map.path.length {
                integrity = max(0, integrity - enemy.kind.leakDamage)
                continue
            }
            survivors.append(enemy)
        }
        enemies = survivors
    }

    private func updateTowers(_ dt: Double) {
        guard !towers.isEmpty else { return }
        for i in towers.indices {
            towers[i].cooldown = max(0, towers[i].cooldown - dt)
            let tower = towers[i]
            guard tower.cooldown <= 0 else { continue }
            let origin = map.pads[tower.padIndex]
            guard let target = nearestEnemy(to: origin, within: tower.range) else { continue }

            let targetPoint = map.path.point(at: target.distance)
            let rawDamage = tower.damage
            applyDamage(rawDamage, to: target.id)

            if tower.kind.splash > 0 {
                for enemy in enemies where enemy.id != target.id {
                    let p = map.path.point(at: enemy.distance)
                    let dx = Double(p.x - targetPoint.x)
                    let dy = Double(p.y - targetPoint.y)
                    if (dx * dx + dy * dy).squareRoot() <= tower.kind.splash {
                        applyDamage(rawDamage * 0.55, to: enemy.id)
                    }
                }
            }

            shots.append(Shot(id: nextShotID,
                              from: CGPointLike(x: Double(origin.x), y: Double(origin.y)),
                              to: CGPointLike(x: Double(targetPoint.x), y: Double(targetPoint.y)),
                              life: 0.13))
            nextShotID += 1
            towers[i].cooldown = 1.0 / tower.kind.shotsPerSecond
        }
    }

    private func applyDamage(_ amount: Double, to enemyID: Int) {
        guard let index = enemies.firstIndex(where: { $0.id == enemyID }) else { return }
        let armor = enemies[index].kind.armor
        let applied = max(amount - armor, amount * 0.25)
        enemies[index].health -= applied
        if enemies[index].health <= 0 {
            silence += enemies[index].kind.reward
            kills += 1
            enemies.remove(at: index)
        }
    }

    private func nearestEnemy(to origin: CGPoint, within range: Double) -> Enemy? {
        var best: Enemy?
        var bestDistance = range
        for enemy in enemies {
            let p = map.path.point(at: enemy.distance)
            let dx = Double(p.x - origin.x)
            let dy = Double(p.y - origin.y)
            let d = (dx * dx + dy * dy).squareRoot()
            if d <= bestDistance {
                bestDistance = d
                best = enemy
            }
        }
        // Prefer the enemy closest to the core when several are in reach.
        if let best, enemies.count > 1 {
            let inRange = enemies.filter { enemy in
                let p = map.path.point(at: enemy.distance)
                let dx = Double(p.x - origin.x)
                let dy = Double(p.y - origin.y)
                return (dx * dx + dy * dy).squareRoot() <= range
            }
            return inRange.max { $0.distance < $1.distance } ?? best
        }
        return best
    }

    private func updateShots(_ dt: Double) {
        guard !shots.isEmpty else { return }
        for i in shots.indices { shots[i].life -= dt }
        shots.removeAll { $0.life <= 0 }
    }

    private func resolveOutcome() {
        if integrity <= 0 {
            phase = .lost
            return
        }
        guard phase == .wave else { return }
        if pendingSpawns == 0 && enemies.isEmpty {
            if wavesStarted >= waves.count {
                phase = .won
            } else {
                phase = .preparing
                currentWave = nil
            }
        }
    }
}

#if DEBUG
extension Battle {
    /// CI screenshot hook: fill the field without playing twenty waves first.
    public func grantSilenceForPreview(_ amount: Double) {
        silence += amount
    }

    /// CI screenshot hook: keep a deep wave alive long enough to be captured.
    public func grantIntegrityForPreview(_ amount: Double) {
        integrity += amount
    }
}
#endif