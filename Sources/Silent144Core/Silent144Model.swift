import Foundation
import Combine
import HiddenOnesKit

public struct Silent144Progress: Codable, Equatable {
    public var unlockedMaps: Int = 1
    public var cleared: Set<Int> = []
    public var bestWave: [Int: Int] = [:]

    public init() {}

    /// Pure bookkeeping so the campaign ladder is testable without a UI.
    public mutating func record(mapID: Int, wavesReached: Int, cleared: Bool, mapCount: Int) {
        bestWave[mapID] = max(bestWave[mapID] ?? 0, wavesReached)
        if cleared {
            self.cleared.insert(mapID)
            unlockedMaps = max(unlockedMaps, min(mapID + 2, max(mapCount, 1)))
        }
    }
}

/// Drives one battle and persists campaign progress. The battle itself is a
/// plain class; this wrapper only republishes so SwiftUI redraws.
public final class Silent144Model: ObservableObject {
    @Published public private(set) var progress: Silent144Progress
    @Published public private(set) var battle: Battle?
    @Published public private(set) var selectedMap: SilenceMap
    @Published public private(set) var difficulty: Difficulty = .signal
    @Published public private(set) var speed: Double = 1

    public let maps: [SilenceMap]
    private let store: SaveStore<Silent144Progress>?

    public init(loadFromDisk: Bool = true) {
        let catalog = SilenceMaps.all()
        self.maps = catalog
        self.store = loadFromDisk ? SaveStore<Silent144Progress>(name: "silent-144") : nil
        let loaded = loadFromDisk ? store?.load() : nil
        self.progress = loaded ?? Silent144Progress()
        self.selectedMap = catalog[0]
    }

    // MARK: - Campaign

    public func isUnlocked(_ map: SilenceMap) -> Bool {
        map.id < max(progress.unlockedMaps, 1)
    }

    public func select(_ map: SilenceMap) {
        guard isUnlocked(map) else { return }
        selectedMap = map
    }

    public func setDifficulty(_ value: Difficulty) {
        difficulty = value
    }

    public func toggleSpeed() {
        speed = speed == 1 ? 2 : 1
    }

    public func start() {
        battle = Battle(map: selectedMap, difficulty: difficulty)
        objectWillChange.send()
    }

    public func leave() {
        commitResult()
        battle = nil
    }

    public func tick(_ dt: Double) {
        guard let battle else { return }
        battle.tick(dt * speed)
        if battle.phase == .won || battle.phase == .lost {
            commitResult()
        }
        objectWillChange.send()
    }

    // MARK: - Player actions

    public func place(pad: Int, kind: TowerKind) {
        guard let battle else { return }
        _ = battle.placeTower(atPad: pad, kind: kind)
        Haptics.shared.tick(intensity: 0.35)
        objectWillChange.send()
    }

    public func upgrade(towerID: Int) {
        guard let battle else { return }
        _ = battle.upgradeTower(id: towerID)
        Haptics.shared.pulse(intensity: 0.55)
        objectWillChange.send()
    }

    public func nextWave() {
        guard let battle else { return }
        _ = battle.startWave()
        Haptics.shared.thud(intensity: 0.5)
        objectWillChange.send()
    }

    public func useSilence() {
        guard let battle else { return }
        _ = battle.triggerSilence()
        Haptics.shared.pulse(intensity: 0.85)
        objectWillChange.send()
    }

    // MARK: - Progress

    private func commitResult() {
        guard let battle else { return }
        guard battle.phase == .won || battle.phase == .lost else { return }

        let reached = battle.phase == .won ? battle.totalWaves : max(battle.wavesStarted - 1, 0)
        progress.record(mapID: battle.map.id,
                        wavesReached: reached,
                        cleared: battle.phase == .won,
                        mapCount: maps.count)
        store?.save(progress)
    }

    public func resetProgress() {
        progress = Silent144Progress()
        store?.save(progress)
        objectWillChange.send()
    }
}

#if DEBUG
extension Silent144Model {
    /// Store-screenshot hook: seed the campaign ladder so the chart is not a
    /// column of locked rows. Never reachable from a Release build.
    public func seedProgressForPreview(_ seeded: Silent144Progress) {
        progress = seeded
        objectWillChange.send()
    }
}
#endif