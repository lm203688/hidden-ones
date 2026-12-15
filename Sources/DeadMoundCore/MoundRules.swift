import Foundation

// MARK: - Random

/// SplitMix64. Every run is a pure function of its seed, so a daily seed or a
/// bug report replays the same field.
public struct MoundRNG: RandomNumberGenerator {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    public mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func unit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }

    public mutating func range(_ lo: Double, _ hi: Double) -> Double {
        lo + (hi - lo) * unit()
    }

    public mutating func int(_ n: Int) -> Int {
        guard n > 0 else { return 0 }
        return Int(next() % UInt64(n))
    }
}

// MARK: - Config

public enum MoundConfig {
    /// An eight-minute run. Echo surges open at 2, 4 and 6 minutes and each one
    /// brings a boss; the last boss must be down before the bell counts.
    public static let runLength: Double = 480
    public static let surgeTimes: [Double] = [120, 240, 360]
    public static let surgeLength: Double = 30
    public static let world: Double = 100
    public static let maxEnemies: Int = 260
    public static let weaponSlots: Int = 6
    public static let passiveSlots: Int = 5
    public static let echoMax: Int = 30
    public static let maxWeaponLevel: Int = 5
    public static let maxPassiveLevel: Int = 5
}

// MARK: - Characters

public enum MoundCharacter: String, CaseIterable, Codable, Sendable {
    case surveyor, lamplighter, brickwright, wailer, archivist, pilgrim

    public var title: String {
        switch self {
        case .surveyor: return "The Surveyor"
        case .lamplighter: return "The Lamplighter"
        case .brickwright: return "The Brickwright"
        case .wailer: return "The Wailer"
        case .archivist: return "The Archivist"
        case .pilgrim: return "The Pilgrim"
        }
    }

    public var blurb: String {
        switch self {
        case .surveyor: return "Nothing added, nothing missing."
        case .lamplighter: return "+16% area, −10% life."
        case .brickwright: return "+30 max life, −8% pace."
        case .wailer: return "+15% damage, −10% life."
        case .archivist: return "+20% ash gleaned from kills."
        case .pilgrim: return "+12% pace, −10% damage."
        }
    }

    public var startWeapon: Int {
        switch self {
        case .surveyor: return 0
        case .lamplighter: return 13
        case .brickwright: return 3
        case .wailer: return 6
        case .archivist: return 12
        case .pilgrim: return 5
        }
    }

    public var maxHp: Double {
        switch self {
        case .surveyor: return 100
        case .lamplighter: return 90
        case .brickwright: return 130
        case .wailer: return 90
        case .archivist: return 100
        case .pilgrim: return 100
        }
    }

    public var speed: Double {
        switch self {
        case .surveyor: return 7.6
        case .lamplighter: return 7.6
        case .brickwright: return 7.0
        case .wailer: return 7.8
        case .archivist: return 7.6
        case .pilgrim: return 8.3
        }
    }

    public var damageMult: Double {
        switch self {
        case .wailer: return 1.15
        case .pilgrim: return 0.90
        default: return 1.0
        }
    }

    public var areaMult: Double {
        self == .lamplighter ? 1.16 : 1.0
    }

    public var cooldownMult: Double {
        self == .pilgrim ? 0.90 : 1.0
    }

    public var ashMult: Double {
        self == .archivist ? 1.20 : 1.0
    }

    /// Ash needed to open the character. The Surveyor is free.
    public var unlockCost: Int {
        switch self {
        case .surveyor: return 0
        case .lamplighter: return 140
        case .brickwright: return 220
        case .wailer: return 300
        case .archivist: return 380
        case .pilgrim: return 460
        }
    }
}

// MARK: - Maps

public struct MoundMap: Sendable, Equatable {
    public let id: Int
    public let name: String
    public let blurb: String
    public let enemyHp: Double
    public let enemySpeed: Double
    public let spawnRate: Double
    public let xpMult: Double
}

