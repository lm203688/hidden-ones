import Foundation

// MARK: - Random

/// SplitMix64, kept local so the rules module stands alone. Targets are a pure
/// function of (difficulty, act, segment).
struct TinnitusRNG {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func int(_ n: Int) -> Int {
        guard n > 0 else { return 0 }
        return Int(next() % UInt64(n))
    }
}

// MARK: - Difficulty & grid

public enum TinnitusDifficulty: String, CaseIterable, Codable, Sendable {
    case murmur, ring, scream

    public var title: String {
        switch self {
        case .murmur: return "Murmur"
        case .ring: return "Ring"
        case .scream: return "Scream"
        }
    }

    public var blurb: String {
        switch self {
        case .murmur: return "Coarse knobs. Forgiving ear."
        case .ring: return "The designed instrument."
        case .scream: return "Fine knobs, a ruthless threshold."
        }
    }

    /// Similarity (0…1) needed to pass a segment.
    public var passThreshold: Double {
        switch self {
        case .murmur: return 0.86
        case .ring: return 0.93
        case .scream: return 0.96
        }
    }

    public var grid: TinnitusGrid {
        switch self {
        case .murmur: return TinnitusGrid(pitchCount: 15, phaseSteps: 12, envelopeSteps: 10, noiseSteps: 8, decaySteps: 10)
        case .ring: return TinnitusGrid.precise
        case .scream: return TinnitusGrid.precise
        }
    }
}

/// How many detents each of the five knobs has. The target is always drawn on
/// the same grid the player can reach, so a perfect match is always possible.
public struct TinnitusGrid: Codable, Equatable, Hashable, Sendable {
    public let pitchCount: Int
    public let phaseSteps: Int
    public let envelopeSteps: Int
    public let noiseSteps: Int
    public let decaySteps: Int

    public static let precise = TinnitusGrid(pitchCount: 15, phaseSteps: 24, envelopeSteps: 20, noiseSteps: 16, decaySteps: 20)

    public init(pitchCount: Int, phaseSteps: Int, envelopeSteps: Int, noiseSteps: Int, decaySteps: Int) {
        self.pitchCount = pitchCount
        self.phaseSteps = phaseSteps
        self.envelopeSteps = envelopeSteps
        self.noiseSteps = noiseSteps
        self.decaySteps = decaySteps
    }
}

// MARK: - Params

/// The five "tone holes": pitch, phase, envelope, noise, decay. All integers
/// in grid steps, so two waveforms are equal exactly when the five numbers are.
public struct TinnitusParams: Codable, Equatable, Hashable, Sendable {
    public var pitch: Int
    public var phase: Int
    public var envelope: Int
    public var noise: Int
    public var decay: Int

    public init(pitch: Int = 7, phase: Int = 0, envelope: Int = 6, noise: Int = 2, decay: Int = 8) {
        self.pitch = pitch
        self.phase = phase
        self.envelope = envelope
        self.noise = noise
        self.decay = decay
    }

    public func clamped(to grid: TinnitusGrid) -> TinnitusParams {
        TinnitusParams(pitch: min(max(pitch, 0), grid.pitchCount - 1),
                       phase: min(max(phase, 0), grid.phaseSteps - 1),
                       envelope: min(max(envelope, 0), grid.envelopeSteps - 1),
                       noise: min(max(noise, 0), grid.noiseSteps - 1),
                       decay: min(max(decay, 0), grid.decaySteps - 1))
    }
}

// MARK: - Waveform

public enum TinnitusWave {
    /// The scoring window and its sampling rate. 8 kHz × 0.8 s = 6 400 points:
    /// enough cycles to hear a semitone error, few enough to score every frame.
    public static let sampleRate: Double = 8_000
    public static let window: Double = 0.8
    public static let sampleCount: Int = 6_400

    /// Fifteen pentatonic steps from A3 (220 Hz) across two octaves.
    public static let semitoneOffsets: [Int] = (0..<15).map { step in
        let octave = step / 5
        let degree = [0, 2, 4, 7, 9][step % 5]
        return octave * 12 + degree
    }

    public static func frequency(forPitch step: Int) -> Double {
        let clamped = min(max(step, 0), semitoneOffsets.count - 1)
        return 220 * pow(2, Double(semitoneOffsets[clamped]) / 12)
    }

