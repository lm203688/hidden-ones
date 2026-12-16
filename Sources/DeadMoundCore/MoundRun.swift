import Foundation

// MARK: - Entities

public struct MoundEnemy: Identifiable, Sendable {
    public let id: Int
    public let kind: MoundEnemyKind
    public let bossIndex: Int
    public var x: Double
    public var y: Double
    public var hp: Double
    public var maxHp: Double
    public var speed: Double
    public var radius: Double
    public var damage: Double
    public var xp: Double
    public var hitClock: Double
    public var flash: Double
}

public struct MoundShot: Sendable {
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var damage: Double
    public var life: Double
    public var pierce: Int
    public var hit: [Int]
}

public struct MoundBurst: Sendable {
    public var x: Double
    public var y: Double
    public var radius: Double
    public var age: Double
    public var ttl: Double
    public var power: Double
}

public struct MoundZone: Sendable {
    public var x: Double
    public var y: Double
    public var radius: Double
    public var damage: Double
    public var life: Double
    public var pulse: Double
}

public struct MoundWeapon: Sendable, Equatable {
    public let id: Int
    public var level: Int
    public var clock: Double
}

public enum MoundPhase: Sendable {
    case running, levelUp, cleared, fallen
}

public enum MoundChoice: Hashable, Sendable {
    case newWeapon(Int)
    case upgradeWeapon(Int)
    case evolveWeapon(Int)
    case newPassive(MoundPassive)
    case upgradePassive(MoundPassive)
    case salve
    case ember

    public var title: String {
        switch self {
        case .newWeapon(let id): return MoundWeapons.spec(id).name
        case .upgradeWeapon(let id): return "\(MoundWeapons.spec(id).name)  +1"
        case .evolveWeapon(let base): return "EVOLVE · \(MoundWeapons.spec(base + MoundWeapons.baseCount).name)"
        case .newPassive(let p): return p.title
        case .upgradePassive(let p): return "\(p.title)  +1"
        case .salve: return "Brick Salve"
        case .ember: return "Ember Cache"
        }
    }

    public var detail: String {
        switch self {
        case .newWeapon(let id): return MoundWeapons.spec(id).blurb
        case .upgradeWeapon(let id):
            let s = MoundWeapons.spec(id)
            return s.evolved ? "Already evolved · more of the same" : "Level up · +24% damage"
        case .evolveWeapon(let base):
            let s = MoundWeapons.spec(base + MoundWeapons.baseCount)
            return "Evolved form · \(s.blurb)"
        case .newPassive(let p): return p.blurb
        case .upgradePassive(let p): return p.blurb
        case .salve: return "Restore 35% of max life"
        case .ember: return "+30 ash carried out of the mound"
        }
    }
}

public struct MoundStats: Sendable, Equatable {
    public var maxHp: Double = 100
    public var speed: Double = 7.6
    public var damageMult: Double = 1
    public var areaMult: Double = 1
    public var cooldownMult: Double = 1
    public var pickupRadius: Double = 3
    public var ashMult: Double = 1
}

// MARK: - Run

/// One eight-minute descent through the mound. Pure rules: no SwiftUI, no
/// audio, no persistence — the app shell wraps this and draws it.
public final class MoundRun {
    // Identity
    public let character: MoundCharacter
    public let map: MoundMap
    public let seed: UInt64
    private let meta: MoundMeta
    private var rng: MoundRNG

    // Phase
    public private(set) var phase: MoundPhase = .running
    public private(set) var time: Double = 0
    public private(set) var result: MoundResult?

    // Player
    public private(set) var playerX: Double = MoundConfig.world / 2
    public private(set) var playerY: Double = MoundConfig.world / 2
    public private(set) var hp: Double = 100
    public private(set) var moveX: Double = 0
    public private(set) var moveY: Double = 0
    public private(set) var facingX: Double = 0
    public private(set) var facingY: Double = -1
    public private(set) var stats = MoundStats()

    // Growth
    public private(set) var level: Int = 1
    public private(set) var xp: Double = 0
    public private(set) var xpNext: Double = 12
    public private(set) var kills: Int = 0
    public private(set) var weapons: [MoundWeapon] = []
    public private(set) var passives: [MoundPassive: Int] = [:]
    public private(set) var pendingLevelUps: Int = 0
    public private(set) var choices: [MoundChoice] = []

