import Foundation
import Combine
import HiddenOnesKit
import TinnitusCore

public enum TinnitusScreen {
    case title, play, free
}

public enum TinnitusKnob: String, CaseIterable, Identifiable {
    case pitch, phase, envelope, noise, decay

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .pitch: return "Pitch"
        case .phase: return "Phase"
        case .envelope: return "Envelope"
        case .noise: return "Noise"
        case .decay: return "Decay"
        }
    }

    public var blurb: String {
        switch self {
        case .pitch: return "Which step of the pentatonic ladder"
        case .phase: return "Where in the cycle the tone starts"
        case .envelope: return "How slowly the swell opens"
        case .noise: return "How much breath sits inside the tone"
        case .decay: return "How long the tail runs"
        }
    }
}

/// SwiftUI-facing wrapper: holds the save, the current attempt, and pushes the
/// live waveform to both the screen and the tone generator.
public final class TinnitusAppModel: ObservableObject {
    @Published public private(set) var progress: TinnitusProgress
    @Published public private(set) var difficulty: TinnitusDifficulty = .ring
    @Published public private(set) var screen: TinnitusScreen = .title
    @Published public private(set) var act: Int = 0
    @Published public private(set) var segmentIndex: Int = 0
    @Published public private(set) var attempt: TinnitusParams = TinnitusParams()
    @Published public private(set) var liveScore: TinnitusScore = TinnitusScore(similarity: 0, passed: false, stars: 0)
    @Published public private(set) var lastScore: TinnitusScore?
    @Published public private(set) var showingResult: Bool = false
    @Published public private(set) var auditionTarget: Bool = false
    @Published public private(set) var composition: [TinnitusParams] = []
    @Published public private(set) var exportedFile: URL?
    @Published public private(set) var lastCaptureCleared: Bool = false

    private let store: SaveStore<TinnitusProgress>?

    public init(loadFromDisk: Bool = true) {
        let store = loadFromDisk ? SaveStore<TinnitusProgress>(name: "tinnitus") : nil
        self.store = store
        if let loaded = store?.load() {
            progress = loaded
        } else {
            progress = TinnitusProgress()
        }
        attempt = TinnitusParams().clamped(to: difficulty.grid)
        refreshLive()
    }

    // MARK: Derived

    public var grid: TinnitusGrid { difficulty.grid }

    public var segment: TinnitusSegment {
        TinnitusCatalog.segment(difficulty: difficulty, act: act, index: segmentIndex)
    }

    public var target: TinnitusParams { segment.target }

    public var threshold: Double { difficulty.passThreshold }

    public var distortion: Double { max(0, 1 - liveScore.similarity) }

    public func value(_ knob: TinnitusKnob, of p: TinnitusParams) -> Int {
        switch knob {
        case .pitch: return p.pitch
        case .phase: return p.phase
        case .envelope: return p.envelope
        case .noise: return p.noise
        case .decay: return p.decay
        }
    }

    public func steps(_ knob: TinnitusKnob, grid g: TinnitusGrid? = nil) -> Int {
        let gr = g ?? difficulty.grid
        switch knob {
        case .pitch: return gr.pitchCount
        case .phase: return gr.phaseSteps
        case .envelope: return gr.envelopeSteps
        case .noise: return gr.noiseSteps
        case .decay: return gr.decaySteps
        }
    }

    public func valueText(_ knob: TinnitusKnob, of p: TinnitusParams) -> String {
        switch knob {
        case .pitch: return TinnitusWave.pitchLabel(p.pitch)
        default: return "\(value(knob, of: p))"
        }
    }

    // MARK: Navigation

    public func setDifficulty(_ d: TinnitusDifficulty) {
        difficulty = d
        audit()
        objectWillChange.send()
    }

    public func showTitle() {
        TinnitusTone.shared.silence()
        screen = .title
        showingResult = false
        objectWillChange.send()
    }

