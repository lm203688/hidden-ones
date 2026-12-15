import Foundation

// MARK: - Towers

public enum TowerKind: String, CaseIterable {
    case sonar, damper, resonator

    public var title: String {
        switch self {
        case .sonar: return "Sonar"
        case .damper: return "Damper"
        case .resonator: return "Resonator"
        }
    }

    public var blurb: String {
        switch self {
        case .sonar: return "fast, short reach"
        case .damper: return "slow, splashes"
        case .resonator: return "long reach, heavy"
        }
    }

    public var cost: Double {
        switch self {
        case .sonar: return 60
        case .damper: return 100
        case .resonator: return 150
        }
    }

    /// Normalised map units.
    public var range: Double {
        switch self {
        case .sonar: return 0.17
        case .damper: return 0.16
        case .resonator: return 0.30
        }
    }

    public var shotsPerSecond: Double {
        switch self {
        case .sonar: return 2.4
        case .damper: return 0.75
        case .resonator: return 0.45
        }
    }

    public var damagePerShot: Double {
        switch self {
        case .sonar: return 7
        case .damper: return 15
        case .resonator: return 46
        }
    }

    public var splash: Double {
        switch self {
        case .damper: return 0.045
        default: return 0
        }
    }

    public var upgradeBase: Double {
        switch self {
        case .sonar: return 45
        case .damper: return 80
        case .resonator: return 120
        }
    }
}

public struct Tower: Identifiable {
    public let id: Int
    public let padIndex: Int
    public let kind: TowerKind
    public var level: Int
    public var cooldown: Double

    public init(id: Int, padIndex: Int, kind: TowerKind, level: Int = 1, cooldown: Double = 0) {
        self.id = id
        self.padIndex = padIndex
        self.kind = kind
        self.level = level
        self.cooldown = cooldown
    }

    /// Each level is 70% more damage; three levels is the whole ladder.
    public var damage: Double {
        kind.damagePerShot * pow(1.7, Double(level - 1))
    }

    public var range: Double { kind.range }

    public var upgradeCost: Double {
        (kind.upgradeBase * pow(1.6, Double(level - 1))).rounded()
    }

    public var isMaxed: Bool { level >= 3 }
}

// MARK: - Enemies

public enum EnemyKind: String, CaseIterable {
    case echo, swarm, husk, signal

    public var title: String {
        switch self {
        case .echo: return "Echo"
        case .swarm: return "Swarm"
        case .husk: return "Husk"
        case .signal: return "Signal"
        }
    }

    public var speed: Double {
        switch self {
        case .echo: return 0.055
        case .swarm: return 0.095
        case .husk: return 0.036
        case .signal: return 0.048
        }
    }

    public var healthScale: Double {
        switch self {
        case .echo: return 1.0
        case .swarm: return 0.55
        case .husk: return 3.2
        case .signal: return 1.6
        }
    }

    /// Flat reduction per hit. Resonators punch through it; sonars do not.
    public var armor: Double {
        switch self {
        case .echo: return 0
        case .swarm: return 0
        case .husk: return 4
        case .signal: return 2
        }
    }

    /// What the player loses if it reaches the core.
    public var leakDamage: Double {
        switch self {
        case .echo: return 1
        case .swarm: return 1
        case .husk: return 3
        case .signal: return 2
        }
    }

    public var reward: Double {
        switch self {
        case .echo: return 7
        case .swarm: return 4
        case .husk: return 18
        case .signal: return 14
        }
    }
}

public struct Enemy: Identifiable {
    public let id: Int
    public let kind: EnemyKind
    public var distance: Double
    public var health: Double
    public let maxHealth: Double
    public var slowed: Double

    public init(id: Int, kind: EnemyKind, distance: Double, health: Double) {
        self.id = id
        self.kind = kind
        self.distance = distance
        self.health = health
        self.maxHealth = health
        self.slowed = 0
    }
}

public struct Shot: Identifiable {
    public let id: Int
    public let from: CGPointLike
    public let to: CGPointLike
    public var life: Double
}

/// Tiny point type so the core module does not depend on CoreGraphics visuals.
public struct CGPointLike {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

// MARK: - Waves

public struct WaveSpec {
    public let index: Int
    public let kind: EnemyKind
    public let count: Int
    public let interval: Double
    public let health: Double
    public let speed: Double

    /// Twenty waves per map. Every fifth wave is a heavier swing, the tenth and
    /// twentieth are a mixed double column.
    public static func table(mapIndex: Int, difficulty: Double) -> [WaveSpec] {
        var specs: [WaveSpec] = []
        for w in 1...20 {
            let kind: EnemyKind
            if w % 10 == 0 { kind = .husk }
            else if w % 5 == 0 { kind = .signal }
            else if w % 3 == 0 { kind = .swarm }
            else { kind = .echo }

            let count = 6 + w + (w >= 10 ? 4 : 0)
            let health = (30 + Double(w) * 16) * pow(1.22, Double(w) / 3)
                * (1 + Double(mapIndex) * 0.16) * difficulty * kind.healthScale
            let interval = max(0.32, 0.75 - Double(w) * 0.012)
            specs.append(WaveSpec(index: w,
                                  kind: kind,
                                  count: count,
                                  interval: interval,
                                  health: health,
                                  speed: kind.speed))
        }
        return specs
    }
}

public enum Difficulty: String, CaseIterable {
    case signal, staticNoise, silence

    public var title: String {
        switch self {
        case .signal: return "Signal"
        case .staticNoise: return "Static"
        case .silence: return "Silence"
        }
    }

    public var multiplier: Double {
        switch self {
        case .signal: return 1.0
        case .staticNoise: return 1.45
        case .silence: return 2.1
        }
    }

    public var integrity: Double {
        switch self {
        case .signal: return 12
        case .staticNoise: return 10
        case .silence: return 8
        }
    }
}