    // Echo
    public private(set) var echoCharges: Int = 0
    public private(set) var echoPulses: Int = 0
    private var echoFraction: Double = 0

    // Field
    public private(set) var enemies: [MoundEnemy] = []
    public private(set) var shots: [MoundShot] = []
    public private(set) var bursts: [MoundBurst] = []
    public private(set) var zones: [MoundZone] = []
    public private(set) var surgesTriggered: Int = 0
    public private(set) var bossesDefeated: Int = 0
    public private(set) var surgeUntil: Double = -1
    public private(set) var bossIndex: Int = -1

    // Counters the shell listens to
    public private(set) var hurtCount: Int = 0
    public private(set) var novaCount: Int = 0
    public private(set) var levelUpCount: Int = 0
    private var bonusAsh: Double = 0
    private var nextEnemyID: Int = 1
    private var spawnClock: Double = 0
    private var invulnClock: Double = 0
    private let playerRadius: Double = 0.5

    public init(character: MoundCharacter, mapID: Int, seed: UInt64, meta: MoundMeta) {
        self.character = character
        self.map = MoundMaps.map(mapID)
        self.seed = seed
        self.meta = meta
        self.rng = MoundRNG(seed: seed ^ (UInt64(mapID) << 32))
        self.weapons = [MoundWeapon(id: character.startWeapon, level: 1, clock: 0.4)]
        recomputeStats()
        self.hp = stats.maxHp
        self.xpNext = Self.xpForLevel(1)
    }

    // MARK: Derived

    public var maxHp: Double { stats.maxHp }
    public var hp01: Double { min(max(hp / max(stats.maxHp, 1), 0), 1) }
    public var xp01: Double { min(max(xp / max(xpNext, 1), 0), 1) }
    public var echo01: Double { Double(echoCharges) / Double(MoundConfig.echoMax) }
    public var time01: Double { min(time / MoundConfig.runLength, 1) }
    public var isSurge: Bool { time < surgeUntil }
    public var surged: Bool { surgeUntil > 0 }

    public var passiveLevel: (MoundPassive) -> Int {
        { [passives] p in passives[p] ?? 0 }
    }

    public var currentBossName: String? {
        guard bossIndex >= 0, bossIndex < MoundBosses.all.count else { return nil }
        return MoundBosses.all[bossIndex].name
    }

    /// Experience needed to leave `level`. Quadratic-ish so a strong run lands
    /// around level 30 by the eight-minute bell.
    public static func xpForLevel(_ level: Int) -> Double {
        5 + 1.5 * pow(Double(max(level, 1)), 1.3)
    }

    private func recomputeStats() {
        var s = MoundStats()
        let lv: (MoundPassive) -> Double = { p in Double(self.passives[p] ?? 0) }
        s.maxHp = character.maxHp + lv(.bulk) * 14 + Double(meta.ownedCount(.vigor)) * 4
        s.speed = character.speed * (1 + 0.05 * lv(.tempo)) * (1 + 0.015 * Double(meta.ownedCount(.swift)))
        s.damageMult = character.damageMult * (1 + 0.10 * lv(.heat)) * (1 + 0.03 * Double(meta.ownedCount(.might)))
        s.areaMult = character.areaMult * (1 + 0.09 * lv(.reach))
        s.cooldownMult = character.cooldownMult * (1 - 0.06 * lv(.pace)) * (1 - 0.015 * Double(meta.ownedCount(.swift)))
        s.pickupRadius = 3.0 * (1 + 0.12 * lv(.gleam)) * (1 + 0.04 * Double(meta.ownedCount(.fortune)))
        s.ashMult = character.ashMult * (1 + 0.12 * lv(.gleam)) * (1 + 0.04 * Double(meta.ownedCount(.fortune)))
        stats = s
    }

    // MARK: Input

