import Foundation
import Combine
import HiddenOnesKit

// MARK: - Configuration

public enum CoreEchoConfig {
    /// The whole descent. Nothing in the game references a number larger than this.
    public static let totalDepth: Double = 6_800
    public static let bandCount: Int = 12
    public static let nodeCount: Int = 60

    public static var bandHeight: Double { totalDepth / Double(bandCount) }
    public static var nodeSpacing: Double { totalDepth / Double(nodeCount) }

    public static let bandNames: [String] = [
        "Surface Regolith",
        "Fractured Basalt",
        "Brinesand",
        "Iron Vault",
        "Silent Strata",
        "Copper Corridor",
        "Mantle Seam",
        "Pressure Glass",
        "Resonance Well",
        "Black Aquifer",
        "Core Threshold",
        "The Listening Room"
    ]

    public static func bandIndex(for depth: Double) -> Int {
        guard depth > 0 else { return 0 }
        let raw = Int(depth / bandHeight)
        return min(max(raw, 0), bandCount - 1)
    }
}

// MARK: - State

public enum CoreEchoTrack: String, CaseIterable, Codable, Sendable {
    case bit, rig, echo

    public var title: String {
        switch self {
        case .bit: return "Drill Bit"
        case .rig: return "Auto Rig"
        case .echo: return "Echo Amp"
        }
    }

    public var detail: String {
        switch self {
        case .bit: return "+0.8 m/s while drilling"
        case .rig: return "+0.5 m/s, always running"
        case .echo: return "+25% to all output"
        }
    }

    public var baseCost: Double {
        switch self {
        case .bit: return 15
        case .rig: return 30
        case .echo: return 90
        }
    }

    public var growth: Double {
        switch self {
        case .bit: return 1.55
        case .rig: return 1.60
        case .echo: return 1.75
        }
    }
}

public struct CoreEchoState: Codable, Equatable, Sendable {
    public var depth: Double = 0
    public var resonance: Double = 0
    public var heat: Double = 0
    public var bitLevel: Int = 0
    public var rigLevel: Int = 0
    public var echoLevel: Int = 0
    public var claimedNodes: Int = 0
    public var insight: Int = 0
    public var runs: Int = 1
    public var lastSeen: Date = Date()

    public init() {}
}

// MARK: - Model

/// All of Core Echo's arithmetic. No SwiftUI here, so the whole game can be
/// unit-tested on a simulator without a view.
public final class CoreEchoModel: ObservableObject {
    @Published public private(set) var state: CoreEchoState
    @Published public private(set) var drilling: Bool = false
    @Published public private(set) var offlineCredit: Double = 0

    private let store: SaveStore<CoreEchoState>?
    private var saveClock: Double = 0

    public init(loadFromDisk: Bool = true) {
        let store = loadFromDisk ? SaveStore<CoreEchoState>(name: "core-echo") : nil
        self.store = store
        if let loaded = store?.load() {
            state = loaded
            if loaded.depth < CoreEchoConfig.totalDepth {
                offlineCredit = Self.offlineEarnings(from: loaded)
                state.resonance += offlineCredit
            }
            state.lastSeen = Date()
        } else {
            state = CoreEchoState()
        }
    }

    /// Deterministic initialiser used by tests and by future save imports.
    public init(state: CoreEchoState) {
        self.store = nil
        self.state = state
    }

    // MARK: Derived values

    public var echoMultiplier: Double { 1 + Double(state.echoLevel) * 0.25 }
    public var insightMultiplier: Double { 1 + Double(state.insight) * 0.15 }

    public var drillRate: Double { (1 + Double(state.bitLevel) * 0.8) * echoMultiplier * insightMultiplier }
    public var rigRate: Double { Double(state.rigLevel) * 0.5 * echoMultiplier * insightMultiplier }

    public var heatRate: Double { 0.055 * (1 + Double(state.bitLevel) * 0.12) }

    public var depth01: Double { min(state.depth / CoreEchoConfig.totalDepth, 1) }

    public var bandIndex: Int { CoreEchoConfig.bandIndex(for: state.depth) }
    public var bandName: String { CoreEchoConfig.bandNames[bandIndex] }

    public var resonancePerMeter: Double { 0.02 + depth01 * 0.30 }

    public var nodesRemaining: Int { CoreEchoConfig.nodeCount - state.claimedNodes }

    public var isComplete: Bool { state.depth >= CoreEchoConfig.totalDepth }

    public var canRecalibrate: Bool { isComplete }

    public func cost(for track: CoreEchoTrack) -> Double {
        let level = level(of: track)
        return (track.baseCost * pow(track.growth, Double(level))).rounded()
    }