    public static func pitchLabel(_ step: Int) -> String {
        let names = ["A", "B", "C♯", "E", "F♯"]
        let i = min(max(step, 0), 14)
        let octave = 3 + i / 5 + (i % 5 >= 2 ? 1 : 0)
        return "\(names[i % 5])\(octave)"
    }

    /// One fixed breath-noise buffer. Both the target and the player's tone read
    /// the same buffer, so turning the noise knob compares like with like.
    static let noiseTable: [Double] = {
        var out: [Double] = []
        out.reserveCapacity(sampleCount)
        var state: UInt64 = 0x5EED_1234
        var lp: Double = 0
        for _ in 0..<sampleCount {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let unit = Double(state >> 11) / Double(1 << 53)
            let white = unit * 2 - 1
            lp += (white - lp) * 0.35
            out.append(lp)
        }
        return out
    }()

    public static func normalized(_ p: TinnitusParams, grid: TinnitusGrid) -> (phase: Double, envelope: Double, noise: Double, decay: Double) {
        let ph = Double(p.phase) / Double(max(grid.phaseSteps - 1, 1))
        let env = Double(p.envelope) / Double(max(grid.envelopeSteps - 1, 1))
        let no = Double(p.noise) / Double(max(grid.noiseSteps - 1, 1))
        let de = Double(p.decay) / Double(max(grid.decaySteps - 1, 1))
        return (ph, env, no, de)
    }

    /// Envelope: attack ramp then exponential tail.
    public static func envelope(at t: Double, envelopeStep: Double, decayStep: Double) -> Double {
        let attack = 0.004 + envelopeStep * 0.36
        let tau = 0.05 + (1 - decayStep) * 0.95
        let rise = t < attack ? t / attack : 1
        return rise * exp(-max(0, t - attack) / tau)
    }

    /// Value of the waveform at time `t` seconds into the window.
    public static func value(at t: Double, params: TinnitusParams, grid: TinnitusGrid) -> Double {
        let n = normalized(params, grid: grid)
        let f = frequency(forPitch: params.pitch)
        let phaseRad = 2 * Double.pi * n.phase
        let idx = min(max(Int(t * sampleRate), 0), sampleCount - 1)
        let tone = sin(2 * Double.pi * f * t + phaseRad)
        let noiseWeight = n.noise * 0.95
        let mixed = (1 - noiseWeight) * tone + noiseWeight * noiseTable[idx] * 1.1
        return envelope(at: t, envelopeStep: n.envelope, decayStep: n.decay) * mixed
    }

    /// The whole scoring window, sampled.
    public static func render(_ params: TinnitusParams, grid: TinnitusGrid) -> [Double] {
        var out = [Double](repeating: 0, count: sampleCount)
        let n = normalized(params, grid: grid)
        let f = frequency(forPitch: params.pitch)
        let phaseRad = 2 * Double.pi * n.phase
        let noiseWeight = n.noise * 0.95
        let dt = 1 / sampleRate
        for i in 0..<sampleCount {
            let t = Double(i) * dt
            let tone = sin(2 * Double.pi * f * t + phaseRad)
            let mixed = (1 - noiseWeight) * tone + noiseWeight * noiseTable[i] * 1.1
            out[i] = envelope(at: t, envelopeStep: n.envelope, decayStep: n.decay) * mixed
        }
        return out
    }

    /// Normalised wave overlap: 1 when the two traces sit exactly on top of
    /// each other, 0 when one is the other inverted or one is silent.
    /// Unlike a scale-free correlation this notices amplitude and envelope:
    /// a wrong decay, breath of noise or attack slope all pull it down.
    public static func similarity(_ a: [Double], _ b: [Double]) -> Double {
        let n = min(a.count, b.count)
        guard n > 1 else { return 0 }
        var diff = 0.0, na = 0.0, nb = 0.0
        for i in 0..<n {
            let d = a[i] - b[i]
            diff += d * d
            na += a[i] * a[i]
            nb += b[i] * b[i]
        }
        let denom = na.squareRoot() + nb.squareRoot()
        guard denom > 1e-12 else { return 1 }
        return min(max(1 - diff.squareRoot() / denom, 0), 1)
    }