    /// Movement stick, components in −1…1; length is clamped to 1.
    public func setMove(_ dx: Double, _ dy: Double) {
        let len = (dx * dx + dy * dy).squareRoot()
        guard len > 0.001 else { moveX = 0; moveY = 0; return }
        let k = min(len, 1) / len
        moveX = dx * k
        moveY = dy * k
        facingX = moveX / max(min(len, 1), 0.001)
        facingY = moveY / max(min(len, 1), 0.001)
        let fl = (facingX * facingX + facingY * facingY).squareRoot()
        if fl > 0.001 { facingX /= fl; facingY /= fl }
    }

    // MARK: Tick

    public func tick(_ dt: Double) {
        guard phase == .running, result == nil else { return }
        let step = min(max(dt, 0), 0.05)
        guard step > 0 else { return }

        time += step
        if invulnClock > 0 { invulnClock -= step }
        triggerSurges()
        spawnStep(step)
        movePlayer(step)
        moveEnemies(step)
        fireWeapons(step)
        moveShots(step)
        pulseZones(step)
        sweepDead()
        decayEffects(step)
        drainLevelUps()
        checkEnd()
    }

    // MARK: Surges & spawning

    private func triggerSurges() {
        while surgesTriggered < MoundConfig.surgeTimes.count && time >= MoundConfig.surgeTimes[surgesTriggered] {
            let index = surgesTriggered
            surgesTriggered += 1
            surgeUntil = time + MoundConfig.surgeLength
            spawnBoss(index)
        }
    }

    private func spawnBoss(_ index: Int) {
        guard index < MoundBosses.all.count, enemies.count < MoundConfig.maxEnemies else { return }
        let spec = MoundBosses.all[index]
        let angle = rng.range(0, 2 * Double.pi)
        let dist = 15.0
        let x = min(max(playerX + cos(angle) * dist, 2), MoundConfig.world - 2)
        let y = min(max(playerY + sin(angle) * dist, 2), MoundConfig.world - 2)
        enemies.append(MoundEnemy(id: nextEnemyID, kind: .boss, bossIndex: index,
                                  x: x, y: y,
                                  hp: spec.hp * map.enemyHp, maxHp: spec.hp * map.enemyHp,
                                  speed: spec.speed * map.enemySpeed, radius: spec.radius,
                                  damage: spec.damage, xp: 40, hitClock: 0, flash: 0))
        nextEnemyID += 1
        bossIndex = index
        bursts.append(MoundBurst(x: x, y: y, radius: 7, age: 0, ttl: 0.9, power: 1))
        HapticsHub.shared.ring()
    }

    private func spawnInterval() -> Double {
        let base = 0.95 * pow(0.22, min(time, MoundConfig.runLength) / MoundConfig.runLength)
        let surge = isSurge ? 0.42 : 1.0
        return base * surge / max(map.spawnRate, 0.1)
    }

    private func spawnStep(_ step: Double) {
        spawnClock -= step
        guard spawnClock <= 0 else { return }
        spawnClock = spawnInterval()
        guard enemies.count < MoundConfig.maxEnemies else { return }
        let kind = rollKind()
        let angle = rng.range(0, 2 * Double.pi)
        let dist = rng.range(16, 22)
        let x = min(max(playerX + cos(angle) * dist, 1.5), MoundConfig.world - 1.5)
        let y = min(max(playerY + sin(angle) * dist, 1.5), MoundConfig.world - 1.5)
        let grow = (1 + time / 60 * 0.34) * map.enemyHp
        var baseHp = 10.0, speed = 2.5, radius = 0.55, dmg = 5.0, xp = 1.0
        switch kind {
        case .ash: break
        case .husk: baseHp = 7; speed = 4.4; radius = 0.45; dmg = 4; xp = 1
        case .brick: baseHp = 40; speed = 1.7; radius = 0.85; dmg = 10; xp = 3
        case .wailer: baseHp = 18; speed = 3.1; radius = 0.58; dmg = 7; xp = 2
        case .elite: baseHp = 130; speed = 2.5; radius = 1.10; dmg = 15; xp = 10
        case .boss: baseHp = 1200; speed = 3; radius = 1.8; dmg = 20; xp = 40
        }
        enemies.append(MoundEnemy(id: nextEnemyID, kind: kind, bossIndex: -1,
                                  x: x, y: y, hp: baseHp * grow, maxHp: baseHp * grow,
                                  speed: speed * map.enemySpeed, radius: radius,
                                  damage: dmg, xp: xp, hitClock: 0, flash: 0))
        nextEnemyID += 1
    }