public enum MoundMaps {
    public static let all: [MoundMap] = [
        MoundMap(id: 0, name: "Mohenjo Flat", blurb: "Kiln-brick plain. The baseline.",
                 enemyHp: 1.00, enemySpeed: 1.00, spawnRate: 1.00, xpMult: 1.00),
        MoundMap(id: 1, name: "Kiln District", blurb: "Thicker air, hotter husks. +18% life, +12% crowd.",
                 enemyHp: 1.18, enemySpeed: 1.00, spawnRate: 1.12, xpMult: 1.08),
        MoundMap(id: 2, name: "The Granaries", blurb: "Narrow stores, slow walkers, many. −10% speed, +22% crowd.",
                 enemyHp: 1.05, enemySpeed: 0.90, spawnRate: 1.22, xpMult: 1.12),
        MoundMap(id: 3, name: "Silent Citadel", blurb: "The emptied city itself. +35% life and speed, +25% ash.",
                 enemyHp: 1.35, enemySpeed: 1.12, spawnRate: 1.18, xpMult: 1.30)
    ]

    public static func map(_ id: Int) -> MoundMap {
        all[min(max(id, 0), all.count - 1)]
    }
}

// MARK: - Passives

public enum MoundPassive: String, CaseIterable, Codable, Sendable {
    case heat, reach, pace, bulk, gleam, tempo

    public var title: String {
        switch self {
        case .heat: return "Heat"
        case .reach: return "Reach"
        case .pace: return "Pace"
        case .bulk: return "Bulk"
        case .gleam: return "Gleam"
        case .tempo: return "Tempo"
        }
    }

    public var blurb: String {
        switch self {
        case .heat: return "+10% damage per level"
        case .reach: return "+9% area per level"
        case .pace: return "−6% cooldown per level"
        case .bulk: return "+14 max life per level"
        case .gleam: return "+12% pick-up reach & ash"
        case .tempo: return "+5% pace per level"
        }
    }
}

// MARK: - Weapons

public enum MoundDelivery: Sendable, Equatable {
    case bolt(speed: Double, count: Int, pierce: Int, spread: Double)
    case nova
    case aura
    case sweep(arc: Double)
    case mine(life: Double)
}

public struct WeaponSpec: Sendable, Identifiable {
    public let id: Int
    public let name: String
    public let blurb: String
    public let delivery: MoundDelivery
    public let cooldown: Double
    public let damage: Double
    public let range: Double
    public let evolved: Bool
    /// Base weapon this one evolves from, or its own id for a base weapon.
    public let base: Int
    /// Passive that must sit at level 3 to open the evolution.
    public let catalyst: MoundPassive
}

public struct WeaponRuntime: Sendable, Equatable {
    public let damage: Double
    public let cooldown: Double
    public let range: Double
    public let count: Int
    public let pierce: Int
}

