import Foundation
import Combine
import HiddenOnesKit
import MemorySeaCore

public enum MemorySeaScreen: Equatable {
    case title, board, archive
}

public struct MemoryRipple: Equatable {
    public let index: Int
    public let tier: Int
    public let serial: Int
}

/// SwiftUI-facing wrapper around the pure `MemorySeaState` value. Every mutation
/// passes through here so the save, haptics and audio stay in step.
public final class MemorySeaAppModel: ObservableObject {
    @Published public private(set) var state: MemorySeaState
    @Published public private(set) var screen: MemorySeaScreen = .title
    @Published public private(set) var selectedIndex: Int?
    @Published public private(set) var ripple: MemoryRipple?
    @Published public private(set) var notice: String?
    @Published public private(set) var lastDelivery: MemoryDelivery?
    @Published public var previewMode: Bool = false

    private let store: SaveStore<MemorySeaState>?
    private var rippleSerial = 0

    public init(loadFromDisk: Bool = true) {
        let store = loadFromDisk ? SaveStore<MemorySeaState>(name: "memorysea") : nil
        self.store = store
        if var loaded = store?.load() {
            loaded.normalize()
            state = loaded
        } else {
            state = MemorySeaState.fresh()
        }
    }

    // MARK: Derived

    public var order: MemoryOrder? { state.currentOrder }

    public var chapter: MemoryChapter { MemoryCatalog.chapter(state.currentChapter) }

    public var selectedTier: Int? {
        guard let i = selectedIndex, i >= 0, i < state.cells.count else { return nil }
        return state.cells[i]
    }

    public var canDeliverCurrent: Bool {
        guard let order = state.currentOrder else { return false }
        return state.canDeliver(order)
    }

    // MARK: Navigation

    public func showTitle() {
        screen = .title
        selectedIndex = nil
        notice = nil
        ResonanceSynth.shared.stop()
        objectWillChange.send()
    }

    public func begin() {
        screen = .board
        selectedIndex = nil
        notice = nil
        ResonanceSynth.shared.start()
        updateAudio()
        Haptics.shared.prepare()
        objectWillChange.send()
    }

    public func showArchive() {
        screen = .archive
        selectedIndex = nil
        ResonanceSynth.shared.stop()
        objectWillChange.send()
    }

    // MARK: Board input

    public func tapCell(_ index: Int) {
        guard screen == .board, index >= 0, index < state.cells.count else { return }
        if let selected = selectedIndex {
            if selected == index {
                selectedIndex = nil
                Haptics.shared.tick()
                return
            }
            if state.canMerge(selected, index), let tier = state.merge(selected, index) {
                selectedIndex = nil
                ripple = nil
                rippleSerial += 1
                ripple = MemoryRipple(index: index, tier: tier, serial: rippleSerial)
                notice = nil
                Haptics.shared.thud()
                updateAudio()
                persist()
                return
            }
            // Tapping another fragment switches the selection; tapping an empty
            // cell with a fragment held simply clears the selection.
            if state.cells[index] != nil {
                selectedIndex = index
                Haptics.shared.tick()
            } else {
                selectedIndex = nil
            }
            return
        }
        if state.cells[index] != nil {
            selectedIndex = index
            Haptics.shared.tick()
        }
    }

    public func drawFromTide() {
        guard screen == .board else { return }
        guard let index = state.tideDraw() else {
            notice = "The board is full. Release a fragment to make room."
            Haptics.shared.tick()
            return
        }
        selectedIndex = index
        notice = nil
        ripple = nil
        rippleSerial += 1
        ripple = MemoryRipple(index: index, tier: state.cells[index] ?? 0, serial: rippleSerial)
        Haptics.shared.tick()
        updateAudio()
        persist()
    }

    public func releaseSelected() {
        guard let selected = selectedIndex else { return }
        if state.release(at: selected) {
            selectedIndex = nil
            notice = "Fragment released."
            Haptics.shared.tick()
            persist()
        }
    }

    public func deliverCurrent() {
        guard let order = state.currentOrder, state.canDeliver(order),
              let result = state.deliver(order) else {
            notice = "Not enough fragments for this order yet."
            Haptics.shared.tick()
            return
        }
        lastDelivery = result
        selectedIndex = nil
        ripple = nil
        let unlockedText: String
        if let nid = result.narrativeID, let narrative = MemoryCatalog.narrative(nid) {
            unlockedText = "Memory restored: \(narrative.title)"
        } else {
            unlockedText = "Delivered: \(order.title)"
        }
        notice = unlockedText
        Haptics.shared.pulse()
        updateAudio()
        persist()
    }

    public func clearNotice() {
        notice = nil
    }

    private func updateAudio() {
        let progress = Double(state.completedCount) / Double(MemoryCatalog.orderCount)
        ResonanceSynth.shared.setDepth(0.18 + progress * 0.62,
                                       heat: 0.16,
                                       energy: 0.22 + progress * 0.2)
    }

    private func persist() {
        store?.save(state)
    }

    // MARK: Store-screenshot fixtures

    #if DEBUG
    public func loadPreview(named name: String) {
        previewMode = true
        selectedIndex = nil
        notice = nil
        lastDelivery = nil
        ripple = nil

        func makeState(completed: Int, cells: [Int?]) -> MemorySeaState {
            var s = MemorySeaState(
                cells: cells,
                completedOrders: Array(0..<completed),
                unlockedNarratives: Array(0..<(completed / 3)),
                totalMerges: completed + 14,
                totalDraws: completed + 22,
                totalDelivered: completed
            )
            s.normalize()
            return s
        }

        let crafted: [Int?] = [
            2, 2, 3, 1, 0,
            1, 0, 3, 2, 4,
            0, 2, 1, 4, 3,
            3, 4, 0, 1, 2,
            4, 1, 2, 0, 0,
            nil, nil, nil, nil, nil
        ]

        switch name {
        case "title":
            state = .fresh()
            screen = .title
        case "board", "order":
            state = makeState(completed: 3, cells: crafted)
            screen = .board
        case "merge":
            var cells = crafted
            cells[12] = 4
            cells[13] = 4
            state = makeState(completed: 10, cells: cells)
            screen = .board
            selectedIndex = 12
            rippleSerial += 1
            ripple = MemoryRipple(index: 13, tier: 5, serial: rippleSerial)
        case "archive":
            state = makeState(completed: 36, cells: crafted)
            screen = .archive
        case "late":
            let lateCells: [Int?] = [
                14, 14, 16, 13, 12,
                13, 15, 16, 12, 17,
                12, 13, 15, 17, 16,
                14, 12, 13, 16, 15,
                17, 15, 14, 12, 13,
                16, nil, nil, nil, nil
            ]
            state = makeState(completed: 75, cells: lateCells)
            screen = .board
            selectedIndex = 0
        default:
            state = .fresh()
            screen = .title
        }
    }
    #endif
}