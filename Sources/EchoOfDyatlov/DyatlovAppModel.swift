import Foundation
import Combine
import HiddenOnesKit
import DyatlovCore

public enum DyatlovScreen: Equatable {
    case title, file, deduce
}

/// SwiftUI-facing model for Echo of Dyatlov. Wraps the pure deduction state and
/// owns navigation, audio, haptics and on-disk persistence.
public final class DyatlovAppModel: ObservableObject {
    @Published public private(set) var state: DyatlovState
    @Published public private(set) var screen: DyatlovScreen = .title
    @Published public private(set) var lastHint: DyatlovHint?
    @Published public private(set) var message: String?
    @Published public private(set) var showingSolved: Bool = false
    @Published public var previewMode: Bool = false

    private let store: SaveStore<DyatlovState>?

    public init(loadFromDisk: Bool = true) {
        let store = loadFromDisk ? SaveStore<DyatlovState>(name: "echoofdyatlov") : nil
        self.store = store
        if var loaded = store?.load() {
            loaded.normalize()
            state = loaded
        } else {
            state = DyatlovState()
        }
    }

    // MARK: Derived

    public var selectedCaseID: Int { state.selectedCase }

    public var spec: DyatlovCaseSpec {
        DyatlovCatalog.caseSpec(state.selectedCase) ?? DyatlovCatalog.cases[0]
    }

    public var progress: CaseProgress {
        state.progress(for: state.selectedCase) ?? CaseProgress(caseID: state.selectedCase)
    }

    public var chapter: DyatlovChapter {
        DyatlovCatalog.chapters[min(max(spec.chapter, 0), DyatlovCatalog.chapters.count - 1)]
    }

    // MARK: Navigation

    public func showTitle() {
        screen = .title
        showingSolved = false
        lastHint = nil
        message = nil
        ResonanceSynth.shared.stop()
        objectWillChange.send()
    }

    public func enterGame() {
        if let next = state.nextUnlockedUnsolvedCase() {
            _ = state.selectCase(next)
        }
        screen = .file
        showingSolved = false
        lastHint = nil
        message = nil
        ResonanceSynth.shared.start()
        updateAudio()
        Haptics.shared.prepare()
        objectWillChange.send()
    }

    @discardableResult
    public func openCase(_ caseID: Int) -> Bool {
        guard state.selectCase(caseID) else { return false }
        screen = .file
        showingSolved = false
        lastHint = nil
        message = nil
        if !state.isSolved(caseID) { ResonanceSynth.shared.start() }
        updateAudio()
        Haptics.shared.tick()
        persist()
        return true
    }

    public func openDeduction() {
        screen = .deduce
        showingSolved = false
        message = nil
        updateAudio()
        objectWillChange.send()
    }

    public func backToFile() {
        screen = .file
        showingSolved = false
        message = nil
        objectWillChange.send()
    }

    // MARK: Deduction input

    public func select(_ value: Int, axis: DyatlovAxis) {
        guard state.setSelection(value, axis: axis) else { return }
        message = nil
        Haptics.shared.tick()
        updateAudio()
        persist()
    }

    public func submit() {
        let result = state.submitSelectedCase()
        switch result {
        case .solved(let id, _):
            showingSolved = true
            let title = DyatlovCatalog.caseSpec(id)?.title ?? "Case"
            message = "\(title) closed."
            Haptics.shared.pulse()
        case .mistake(_, let mistakes):
            showingSolved = false
            message = "Not yet. One of the three cells conflicts with the file. Misjudgement recorded (\(mistakes))."
            Haptics.shared.tick()
        case .incomplete:
            showingSolved = false
            message = "Fill all three cells: WHO, WHEN, WHY."
            Haptics.shared.tick()
        case .locked:
            showingSolved = false
            message = "This file is not open yet."
        }
        updateAudio()
        persist()
    }

    public func askForHint() {
        guard let hint = state.hintForSelectedCase() else {
            message = "No further exclusions available in this file."
            return
        }
        lastHint = hint
        message = hint.text
        Haptics.shared.tick()
        persist()
    }

    public func nextCase() {
        if let next = state.nextUnlockedUnsolvedCase() {
            _ = state.selectCase(next)
            screen = .file
            showingSolved = false
            lastHint = nil
            message = nil
            updateAudio()
            Haptics.shared.tick()
            persist()
        } else {
            showingSolved = false
            screen = .title
            ResonanceSynth.shared.stop()
            objectWillChange.send()
        }
    }

    public func closeSolved() {
        showingSolved = false
        screen = .file
        message = nil
        objectWillChange.send()
    }

    private func updateAudio() {
        let progress = Double(state.solvedCount) / Double(DyatlovCatalog.caseCount)
        ResonanceSynth.shared.setDepth(0.32 + progress * 0.38, heat: 0.08, energy: 0.16)
    }

    private func persist() {
        store?.save(state)
    }

    // MARK: Store-screenshot fixtures

    #if DEBUG
    public func loadPreview(named name: String) {
        previewMode = true
        lastHint = nil
        message = nil
        showingSolved = false

        func solvedState(_ count: Int) -> DyatlovState {
            var s = DyatlovState()
            for c in 0..<min(count, DyatlovCatalog.caseCount) {
                guard let spec = DyatlovCatalog.caseSpec(c) else { continue }
                _ = s.setSelection(spec.solution.who, axis: .who, caseID: c)
                _ = s.setSelection(spec.solution.whenSlot, axis: .time, caseID: c)
                _ = s.setSelection(spec.solution.why, axis: .why, caseID: c)
                _ = s.submitSelectedCase(caseID: c)
            }
            return s
        }

        switch name {
        case "title":
            state = DyatlovState()
            screen = .title
        case "file":
            var s = DyatlovState()
            _ = s.selectCase(0)
            state = s
            screen = .file
        case "deduce":
            var s = DyatlovState()
            _ = s.setSelection(2, axis: .who, caseID: 0)
            _ = s.setSelection(1, axis: .time, caseID: 0)
            state = s
            lastHint = state.hintForSelectedCase(caseID: 0)
            screen = .deduce
        case "hint":
            var s = solvedState(4)
            s.selectedCase = 4
            _ = s.setSelection(5, axis: .who, caseID: 4)
            _ = s.setSelection(2, axis: .time, caseID: 4)
            state = s
            lastHint = state.hintForSelectedCase(caseID: 4)
            screen = .deduce
        case "solved":
            var s = solvedState(1)
            s.selectedCase = 0
            state = s
            screen = .deduce
            showingSolved = true
            message = "The Empty Tent closed."
        case "late":
            var s = solvedState(10)
            s.selectedCase = 10
            state = s
            screen = .file
        default:
            state = DyatlovState()
            screen = .title
        }
    }
    #endif
}