public enum MoundWeapons {
    /// 14 base weapons followed by their 14 evolutions at index + 14.
    public static let all: [WeaponSpec] = [
        // --- base ---------------------------------------------------------
        WeaponSpec(id: 0, name: "Shard Volley", blurb: "Flings the nearest shard. Reliable.",
                   delivery: .bolt(speed: 24, count: 1, pierce: 1, spread: 0.22),
                   cooldown: 0.80, damage: 12, range: 16, evolved: false, base: 0, catalyst: .pace),
        WeaponSpec(id: 1, name: "Kiln Lance", blurb: "A slow, long line through the rank.",
                   delivery: .bolt(speed: 30, count: 1, pierce: 4, spread: 0),
                   cooldown: 1.55, damage: 30, range: 20, evolved: false, base: 1, catalyst: .reach),
        WeaponSpec(id: 2, name: "Ash Ring", blurb: "A short nova that scours the surround.",
                   delivery: .nova,
                   cooldown: 2.30, damage: 22, range: 5.4, evolved: false, base: 2, catalyst: .reach),
        WeaponSpec(id: 3, name: "Brick Orbit", blurb: "One brick circles you and grinds.",
                   delivery: .aura,
                   cooldown: 0.50, damage: 4.2, range: 3.2, evolved: false, base: 3, catalyst: .heat),
        WeaponSpec(id: 4, name: "Cinder Fan", blurb: "Sweeps the arc you face.",
                   delivery: .sweep(arc: 1.7),
                   cooldown: 1.30, damage: 18, range: 6.4, evolved: false, base: 4, catalyst: .tempo),
        WeaponSpec(id: 5, name: "Seal Mine", blurb: "Drops a glyph that bites whoever steps in.",
                   delivery: .mine(life: 5.0),
                   cooldown: 2.10, damage: 30, range: 3.4, evolved: false, base: 5, catalyst: .gleam),
        WeaponSpec(id: 6, name: "Echo Dart", blurb: "Two homing darts.",
                   delivery: .bolt(speed: 20, count: 2, pierce: 1, spread: 0.30),
                   cooldown: 1.05, damage: 13, range: 18, evolved: false, base: 6, catalyst: .heat),
        WeaponSpec(id: 7, name: "Dust Wheel", blurb: "Two bricks on opposite arcs.",
                   delivery: .aura,
                   cooldown: 0.44, damage: 5.6, range: 4.1, evolved: false, base: 7, catalyst: .tempo),
        WeaponSpec(id: 8, name: "Kiln Spit", blurb: "A three-shard fan.",
                   delivery: .bolt(speed: 22, count: 3, pierce: 1, spread: 0.42),
                   cooldown: 1.20, damage: 10, range: 15, evolved: false, base: 8, catalyst: .pace),
        WeaponSpec(id: 9, name: "Bell Toll", blurb: "A wide, slow ring with weight.",
                   delivery: .nova,
                   cooldown: 3.40, damage: 44, range: 8.2, evolved: false, base: 9, catalyst: .bulk),
        WeaponSpec(id: 10, name: "Tremor Line", blurb: "A narrow fault that runs ahead of you.",
                   delivery: .sweep(arc: 0.9),
                   cooldown: 1.70, damage: 32, range: 8.6, evolved: false, base: 10, catalyst: .heat),
        WeaponSpec(id: 11, name: "Husk Tether", blurb: "A tight field of grit that eats what touches you.",
                   delivery: .aura,
                   cooldown: 0.60, damage: 2.6, range: 2.3, evolved: false, base: 11, catalyst: .bulk),
        WeaponSpec(id: 12, name: "Glint Shard", blurb: "Fast, thin, frequent.",
                   delivery: .bolt(speed: 34, count: 1, pierce: 2, spread: 0.18),
                   cooldown: 0.46, damage: 7, range: 14, evolved: false, base: 12, catalyst: .gleam),
        WeaponSpec(id: 13, name: "Night Lantern", blurb: "A warm halo that never goes out.",
                   delivery: .aura,
                   cooldown: 0.70, damage: 3.4, range: 3.6, evolved: false, base: 13, catalyst: .reach),

        // --- evolved ------------------------------------------------------
        WeaponSpec(id: 14, name: "Splinter Storm", blurb: "Shards without a pause.",
                   delivery: .bolt(speed: 28, count: 4, pierce: 2, spread: 0.55),
                   cooldown: 0.55, damage: 21, range: 18, evolved: true, base: 0, catalyst: .pace),
        WeaponSpec(id: 15, name: "Vitrified Lance", blurb: "Glass runs the whole lane and comes back for more.",
                   delivery: .bolt(speed: 36, count: 2, pierce: 8, spread: 0.10),
                   cooldown: 1.10, damage: 62, range: 24, evolved: true, base: 1, catalyst: .reach),
        WeaponSpec(id: 16, name: "Ember Corona", blurb: "The ring answers faster and reaches further.",
                   delivery: .nova,
                   cooldown: 1.55, damage: 46, range: 7.6, evolved: true, base: 2, catalyst: .reach),
        WeaponSpec(id: 17, name: "Crumbling Wall", blurb: "Bricks orbit wide and hit like masonry.",
                   delivery: .aura,
                   cooldown: 0.42, damage: 10.5, range: 4.6, evolved: true, base: 3, catalyst: .heat),
        WeaponSpec(id: 18, name: "Vitrify", blurb: "The whole fan turns to glass at once.",
                   delivery: .sweep(arc: 2.4),
                   cooldown: 0.95, damage: 40, range: 8.8, evolved: true, base: 4, catalyst: .tempo),
        WeaponSpec(id: 19, name: "Seal Grid", blurb: "Glyphs overlap so nothing walks clean.",
                   delivery: .mine(life: 7.0),
                   cooldown: 1.25, damage: 74, range: 4.4, evolved: true, base: 5, catalyst: .gleam),
        WeaponSpec(id: 20, name: "Resonance Spear", blurb: "Four darts, each heavier than the last.",
                   delivery: .bolt(speed: 26, count: 4, pierce: 2, spread: 0.38),
                   cooldown: 0.82, damage: 32, range: 22, evolved: true, base: 6, catalyst: .heat),
        WeaponSpec(id: 21, name: "Ash Chariot", blurb: "Wheels of fire at your shoulder.",
                   delivery: .aura,
                   cooldown: 0.36, damage: 12.5, range: 5.4, evolved: true, base: 7, catalyst: .tempo),
        WeaponSpec(id: 22, name: "Fired Clay", blurb: "Five shards, kiln-hard.",
                   delivery: .bolt(speed: 26, count: 5, pierce: 2, spread: 0.62),
                   cooldown: 0.90, damage: 22, range: 19, evolved: true, base: 8, catalyst: .pace),
        WeaponSpec(id: 23, name: "Dead Bell", blurb: "The bell that emptied the city.",
                   delivery: .nova,
                   cooldown: 2.10, damage: 96, range: 11.0, evolved: true, base: 9, catalyst: .bulk),
        WeaponSpec(id: 24, name: "Fault Line", blurb: "A split in the ground that keeps going.",
                   delivery: .sweep(arc: 1.3),
                   cooldown: 1.15, damage: 70, range: 11.5, evolved: true, base: 10, catalyst: .heat),
        WeaponSpec(id: 25, name: "Binding Chorus", blurb: "Grit that holds and eats.",
                   delivery: .aura,
                   cooldown: 0.50, damage: 6.8, range: 4.4, evolved: true, base: 11, catalyst: .bulk),
        WeaponSpec(id: 26, name: "Dead Prism", blurb: "A ray that splits on every brick.",
                   delivery: .bolt(speed: 40, count: 3, pierce: 6, spread: 0.30),
                   cooldown: 0.34, damage: 15, range: 17, evolved: true, base: 12, catalyst: .gleam),
        WeaponSpec(id: 27, name: "Last Lamp", blurb: "The halo the city kept in its last room.",
                   delivery: .aura,
                   cooldown: 0.55, damage: 8.2, range: 5.2, evolved: true, base: 13, catalyst: .reach)
    ]