    public func level(of track: CoreEchoTrack) -> Int {
        switch track {
        case .bit: return state.bitLevel
        case .rig: return state.rigLevel
        case .echo: return state.echoLevel
        }
    }

    public func canBuy(_ track: CoreEchoTrack) -> Bool {
        state.resonance >= cost(for: track) && !isComplete
    }

    // MARK: Input

    public func setDrilling(_ on: Bool) {
        guard !isComplete else { drilling = false; return }
        guard on else { drilling = false; return }
        // Heat lockout: you cannot drill a rig that is glowing.
        if state.heat >= 0.999 { drilling = false; return }
        drilling = true
        Haptics.shared.thud(intensity: 0.55)
    }

    public func vent() {
        state.heat = 0
        drilling = false
        Haptics.shared.tick(intensity: 0.4)
    }

    @discardableResult
    public func buy(_ track: CoreEchoTrack) -> Bool {
        let price = cost(for: track)
        guard state.resonance >= price, !isComplete else { return false }
        state.resonance -= price
        switch track {
        case .bit: state.bitLevel += 1
        case .rig: state.rigLevel += 1
        case .echo: state.echoLevel += 1
        }
        if state.echoLevel > 0 || track == .echo { Haptics.shared.pulse(intensity: 0.6) } else { Haptics.shared.tick() }
        return true
    }

    /// Prestige: only after the core is reached. Keeps the map, resets the run.
    @discardableResult
    public func recalibrate() -> Bool {
        guard canRecalibrate else { return false }
        state.insight += 1
        state.depth = 0
        state.resonance = 0
        state.heat = 0
        state.bitLevel = 0
        state.rigLevel = 0
        state.echoLevel = 0
        state.claimedNodes = 0
        state.runs += 1
        drilling = false
        offlineCredit = 0
        save()
        Haptics.shared.pulse(intensity: 0.9)
        return true
    }

    // MARK: Simulation

    /// One integration step. `dt` is seconds; the view drives this at 30 Hz.
    public func tick(_ dt: Double) {
        guard dt > 0 else { return }
        let step = min(dt, 0.25)   // never let a stalled frame teleport the rig

        // Heat: rises only while the bit is live, bleeds off otherwise.
        if drilling {
            state.heat = min(1, state.heat + step * heatRate)
            if state.heat >= 1 { drilling = false }
        } else {
            state.heat = max(0, state.heat - step * 0.35)
        }

        let gain = (drilling ? drillRate : 0) + rigRate
        guard gain > 0, !isComplete else {
            saveTick(step)
            return
        }

        let advance = min(gain * step, CoreEchoConfig.totalDepth - state.depth)
        state.depth += advance

        // Resonance scales with depth, so the same rig pays more further down.
        state.resonance += advance * resonancePerMeter
        claimNodes()

        if isComplete {
            drilling = false
            Haptics.shared.pulse(intensity: 1.0)
        }
        saveTick(step)
    }

    private func claimNodes() {
        var opened = false
        while state.claimedNodes < CoreEchoConfig.nodeCount {
            let threshold = Double(state.claimedNodes + 1) * CoreEchoConfig.nodeSpacing
            guard state.depth >= threshold else { break }
            state.claimedNodes += 1
            state.resonance += nodeReward(index: state.claimedNodes)
            opened = true
        }
        if opened { Haptics.shared.pulse(intensity: 0.75) }
    }

    public func nodeReward(index: Int) -> Double {
        let band = min(Int(Double(index) / Double(CoreEchoConfig.nodeCount / CoreEchoConfig.bandCount)), CoreEchoConfig.bandCount - 1)
        return 20 + Double(band) * 15 + Double(index) * 2.5
    }

    private func saveTick(_ dt: Double) {
        saveClock += dt
        guard saveClock >= 5 else { return }
        saveClock = 0
        save()
    }

    public func save() {
        state.lastSeen = Date()
        store?.save(state)
    }

    // MARK: Offline

    /// Idle rigs keep working while the app is closed, at 40% for at most 8 h.
    static func offlineEarnings(from state: CoreEchoState) -> Double {
        guard state.rigLevel > 0 else { return 0 }
        let elapsed = Date().timeIntervalSince(state.lastSeen)
        guard elapsed > 60 else { return 0 }
        let capped = min(elapsed, 8 * 3_600)
        let echo = 1 + Double(state.echoLevel) * 0.25
        let insight = 1 + Double(state.insight) * 0.15
        let rate = Double(state.rigLevel) * 0.5 * echo * insight * 0.4
        let depth01 = min(state.depth / CoreEchoConfig.totalDepth, 1)
        let remaining = CoreEchoConfig.totalDepth - state.depth
        let advance = min(rate * capped, remaining)
        return advance * (0.02 + depth01 * 0.30)
    }
}