    private func rollKind() -> MoundEnemyKind {
        let r = rng.unit()
        let t = time
        var wAsh = max(0.25, 0.78 - t / 480 * 0.50)
        let wHusk = t < 40 ? 0 : min(0.30, (t - 40) / 400 * 0.34)
        let wBrick = t < 90 ? 0 : min(0.16, 0.05 + (t - 90) / 400 * 0.12)
        let wWailer = t < 150 ? 0 : min(0.14, (t - 150) / 400 * 0.16)
        let wElite = t < 240 ? 0 : (isSurge ? 0.05 : 0.018)
        if isSurge { wAsh *= 0.8 }
        let total = wAsh + wHusk + wBrick + wWailer + wElite
        var roll = r * total
        if roll < wAsh { return .ash }
        roll -= wAsh
        if roll < wHusk { return .husk }
        roll -= wHusk
        if roll < wBrick { return .brick }
        roll -= wBrick
        if roll < wWailer { return .wailer }
        roll -= wWailer
        if roll < wElite { return .elite }
        return .ash
    }

    // MARK: Player

    private func movePlayer(_ step: Double) {
        let len = (moveX * moveX + moveY * moveY).squareRoot()
        guard len > 0.001 else { return }
        playerX = min(max(playerX + moveX * stats.speed * step, 1.5), MoundConfig.world - 1.5)
        playerY = min(max(playerY + moveY * stats.speed * step, 1.5), MoundConfig.world - 1.5)
        if len > 1 { moveX /= len; moveY /= len }
    }

    // MARK: Enemies

    private func moveEnemies(_ step: Double) {
        for i in enemies.indices {
            var e = enemies[i]
            if e.hitClock > 0 { e.hitClock -= step }
            let dx = playerX - e.x
            let dy = playerY - e.y
            let dist = (dx * dx + dy * dy).squareRoot()
            let touch = e.radius + playerRadius
            if dist < touch {
                if e.hitClock <= 0 {
                    hurt(e.damage)
                    e.hitClock = 0.8
                }
            } else {
                // Slight sideways drift keeps the rank from collapsing into one line.
                let strafe = sin(e.x * 0.7 + e.y * 0.7 + time * 0.6) * 0.35
                let nx = dx / dist
                let ny = dy / dist
                e.x += (nx - ny * strafe) * e.speed * step
                e.y += (ny + nx * strafe) * e.speed * step
            }
            enemies[i] = e
        }
    }

    #if DEBUG
    /// Screenshot fixtures hold the player at full life so a late screen stays in play.
    public func refillForPreview() { hp = maxHp }
    #endif

    private func hurt(_ amount: Double) {
        guard phase == .running || phase == .levelUp else { return }
        // A short shared grace window after any hit: ten contacts at once must
        // not read as one instant death.
        guard invulnClock <= 0 else { return }
        invulnClock = 0.35
        hp -= amount
        hurtCount += 1
        HapticsHub.shared.hurt()
        if hp <= 0 {
            hp = 0
            finish(cleared: false)
        }
    }

    // MARK: Weapons