    public static let baseCount = 14

    public static func spec(_ id: Int) -> WeaponSpec {
        all[min(max(id, 0), all.count - 1)]
    }

    public static func evolution(of base: Int) -> Int? {
        guard base >= 0, base < baseCount else { return nil }
        return base + baseCount
    }

    /// Level curve: every level adds 24% damage, trims the cooldown a little,
    /// widens area by 6%, and adds a projectile / pierce on levels 3 and 5.
    public static func runtime(_ id: Int, level: Int) -> WeaponRuntime {
        let s = spec(id)
        let lv = Double(max(level, 1) - 1)
        let dmg = s.damage * (1 + 0.24 * lv)
        let cd = s.cooldown * (1 - 0.035 * lv)
        let rng = s.range * (1 + 0.05 * lv)
        var count = 1
        var pierce = 1
        if case let .bolt(_, baseCount, basePierce, _) = s.delivery {
            count = baseCount + (level >= 3 ? 1 : 0) + (level >= 5 ? 1 : 0)
            pierce = basePierce + (level >= 5 ? 1 : 0)
        }
        return WeaponRuntime(damage: dmg, cooldown: cd, range: rng, count: count, pierce: pierce)
    }
}

// MARK: - Enemies

public enum MoundEnemyKind: Int, Sendable {
    case ash, husk, brick, wailer, elite, boss
}

public struct BossSpec: Sendable {
    public let name: String
    public let hp: Double
    public let speed: Double
    public let damage: Double
    public let radius: Double
}