    /// Continuous-loop sample for the audio engine: the window repeats, so the
    /// player hears exactly the shape the oscilloscope draws.
    public static func loopSample(at time: Double, params: TinnitusParams, grid: TinnitusGrid) -> Double {
        let t = time.truncatingRemainder(dividingBy: window)
        return value(at: max(t, 0), params: params, grid: grid)
    }
}

// MARK: - Scoring

public struct TinnitusScore: Equatable, Sendable {
    public let similarity: Double
    public let passed: Bool
    public let stars: Int

    public init(similarity: Double, passed: Bool, stars: Int) {
        self.similarity = similarity
        self.passed = passed
        self.stars = stars
    }
}

public enum TinnitusScoring {
    public static func judge(target: TinnitusParams, attempt: TinnitusParams, grid: TinnitusGrid, threshold: Double) -> TinnitusScore {
        let a = TinnitusWave.render(target, grid: grid)
        let b = TinnitusWave.render(attempt, grid: grid)
        let sim = TinnitusWave.similarity(a, b)
        let passed = sim >= threshold
        var stars = 0
        if passed {
            stars = 1
            if sim >= threshold + (1 - threshold) * 0.45 { stars = 2 }
            if sim >= 0.985 { stars = 3 }
        }
        return TinnitusScore(similarity: sim, passed: passed, stars: stars)
    }
}

// MARK: - Catalog

public struct TinnitusSegment: Identifiable, Equatable, Sendable {
    public let act: Int
    public let index: Int
    public let difficulty: TinnitusDifficulty
    public let grid: TinnitusGrid
    public let target: TinnitusParams

    public var id: String { TinnitusCatalog.key(difficulty, act, index) }

    public var title: String { String(format: "%02d", index + 1) }
}

public enum TinnitusCatalog {
    public static let actCount = 4
    public static let segmentsPerAct = 10

    public static let actNames: [String] = [
        "First Ring",
        "Phase Drift",
        "The Shape of Noise",
        "What the Brain Fills In"
    ]

    public static func key(_ difficulty: TinnitusDifficulty, _ act: Int, _ segment: Int) -> String {
        "\(difficulty.rawValue)-\(act)-\(segment)"
    }

    /// Deterministic target for a segment. The same numbers come back on every
    /// device and every launch; nothing is stored but the player's best score.
    public static func target(difficulty: TinnitusDifficulty, act: Int, segment: Int) -> TinnitusParams {
        let grid = difficulty.grid
        let dIndex = UInt64(TinnitusDifficulty.allCases.firstIndex(of: difficulty) ?? 0)
        let seed = 0x7173_0000 &+ dIndex << 20 &+ UInt64(act * 100 + segment) &* 2_654_435_761
        var rng = TinnitusRNG(seed: seed)
        // The opening segment of every act sits on the middle key with a clean
        // tone, so the act teaches its new range before it gets odd. The very
        // first segment of the game is the plainest wave there is.
        if act == 0 && segment == 0 {
            return TinnitusParams(pitch: 7, phase: 0, envelope: 0, noise: 0, decay: 0)
        }
        let lead = segment == 0
        let pitch: Int
        if lead {
            pitch = 7
        } else {
            // Walk outward from the middle of the scale so every act hears new
            // registers without leaving the five-step pentatonic.
            let span = min(2 + act * 3, grid.pitchCount - 1)
            let centre = 7
            let lo = max(centre - span, 0)
            let hi = min(centre + span, grid.pitchCount - 1)
            pitch = lo + rng.int(hi - lo + 1)
        }
        let phase = rng.int(grid.phaseSteps)
        let envelope = rng.int(grid.envelopeSteps)
        let noise = lead ? min(rng.int(grid.noiseSteps), grid.noiseSteps / 3) : rng.int(grid.noiseSteps)
        let decay = rng.int(grid.decaySteps)
        return TinnitusParams(pitch: pitch, phase: phase, envelope: envelope, noise: noise, decay: decay).clamped(to: grid)
    }

    public static func segment(difficulty: TinnitusDifficulty, act: Int, index: Int) -> TinnitusSegment {
        TinnitusSegment(act: act, index: index, difficulty: difficulty, grid: difficulty.grid,
                        target: target(difficulty: difficulty, act: act, segment: index))
    }