    private func fireWeapons(_ step: Double) {
        guard phase == .running else { return }
        for i in weapons.indices {
            var w = weapons[i]
            w.clock -= step
            guard w.clock <= 0 else { weapons[i] = w; continue }
            let spec = MoundWeapons.spec(w.id)
            let rt = MoundWeapons.runtime(w.id, level: w.level)
            let radius = rt.range * stats.areaMult
            let dmg = rt.damage * stats.damageMult
            let cool = rt.cooldown * stats.cooldownMult

            switch spec.delivery {
            case let .bolt(speed, _, _, spread):
                let targets = nearestEnemies(count: rt.count, within: radius)
                guard !targets.isEmpty else { weapons[i] = w; continue }
                for k in 0..<rt.count {
                    let t = targets[min(k, targets.count - 1)]
                    let baseAngle = atan2(t.y - playerY, t.x - playerX)
                    let angle = baseAngle + (rt.count > 1 ? rng.range(-spread, spread) : 0)
                    shots.append(MoundShot(x: playerX, y: playerY,
                                           vx: cos(angle) * speed, vy: sin(angle) * speed,
                                           damage: dmg, life: radius / speed + 0.35,
                                           pierce: rt.pierce, hit: []))
                }
                w.clock = cool

            case .nova:
                damageArea(x: playerX, y: playerY, radius: radius, damage: dmg, hitsBoss: true)
                bursts.append(MoundBurst(x: playerX, y: playerY, radius: radius, age: 0, ttl: 0.32, power: 0.8))
                novaCount += 1
                w.clock = cool

            case .aura:
                damageArea(x: playerX, y: playerY, radius: radius, damage: dmg, hitsBoss: true)
                w.clock = cool

            case let .sweep(arc):
                damageCone(radius: radius, arc: arc, damage: dmg)
                bursts.append(MoundBurst(x: playerX + facingX * radius * 0.4,
                                         y: playerY + facingY * radius * 0.4,
                                         radius: radius * 0.8, age: 0, ttl: 0.25, power: 0.55))
                w.clock = cool

            case let .mine(life):
                let dropX = playerX - facingX * 1.4
                let dropY = playerY - facingY * 1.4
                zones.append(MoundZone(x: dropX, y: dropY, radius: radius, damage: dmg, life: life, pulse: 0.05))
                w.clock = cool
            }
            weapons[i] = w
        }
    }

    private func nearestEnemies(count: Int, within radius: Double) -> [MoundEnemy] {
        var picked: [(index: Int, d2: Double)] = []
        let limit = radius * radius
        for (i, e) in enemies.enumerated() where e.hp > 0 {
            let dx = e.x - playerX
            let dy = e.y - playerY
            let d2 = dx * dx + dy * dy
            if d2 <= limit { picked.append((i, d2)) }
        }
        guard !picked.isEmpty else { return [] }
        picked.sort { $0.d2 < $1.d2 }
        return picked.prefix(max(count, 1)).map { enemies[$0.index] }
    }

    private func damageArea(x: Double, y: Double, radius: Double, damage: Double, hitsBoss: Bool) {
        let r2 = radius * radius
        for i in enemies.indices where enemies[i].hp > 0 {
            if enemies[i].kind == .boss && !hitsBoss { continue }
            let dx = enemies[i].x - x
            let dy = enemies[i].y - y
            let rr = radius + enemies[i].radius
            if dx * dx + dy * dy <= max(r2, rr * rr) {
                enemies[i].hp -= damage
                enemies[i].flash = 1
            }
        }
    }

    private func damageCone(radius: Double, arc: Double, damage: Double) {
        let r2 = radius * radius
        let half = arc / 2
        for i in enemies.indices where enemies[i].hp > 0 {
            let dx = enemies[i].x - playerX
            let dy = enemies[i].y - playerY
            let d2 = dx * dx + dy * dy
            guard d2 <= r2 else { continue }
            let d = d2.squareRoot()
            guard d > 0.001 else { enemies[i].hp -= damage; continue }
            let dot = (dx / d) * facingX + (dy / d) * facingY
            let angle = acos(min(max(dot, -1), 1))
            if angle <= half {
                enemies[i].hp -= damage
                enemies[i].flash = 1
            }
        }
    }

    // MARK: Projectiles & zones

    private func moveShots(_ step: Double) {
        var alive: [MoundShot] = []
        alive.reserveCapacity(shots.count)
        for var s in shots {
            s.x += s.vx * step
            s.y += s.vy * step
            s.life -= step
            guard s.life > 0, s.x > -4, s.x < MoundConfig.world + 4, s.y > -4, s.y < MoundConfig.world + 4 else { continue }
            var done = false
            for i in enemies.indices where enemies[i].hp > 0 {
                if s.hit.contains(enemies[i].id) { continue }
                let dx = enemies[i].x - s.x
                let dy = enemies[i].y - s.y
                let rr = enemies[i].radius + 0.45
                if dx * dx + dy * dy <= rr * rr {
                    enemies[i].hp -= s.damage
                    enemies[i].flash = 1
                    s.hit.append(enemies[i].id)
                    s.pierce -= 1
                    if s.pierce < 0 { done = true; break }
                }
            }
            if !done { alive.append(s) }
        }
        shots = alive
    }