public enum MoundBosses {
    public static let all: [BossSpec] = [
        BossSpec(name: "The Foreman", hp: 900, speed: 2.9, damage: 12, radius: 1.6),
        BossSpec(name: "The Kiln", hp: 2_000, speed: 2.5, damage: 15, radius: 2.0),
        BossSpec(name: "The Quiet", hp: 3_600, speed: 3.2, damage: 18, radius: 2.2)
    ]
}

// MARK: - Talents

public enum TalentBranch: String, CaseIterable, Sendable {
    case might, vigor, swift, fortune

    public var title: String {
        switch self {
        case .might: return "Might"
        case .vigor: return "Vigor"
        case .swift: return "Swift"
        case .fortune: return "Fortune"
        }
    }

    public var blurb: String {
        switch self {
        case .might: return "+3% damage / node"
        case .vigor: return "+4 max life / node"
        case .swift: return "+1.5% pace / node"
        case .fortune: return "+4% ash & reach / node"
        }
    }
}

public struct MoundTalent: Sendable, Identifiable {
    public let id: Int
    public let branch: TalentBranch
    public let tier: Int
    public let cost: Int

    public var name: String {
        "\(branch.title) \(roman(tier))"
    }

    private func roman(_ n: Int) -> String {
        let table = [(10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        var v = n
        var out = ""
        for (value, glyph) in table {
            while v >= value { out += glyph; v -= value }
        }
        return out
    }
}

public enum MoundTalents {
    /// 4 branches × 15 tiers = 60 nodes. Tier n+1 needs tier n.
    public static let all: [MoundTalent] = {
        var out: [MoundTalent] = []
        for (b, branch) in TalentBranch.allCases.enumerated() {
            for tier in 1...15 {
                out.append(MoundTalent(id: b * 15 + (tier - 1), branch: branch, tier: tier, cost: 15 + tier * 10))
            }
        }
        return out
    }()

    public static let perBranch = 15
}

// MARK: - Meta

public struct MoundMeta: Codable, Equatable, Sendable {
    public var ash: Int = 0
    public var talents: Set<Int> = []
    public var unlockedCharacters: Set<String> = [MoundCharacter.surveyor.rawValue]
    public var clearedMaps: Set<Int> = []
    public var runs: Int = 0
    public var totalKills: Int = 0
    public var bestKills: Int = 0
    public var bestTime: Double = 0
    public var selectedCharacter: String = MoundCharacter.surveyor.rawValue
    public var selectedMap: Int = 0

    public init() {}

    public func isUnlocked(_ character: MoundCharacter) -> Bool {
        unlockedCharacters.contains(character.rawValue)
    }

    public func isUnlocked(map id: Int) -> Bool {
        id == 0 || clearedMaps.contains(id - 1)
    }

    @discardableResult
    public mutating func unlock(_ character: MoundCharacter) -> Bool {
        guard !isUnlocked(character), ash >= character.unlockCost else { return false }
        ash -= character.unlockCost
        unlockedCharacters.insert(character.rawValue)
        return true
    }

    public func canBuy(_ talent: MoundTalent) -> Bool {
        if talents.contains(talent.id) { return false }
        if talent.tier > 1 && !talents.contains(talent.id - 1) { return false }
        return ash >= talent.cost
    }

    @discardableResult
    public mutating func buy(_ talent: MoundTalent) -> Bool {
        guard canBuy(talent) else { return false }
        ash -= talent.cost
        talents.insert(talent.id)
        return true
    }

    public func ownedCount(_ branch: TalentBranch) -> Int {
        let base = TalentBranch.allCases.firstIndex(of: branch)! * MoundTalents.perBranch
        return (0..<MoundTalents.perBranch).filter { talents.contains(base + $0) }.count
    }

    /// Fold a finished run into the permanent record; returns the ash granted.
    @discardableResult
    public mutating func record(result: MoundResult) -> Int {
        runs += 1
        totalKills += result.kills
        bestKills = max(bestKills, result.kills)
        bestTime = max(bestTime, result.time)
        ash += result.ash
        if result.cleared {
            clearedMaps.insert(result.mapID)
        }
        return result.ash
    }
}

public struct MoundResult: Codable, Equatable, Sendable {
    public let character: String
    public let mapID: Int
    public let time: Double
    public let kills: Int
    public let level: Int
    public let cleared: Bool
    public let ash: Int
}