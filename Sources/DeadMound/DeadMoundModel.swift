import Foundation
import Combine
import HiddenOnesKit
import DeadMoundCore

public enum MoundScreen {
    case title, talents, run
}

/// SwiftUI-facing wrapper around the pure rules. Everything that touches
/// persistence, haptics or the synthesiser lives here; the run itself stays a
/// plain testable class in DeadMoundCore.
public final class DeadMoundModel: ObservableObject {
    @Published public private(set) var meta: MoundMeta
    @Published public private(set) var run: MoundRun?
    @Published public private(set) var screen: MoundScreen = .title
    @Published public private(set) var lastResult: MoundResult?

    private let store: SaveStore<MoundMeta>?
    private var audioClock: Double = 0
    private var seedCounter: UInt64 = 0

    public init(loadFromDisk: Bool = true) {
        let store = loadFromDisk ? SaveStore<MoundMeta>(name: "dead-mound") : nil
        self.store = store
        if let loaded = store?.load() {
            meta = loaded
        } else {
            meta = MoundMeta()
        }
        HapticsHub.shared.onTick = { Haptics.shared.tick(intensity: 0.26) }
        HapticsHub.shared.onHurt = { Haptics.shared.thud(intensity: 0.6) }
        HapticsHub.shared.onRing = { Haptics.shared.pulse(intensity: 0.8) }
    }

    // MARK: Selection

    public var character: MoundCharacter {
        MoundCharacter(rawValue: meta.selectedCharacter) ?? .surveyor
    }

    public var map: MoundMap {
        MoundMaps.map(meta.selectedMap)
    }

    public func select(_ character: MoundCharacter) {
        guard meta.isUnlocked(character) else { return }
        meta.selectedCharacter = character.rawValue
        store?.save(meta)
        objectWillChange.send()
    }

    public func select(map id: Int) {
        guard meta.isUnlocked(map: id) else { return }
        meta.selectedMap = id
        store?.save(meta)
        objectWillChange.send()
    }

    public func unlock(_ character: MoundCharacter) {
        if meta.unlock(character) {
            meta.selectedCharacter = character.rawValue
            store?.save(meta)
        }
        objectWillChange.send()
    }

    public func buyTalent(_ id: Int) {
        guard let talent = MoundTalents.all.first(where: { $0.id == id }) else { return }
        if meta.buy(talent) {
            Haptics.shared.tick(intensity: 0.35)
            store?.save(meta)
        }
        objectWillChange.send()
    }

    public func showTalents() {
        screen = .talents
        objectWillChange.send()
    }

    public func showTitle() {
        screen = .title
        objectWillChange.send()
    }

    // MARK: Run lifecycle

    public func startRun(seed: UInt64? = nil) {
        seedCounter &+= 1
        let chosen = seed ?? (UInt64(Date().timeIntervalSince1970 * 1000) &+ seedCounter &* 7919)
        let r = MoundRun(character: character, mapID: meta.selectedMap, seed: chosen, meta: meta)
        run = r
        lastResult = nil
        screen = .run
        audioClock = 0
        ResonanceSynth.shared.start()
        objectWillChange.send()
    }

    public func restartRun() {
        startRun()
    }

    public func leaveRun() {
        ResonanceSynth.shared.stop()
        run = nil
        lastResult = nil
        screen = .title
        objectWillChange.send()
    }

    public func save() {
        store?.save(meta)
    }

    public func setMove(_ dx: Double, _ dy: Double) {
        run?.setMove(dx, dy)
    }

    public func choose(_ index: Int) {
        guard let run else { return }
        run.choose(index)
        Haptics.shared.tick(intensity: 0.4)
        objectWillChange.send()
    }

    private var previewFrozen = false

    public func tick(_ dt: Double) {
        guard let run, !previewFrozen else { return }
        if run.phase == .running {
            run.tick(dt)
            audioClock += dt
            if audioClock >= 0.12 {
                audioClock = 0
                syncAudio(run)
            }
            if let result = run.result, lastResult == nil {
                lastResult = result
                meta.record(result: result)
                store?.save(meta)
            }
        }
        objectWillChange.send()
    }

    private func syncAudio(_ run: MoundRun) {
        let energy = min(1, Double(run.enemies.count) / 36.0)
        ResonanceSynth.shared.setDepth(run.time01, heat: run.isSurge ? 1 : energy * 0.6, energy: energy)
    }
}

#if DEBUG
extension DeadMoundModel {
    /// Store-screenshot hook: CI launches with `--screen=field|surge|late|levelup|talents`.
    /// A fixture plays a real run forward with a circling stick and a plain
    /// picker and then hands the live run to the view; nothing is written to disk.
    public func loadPreview(named name: String) {
        switch name {
        case "talents":
            var m = MoundMeta()
            m.ash = 480
            m.runs = 7
            m.bestKills = 1_204
            m.clearedMaps = [0, 1]
            m.talents = [0, 1, 2, 15, 16, 30, 31, 45]
            m.unlockedCharacters = [MoundCharacter.surveyor.rawValue, MoundCharacter.lamplighter.rawValue, MoundCharacter.brickwright.rawValue]
            meta = m
            screen = .talents
        case "field", "surge", "late", "levelup":
            var m = MoundMeta()
            m.talents = [0, 1, 15]
            let r = MoundRun(character: .surveyor, mapID: 0, seed: 12345, meta: m)
            switch name {
            case "field":
                simulate(r) { $0.time >= 104 }
            case "surge":
                simulate(r, keepAlive: true) { $0.time >= 132 }
            case "late":
                simulate(r, keepAlive: true) { $0.time >= 372 }
            default:
                simulate(r, holdLevelUp: true) { $0.time >= 60 && $0.phase == .levelUp }
            }
            run = r
            lastResult = nil
            previewFrozen = name != "levelup"
            screen = .run
            ResonanceSynth.shared.start()
        default:
            screen = .title
        }
        objectWillChange.send()
    }

    private func simulate(_ r: MoundRun, holdLevelUp: Bool = false, keepAlive: Bool = false, until: (MoundRun) -> Bool) {
        var ticks = 0
        while !until(r) && r.result == nil && ticks < 24_000 {
            let p = Double(ticks)
            if keepAlive { r.refillForPreview() }
            r.setMove(cos(p * 0.03) * 1.4, sin(p * 0.041) * 1.4)
            r.tick(0.05)
            if r.phase == .levelUp {
                if holdLevelUp { break }
                autoPick(r)
            }
            ticks += 1
        }
        if !holdLevelUp {
            var guardCount = 0
            while r.phase == .levelUp && guardCount < 24 {
                autoPick(r)
                guardCount += 1
            }
        }
        r.setMove(0, 0)
    }

    private func autoPick(_ r: MoundRun) {
        var best = 0
        var bestScore = -1
        for (i, c) in r.choices.enumerated() {
            var score = 0
            switch c {
            case .evolveWeapon: score = 100
            case .newWeapon: score = r.weapons.count < 4 ? 80 : 40
            case .upgradeWeapon: score = 70
            case .newPassive: score = r.passives.count < 3 ? 55 : 30
            case .upgradePassive: score = 50
            case .salve: score = r.hp < r.maxHp * 0.5 ? 85 : 10
            case .ember: score = 15
            }
            if score > bestScore { bestScore = score; best = i }
        }
        r.choose(best)
    }
}
#endif