    private func pulseZones(_ step: Double) {
        var alive: [MoundZone] = []
        for var z in zones {
            z.life -= step
            z.pulse -= step
            guard z.life > 0 else { continue }
            if z.pulse <= 0 {
                z.pulse = 0.5
                damageArea(x: z.x, y: z.y, radius: z.radius, damage: z.damage, hitsBoss: true)
                bursts.append(MoundBurst(x: z.x, y: z.y, radius: z.radius, age: 0, ttl: 0.3, power: 0.5))
            }
            alive.append(z)
        }
        zones = alive
    }

    // MARK: Resolution

    private func sweepDead() {
        guard !enemies.isEmpty else { return }
        var i = enemies.count - 1
        while i >= 0 {
            let e = enemies[i]
            if e.hp <= 0 {
                kills += 1
                grantXP(e.xp)
                addEcho(e.kind)
                if e.kind == .boss {
                    bossesDefeated += 1
                    bursts.append(MoundBurst(x: e.x, y: e.y, radius: 12, age: 0, ttl: 1.0, power: 1.4))
                    HapticsHub.shared.ring()
                } else if e.kind == .elite {
                    bursts.append(MoundBurst(x: e.x, y: e.y, radius: 3.2, age: 0, ttl: 0.5, power: 0.7))
                }
                if enemies.count > 1 {
                    enemies.swapAt(i, enemies.count - 1)
                }
                enemies.removeLast()
            }
            i -= 1
        }
    }

    private func grantXP(_ amount: Double) {
        xp += amount * map.xpMult
    }

    func addEcho(_ kind: MoundEnemyKind) {
        let chance: Double
        switch kind {
        case .ash: chance = 0.06
        case .husk: chance = 0.05
        case .brick: chance = 0.22
        case .wailer: chance = 0.14
        case .elite: chance = 0.8
        case .boss: chance = 1.0
        }
        echoFraction += chance
        while echoFraction >= 1 {
            echoFraction -= 1
            echoCharges += 1
            HapticsHub.shared.tick()
            if echoCharges >= MoundConfig.echoMax {
                echoCharges = 0
                echoPulse()
            }
        }
    }

    /// Full-field clear: the accumulated echo goes off at once.
    private func echoPulse() {
        echoPulses += 1
        let power = 150 + Double(level) * 5
        damageArea(x: playerX, y: playerY, radius: 16, damage: power, hitsBoss: true)
        bursts.append(MoundBurst(x: playerX, y: playerY, radius: 16, age: 0, ttl: 0.8, power: 1.6))
        novaCount += 1
        HapticsHub.shared.ring()
    }

    private func decayEffects(_ step: Double) {
        for i in bursts.indices { bursts[i].age += step }
        bursts.removeAll { $0.age >= $0.ttl }
        for i in enemies.indices where enemies[i].flash > 0 {
            enemies[i].flash = max(0, enemies[i].flash - step * 6)
        }
    }

    // MARK: Level ups

    private func drainLevelUps() {
        guard phase == .running else { return }
        while xp >= xpNext {
            xp -= xpNext
            level += 1
            levelUpCount += 1
            pendingLevelUps += 1
            xpNext = Self.xpForLevel(level)
        }
        if pendingLevelUps > 0 && phase == .running {
            phase = .levelUp
            choices = rollChoices()
            HapticsHub.shared.ring()
        }
    }