    public func open(act a: Int, segment s: Int) {
        guard progress.isUnlocked(difficulty, a, s) else { return }
        act = a
        segmentIndex = s
        attempt = TinnitusParams().clamped(to: difficulty.grid)
        lastScore = nil
        showingResult = false
        screen = .play
        refreshLive()
        audit()
        objectWillChange.send()
    }

    /// Open the first segment that is not cleared yet on this difficulty.
    public func continueRun() {
        for a in 0..<TinnitusCatalog.actCount {
            for s in 0..<TinnitusCatalog.segmentsPerAct {
                if progress.isUnlocked(difficulty, a, s) && !progress.isCleared(difficulty, a, s) {
                    open(act: a, segment: s)
                    return
                }
            }
        }
        open(act: TinnitusCatalog.actCount - 1, segment: TinnitusCatalog.segmentsPerAct - 1)
    }

    public func openFree() {
        guard progress.freeModeUnlocked else { return }
        attempt = TinnitusParams().clamped(to: TinnitusGrid.precise)
        showingResult = false
        screen = .free
        refreshLive()
        audit()
        objectWillChange.send()
    }

    // MARK: Knobs

    public func step(_ knob: TinnitusKnob, by delta: Int) {
        guard screen == .play || screen == .free else { return }
        let g = screen == .free ? TinnitusGrid.precise : difficulty.grid
        var p = attempt
        let newValue = min(max(value(knob, of: p) + delta, 0), steps(knob, grid: g) - 1)
        switch knob {
        case .pitch: p.pitch = newValue
        case .phase: p.phase = newValue
        case .envelope: p.envelope = newValue
        case .noise: p.noise = newValue
        case .decay: p.decay = newValue
        }
        attempt = p.clamped(to: g)
        refreshLive()
        audit()
        objectWillChange.send()
    }

    public func randomiseAttempt() {
        guard screen == .free else { return }
        let g = TinnitusGrid.precise
        attempt = TinnitusParams(pitch: Int.random(in: 0..<g.pitchCount),
                                 phase: Int.random(in: 0..<g.phaseSteps),
                                 envelope: Int.random(in: 0..<g.envelopeSteps),
                                 noise: Int.random(in: 0..<g.noiseSteps),
                                 decay: Int.random(in: 0..<g.decaySteps))
        refreshLive()
        audit()
        objectWillChange.send()
    }

    public func resetAttempt() {
        let g = screen == .free ? TinnitusGrid.precise : difficulty.grid
        attempt = TinnitusParams().clamped(to: g)
        refreshLive()
        audit()
        objectWillChange.send()
    }

    public func toggleAuditionTarget() {
        auditionTarget.toggle()
        audit()
        objectWillChange.send()
    }

    public func beginAudition() {
        TinnitusTone.shared.start()
        audit()
    }

    public func endAudition() {
        TinnitusTone.shared.silence()
    }

    // MARK: Judging

    public func submit() {
        guard screen == .play else { return }
        let score = TinnitusScoring.judge(target: target, attempt: attempt, grid: grid, threshold: threshold)
        lastScore = score
        progress.record(difficulty, act, segmentIndex, score: score)
        store?.save(progress)
        showingResult = true
        if score.passed { Haptics.shared.pulse(intensity: 0.7) } else { Haptics.shared.thud(intensity: 0.5) }
        objectWillChange.send()
    }

    public func retry() {
        showingResult = false
        lastScore = nil
        attempt = TinnitusParams().clamped(to: difficulty.grid)
        refreshLive()
        audit()
        objectWillChange.send()
    }

    public func next() {
        showingResult = false
        if segmentIndex < TinnitusCatalog.segmentsPerAct - 1 {
            open(act: act, segment: segmentIndex + 1)
        } else if act < TinnitusCatalog.actCount - 1 {
            open(act: act + 1, segment: 0)
        } else {
            showTitle()
        }
    }

    // MARK: Free shaping

    public func captureStep() {
        guard screen == .free, composition.count < 10 else { return }
        composition.append(attempt)
        exportedFile = nil
        Haptics.shared.tick(intensity: 0.4)
        objectWillChange.send()
    }