    public static func allSegments(difficulty: TinnitusDifficulty) -> [TinnitusSegment] {
        var out: [TinnitusSegment] = []
        for act in 0..<actCount {
            for i in 0..<segmentsPerAct {
                out.append(segment(difficulty: difficulty, act: act, index: i))
            }
        }
        return out
    }

    /// What the game tells the player when they are still off. Never the answer:
    /// only which holes are certainly wrong, or a direction nudged by the ear.
    public static func hint(target: TinnitusParams, attempt: TinnitusParams, grid: TinnitusGrid) -> String {
        var wrong: [String] = []
        if target.pitch != attempt.pitch { wrong.append("pitch") }
        if target.phase != attempt.phase { wrong.append("phase") }
        if target.envelope != attempt.envelope { wrong.append("envelope") }
        if target.noise != attempt.noise { wrong.append("noise") }
        if target.decay != attempt.decay { wrong.append("decay") }
        if wrong.isEmpty { return "The two traces sit on top of each other." }
        return "Not yet right: " + wrong.joined(separator: ", ") + "."
    }
}

// MARK: - Progress

public struct TinnitusProgress: Codable, Equatable, Sendable {
    /// Best similarity per segment key, 0…1.
    public var best: [String: Double] = [:]
    /// Segments passed at least once, any difficulty.
    public var cleared: Set<String> = []
    /// Free-shaping sketches the player saved.
    public var compositions: [[TinnitusParams]] = []

    public init() {}

    public func bestScore(_ difficulty: TinnitusDifficulty, _ act: Int, _ segment: Int) -> Double {
        best[TinnitusCatalog.key(difficulty, act, segment)] ?? 0
    }

    public func isCleared(_ difficulty: TinnitusDifficulty, _ act: Int, _ segment: Int) -> Bool {
        cleared.contains(TinnitusCatalog.key(difficulty, act, segment))
    }

    /// Segment 1 of act 1 is always open; everything else opens when the one
    /// before it is cleared.
    public func isUnlocked(_ difficulty: TinnitusDifficulty, _ act: Int, _ segment: Int) -> Bool {
        if act == 0 && segment == 0 { return true }
        if segment > 0 {
            return isCleared(difficulty, act, segment - 1)
        }
        return act > 0 && isCleared(difficulty, act - 1, TinnitusCatalog.segmentsPerAct - 1)
    }

    public func actCleared(_ difficulty: TinnitusDifficulty, _ act: Int) -> Bool {
        (0..<TinnitusCatalog.segmentsPerAct).allSatisfy { isCleared(difficulty, act, $0) }
    }

    public func stars(_ difficulty: TinnitusDifficulty, _ act: Int, _ segment: Int) -> Int {
        guard isCleared(difficulty, act, segment) else { return 0 }
        let sim = bestScore(difficulty, act, segment)
        let threshold = difficulty.passThreshold
        if sim >= 0.985 { return 3 }
        if sim >= threshold + (1 - threshold) * 0.45 { return 2 }
        return 1
    }

    public func totalCleared(_ difficulty: TinnitusDifficulty) -> Int {
        (0..<TinnitusCatalog.actCount).reduce(0) { acc, act in
            acc + (0..<TinnitusCatalog.segmentsPerAct).filter { isCleared(difficulty, act, $0) }.count
        }
    }

    /// Free shaping opens once all forty segments are passed on the gentlest
    /// difficulty — the instrument is a reward for hearing, not a menu item.
    public var freeModeUnlocked: Bool {
        totalCleared(.murmur) == TinnitusCatalog.actCount * TinnitusCatalog.segmentsPerAct
    }

    @discardableResult
    public mutating func record(_ difficulty: TinnitusDifficulty, _ act: Int, _ segment: Int, score: TinnitusScore) -> Bool {
        let k = TinnitusCatalog.key(difficulty, act, segment)
        let previous = best[k] ?? 0
        if score.similarity > previous { best[k] = score.similarity }
        var newlyCleared = false
        if score.passed && !cleared.contains(k) {
            cleared.insert(k)
            newlyCleared = true
        }
        return newlyCleared
    }

    @discardableResult
    public mutating func saveComposition(_ steps: [TinnitusParams]) -> Bool {
        guard freeModeUnlocked, !steps.isEmpty, compositions.count < 12 else { return false }
        compositions.append(Array(steps.prefix(10)))
        return true
    }
}