    func rollChoices() -> [MoundChoice] {
        var pool: [MoundChoice] = []
        let owned = Set(weapons.map { $0.id })

        // Evolutions are rare and always first in the pool.
        for w in weapons where w.id < MoundWeapons.baseCount && w.level >= MoundConfig.maxWeaponLevel {
            let cat = MoundWeapons.spec(w.id).catalyst
            if (passives[cat] ?? 0) >= 3, MoundWeapons.evolution(of: w.id) != nil {
                pool.append(.evolveWeapon(w.id))
            }
        }
        for w in weapons where w.level < MoundConfig.maxWeaponLevel && w.id < MoundWeapons.baseCount {
            pool.append(.upgradeWeapon(w.id))
        }
        for w in weapons where w.id >= MoundWeapons.baseCount {
            pool.append(.upgradeWeapon(w.id))
        }
        if weapons.count < MoundConfig.weaponSlots {
            for id in 0..<MoundWeapons.baseCount {
                if !owned.contains(id) && !owned.contains(id + MoundWeapons.baseCount) {
                    pool.append(.newWeapon(id))
                }
            }
        }
        if passives.count < MoundConfig.passiveSlots {
            for p in MoundPassive.allCases where (passives[p] ?? 0) == 0 {
                pool.append(.newPassive(p))
            }
        }
        for p in MoundPassive.allCases {
            let lv = passives[p] ?? 0
            if lv > 0 && lv < MoundConfig.maxPassiveLevel { pool.append(.upgradePassive(p)) }
        }
        pool.append(hp < stats.maxHp * 0.6 ? .salve : .ember)

        // Deterministic shuffle, then three distinct picks.
        var picked: [MoundChoice] = []
        var guardCount = 0
        while picked.count < 3 && !pool.isEmpty && guardCount < 60 {
            guardCount += 1
            let i = rng.int(pool.count)
            let c = pool[i]
            pool.swapAt(i, pool.count - 1)
            pool.removeLast()
            if !picked.contains(c) { picked.append(c) }
            if pool.isEmpty { pool.append(.ember) }
        }
        return picked
    }

    public func choose(_ index: Int) {
        guard phase == .levelUp, index >= 0, index < choices.count else { return }
        apply(choices[index])
        pendingLevelUps = max(0, pendingLevelUps - 1)
        if pendingLevelUps > 0 {
            choices = rollChoices()
        } else {
            choices = []
            phase = .running
        }
    }

    func apply(_ choice: MoundChoice) {
        switch choice {
        case .newWeapon(let id):
            if weapons.count < MoundConfig.weaponSlots {
                weapons.append(MoundWeapon(id: id, level: 1, clock: 0.25))
            }
        case .upgradeWeapon(let id):
            if let i = weapons.firstIndex(where: { $0.id == id }) {
                weapons[i].level = min(weapons[i].level + 1, MoundConfig.maxWeaponLevel)
            }
        case .evolveWeapon(let base):
            guard let i = weapons.firstIndex(where: { $0.id == base }),
                  let evo = MoundWeapons.evolution(of: base) else { return }
            let old = weapons[i]
            weapons[i] = MoundWeapon(id: evo, level: 1, clock: min(old.clock, 0.3))
        case .newPassive(let p):
            if passives[p] == nil && passives.count < MoundConfig.passiveSlots { passives[p] = 1 }
        case .upgradePassive(let p):
            passives[p] = min((passives[p] ?? 0) + 1, MoundConfig.maxPassiveLevel)
        case .salve:
            hp = min(stats.maxHp, hp + stats.maxHp * 0.35)
        case .ember:
            bonusAsh += 30
        }
        let before = stats.maxHp
        recomputeStats()
        if stats.maxHp > before { hp += stats.maxHp - before }
        hp = min(hp, stats.maxHp)
    }

    // MARK: End

    private func checkEnd() {
        guard result == nil else { return }
        if time >= MoundConfig.runLength && bossesDefeated >= MoundBosses.all.count {
            finish(cleared: true)
        }
    }

    func finish(cleared: Bool) {
        guard result == nil else { return }
        let gained = (Double(kills) * 0.28 + (cleared ? 90 : 0) + min(time, MoundConfig.runLength) / 60 * 6 + bonusAsh) * stats.ashMult
        let r = MoundResult(character: character.rawValue, mapID: map.id, time: min(time, MoundConfig.runLength),
                            kills: kills, level: level, cleared: cleared, ash: max(Int(gained), 0))
        result = r
        phase = cleared ? .cleared : .fallen
        choices = []
    }
}

// MARK: - Haptic relay

/// Tiny relay so the rules layer can signal the shell without importing
/// UIKit or CoreHaptics (which keeps the whole core testable on Linux CI too).
public final class HapticsHub {
    public static let shared = HapticsHub()
    public var onTick: (() -> Void)?
    public var onHurt: (() -> Void)?
    public var onRing: (() -> Void)?

    private init() {}

    func tick() { onTick?() }
    func hurt() { onHurt?() }
    func ring() { onRing?() }
}