    public func clearComposition() {
        composition = []
        exportedFile = nil
        objectWillChange.send()
    }

    public func saveSketch() {
        guard progress.saveComposition(composition) else { return }
        store?.save(progress)
        objectWillChange.send()
    }

    /// Render the captured steps to a 30-second WAV in the temporary directory
    /// and hand back the URL for sharing.
    @discardableResult
    public func exportComposition() -> URL? {
        guard screen == .free, !composition.isEmpty else { return nil }
        let data = TinnitusWav.compositionFile(composition, grid: TinnitusGrid.precise)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("tinnitus-sketch.wav")
        do {
            try data.write(to: url, options: .atomic)
            exportedFile = url
            Haptics.shared.pulse(intensity: 0.6)
        } catch {
            exportedFile = nil
        }
        objectWillChange.send()
        return exportedFile
    }

    // MARK: Private

    private func refreshLive() {
        let g = screen == .free ? TinnitusGrid.precise : difficulty.grid
        liveScore = TinnitusScoring.judge(target: screen == .free ? attempt : target, attempt: attempt, grid: g, threshold: threshold)
    }

    /// Push the audible trace to the tone generator. In play mode the player
    /// hears their own attempt (or the target, if they are auditioning it).
    private func audit() {
        guard screen == .play || screen == .free else {
            TinnitusTone.shared.silence()
            return
        }
        let g = screen == .free ? TinnitusGrid.precise : difficulty.grid
        let p = (screen == .play && auditionTarget) ? target : attempt
        TinnitusTone.shared.set(params: p, grid: g)
        TinnitusTone.shared.start()
    }
}

#if DEBUG
extension TinnitusAppModel {
    /// Store-screenshot hook: CI launches with `--screen=title|play|hint|result|free`.
    /// Fixtures never load or write the disk save.
    public func loadPreview(named name: String) {
        let g = TinnitusDifficulty.ring.grid
        switch name {
        case "play":
            screen = .play
            act = 1
            segmentIndex = 3
            // Part-way through tuning: pitch already found, phase and decay close.
            let t = target
            attempt = TinnitusParams(pitch: t.pitch,
                                     phase: min(t.phase + 1, g.phaseSteps - 1),
                                     envelope: t.envelope,
                                     noise: t.noise,
                                     decay: min(t.decay + 1, g.decaySteps - 1))
            seedProgress(clearedUpTo: 13)
            refreshLive()
        case "result":
            screen = .play
            act = 0
            segmentIndex = 2
            seedProgress(clearedUpTo: 2)
            attempt = target
            let score = TinnitusScoring.judge(target: target, attempt: target, grid: g, threshold: threshold)
            lastScore = score
            showingResult = true
            liveScore = score
        case "free":
            screen = .free
            attempt = TinnitusParams(pitch: 4, phase: 6, envelope: 9, noise: 3, decay: 11)
            composition = [TinnitusParams(pitch: 4, phase: 6, envelope: 9, noise: 3, decay: 11),
                           TinnitusParams(pitch: 7, phase: 0, envelope: 4, noise: 1, decay: 6),
                           TinnitusParams(pitch: 10, phase: 12, envelope: 12, noise: 5, decay: 14)]
            seedProgress(clearedUpTo: 40)
            refreshLive()
        default:
            seedProgress(clearedUpTo: 13)
            screen = .title
        }
        objectWillChange.send()
    }

    /// Mark the first `count` murmur segments as cleared so the board shows a
    /// played-in profile rather than forty empty dots.
    private func seedProgress(clearedUpTo count: Int) {
        var p = TinnitusProgress()
        let score = TinnitusScore(similarity: 0.952, passed: true, stars: 2)
        var made = 0
        for a in 0..<TinnitusCatalog.actCount {
            for s in 0..<TinnitusCatalog.segmentsPerAct {
                if made >= count { break }
                p.record(.murmur, a, s, score: score)
                made += 1
            }
        }
        progress = p
    }
}
#endif