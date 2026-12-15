import XCTest
@testable import TinnitusCore

final class TinnitusTests: XCTestCase {

    private let grid = TinnitusGrid.precise

    private func sim(_ a: TinnitusParams, _ b: TinnitusParams, grid: TinnitusGrid? = nil) -> Double {
        let g = grid ?? self.grid
        return TinnitusWave.similarity(TinnitusWave.render(a, grid: g), TinnitusWave.render(b, grid: g))
    }

    // MARK: Waveform

    func testPentatonicScaleRisesOverTwoOctaves() {
        XCTAssertEqual(TinnitusWave.semitoneOffsets.count, 15)
        XCTAssertEqual(TinnitusWave.frequency(forPitch: 0), 220, accuracy: 0.001)
        var last = 0.0
        for i in 0..<15 {
            let f = TinnitusWave.frequency(forPitch: i)
            XCTAssertGreaterThan(f, last)
            last = f
        }
        // Five steps up is one octave.
        XCTAssertEqual(TinnitusWave.frequency(forPitch: 5) / TinnitusWave.frequency(forPitch: 0), 2, accuracy: 0.0001)
        XCTAssertEqual(TinnitusWave.frequency(forPitch: 99), TinnitusWave.frequency(forPitch: 14), "out of range clamps")
        XCTAssertFalse(TinnitusWave.pitchLabel(0).isEmpty)
    }

    func testRenderedWindowHasTheDeclaredSize() {
        let samples = TinnitusWave.render(TinnitusParams(), grid: grid)
        XCTAssertEqual(samples.count, TinnitusWave.sampleCount)
        XCTAssertEqual(samples.count, Int(TinnitusWave.sampleRate * TinnitusWave.window))
        let peak = samples.map { abs($0) }.max() ?? 0
        XCTAssertGreaterThan(peak, 0.2)
        XCTAssertLessThan(peak, 1.6)
        XCTAssertEqual(samples[0], 0, accuracy: 0.02, "the envelope starts from silence")
    }

    func testEnvelopeRisesThenFalls() {
        let early = TinnitusWave.envelope(at: 0.01, envelopeStep: 0.5, decayStep: 0.5)
        let peak = TinnitusWave.envelope(at: 0.2, envelopeStep: 0.5, decayStep: 0.5)
        let late = TinnitusWave.envelope(at: 0.7, envelopeStep: 0.5, decayStep: 0.5)
        XCTAssertGreaterThan(peak, early)
        XCTAssertGreaterThan(peak, late)
        XCTAssertEqual(TinnitusWave.envelope(at: 0, envelopeStep: 0.5, decayStep: 0.5), 0)
    }

    func testLoopSampleWrapsAtTheWindowEdge() {
        let p = TinnitusParams(pitch: 6, phase: 4, envelope: 5, noise: 2, decay: 6)
        let a = TinnitusWave.loopSample(at: 0.25, params: p, grid: grid)
        let b = TinnitusWave.loopSample(at: 0.25 + TinnitusWave.window * 3, params: p, grid: grid)
        XCTAssertEqual(a, b, accuracy: 0.0001)
    }

    // MARK: Similarity

    func testIdenticalTracesScoreOne() {
        let p = TinnitusParams(pitch: 7, phase: 5, envelope: 6, noise: 3, decay: 8)
        XCTAssertEqual(sim(p, p), 1.0, accuracy: 0.0001)
    }

    func testHalfACycleOutOfPhaseScoresZero() {
        let a = TinnitusParams(pitch: 7, phase: 0, envelope: 10, noise: 0, decay: 10)
        let b = TinnitusParams(pitch: 7, phase: grid.phaseSteps / 2, envelope: 10, noise: 0, decay: 10)
        XCTAssertLessThan(sim(a, b), 0.05)
    }

    func testASemitoneWrongCollapsesTheOverlap() {
        let a = TinnitusParams(pitch: 7, phase: 5, envelope: 6, noise: 2, decay: 8)
        var b = a
        b.pitch += 1
        XCTAssertLessThan(sim(a, b), 0.6)
    }

    func testEveryKnobMovesTheScore() {
        let base = TinnitusParams(pitch: 7, phase: 5, envelope: 6, noise: 3, decay: 8)
        var phase = base; phase.phase += 1
        var env = base; env.envelope += 1
        var noise = base; noise.noise += 1
        var decay = base; decay.decay += 1
        XCTAssertLessThan(sim(base, phase), 0.92, "one phase detent must be audible in the score")
        XCTAssertLessThan(sim(base, env), 0.99)
        XCTAssertLessThan(sim(base, noise), 0.99)
        XCTAssertLessThan(sim(base, decay), 0.99)
    }

    func testNoiseKnobIsMostVisibleWhenTheToneIsNoisy() {
        let target = TinnitusParams(pitch: 9, phase: 3, envelope: 10, noise: 12, decay: 10)
        var off = target
        off.noise -= 1
        XCTAssertLessThan(sim(target, off), 0.99)
    }

    func testSimilarityIsSymmetricAndBounded() {
        let a = TinnitusParams(pitch: 3, phase: 2, envelope: 4, noise: 6, decay: 2)
        let b = TinnitusParams(pitch: 11, phase: 20, envelope: 15, noise: 1, decay: 18)
        let ab = sim(a, b)
        let ba = sim(b, a)
        XCTAssertEqual(ab, ba, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(ab, 0)
        XCTAssertLessThanOrEqual(ab, 1)
        let rendered = TinnitusWave.render(a, grid: grid)
        XCTAssertGreaterThan(TinnitusWave.similarity(rendered, [Double](repeating: 0, count: rendered.count)), -0.001)
    }

    // MARK: Difficulty

    func testThreeDifficultiesWithRisingThresholds() {
        XCTAssertEqual(TinnitusDifficulty.allCases.count, 3)
        let t = TinnitusDifficulty.allCases.map { $0.passThreshold }
        XCTAssertEqual(t, t.sorted())
        XCTAssertEqual(Set(t).count, 3)
        XCTAssertGreaterThan(TinnitusDifficulty.murmur.grid.phaseSteps, 0)
        XCTAssertLessThan(TinnitusDifficulty.murmur.grid.phaseSteps, TinnitusDifficulty.ring.grid.phaseSteps)
        XCTAssertEqual(TinnitusDifficulty.ring.grid, TinnitusDifficulty.scream.grid)
        XCTAssertFalse(TinnitusDifficulty.scream.blurb.isEmpty)
    }

    // MARK: Catalog

    func testFourActsOfTenSegmentsPerDifficulty() {
        XCTAssertEqual(TinnitusCatalog.actNames.count, 4)
        for d in TinnitusDifficulty.allCases {
            let all = TinnitusCatalog.allSegments(difficulty: d)
            XCTAssertEqual(all.count, 40)
            XCTAssertEqual(Set(all.map { $0.target }).count, 40, "no two segments share a target")
            XCTAssertEqual(Set(all.map { $0.id }).count, 40)
        }
    }

    func testTargetsAreDeterministicAndOnTheGrid() {
        for d in TinnitusDifficulty.allCases {
            for act in 0..<TinnitusCatalog.actCount {
                for seg in 0..<TinnitusCatalog.segmentsPerAct {
                    let a = TinnitusCatalog.target(difficulty: d, act: act, segment: seg)
                    let b = TinnitusCatalog.target(difficulty: d, act: act, segment: seg)
                    XCTAssertEqual(a, b)
                    let g = d.grid
                    XCTAssertTrue((0..<g.pitchCount).contains(a.pitch))
                    XCTAssertTrue((0..<g.phaseSteps).contains(a.phase))
                    XCTAssertTrue((0..<g.envelopeSteps).contains(a.envelope))
                    XCTAssertTrue((0..<g.noiseSteps).contains(a.noise))
                    XCTAssertTrue((0..<g.decaySteps).contains(a.decay))
                    XCTAssertEqual(a, a.clamped(to: g))
                }
            }
        }
    }

    func testTheFirstSegmentOfAnActLeadsWithACleanTone() {
        for d in TinnitusDifficulty.allCases {
            for act in 0..<TinnitusCatalog.actCount {
                let target = TinnitusCatalog.target(difficulty: d, act: act, segment: 0)
                XCTAssertEqual(target.pitch, 7, "act opener sits on the middle key")
                XCTAssertLessThanOrEqual(target.noise, d.grid.noiseSteps / 3, "act openers stay clean")
                XCTAssertEqual(TinnitusCatalog.target(difficulty: d, act: 0, segment: 0), TinnitusParams(pitch: 7, phase: 0, envelope: 0, noise: 0, decay: 0))
            }
        }
    }

    func testEverySegmentIsSolvableForThreeStars() {
        for d in TinnitusDifficulty.allCases {
            for seg in TinnitusCatalog.allSegments(difficulty: d) {
                let score = TinnitusScoring.judge(target: seg.target, attempt: seg.target, grid: seg.grid, threshold: d.passThreshold)
                XCTAssertTrue(score.passed)
                XCTAssertEqual(score.stars, 3)
                XCTAssertEqual(score.similarity, 1, accuracy: 0.0001)
            }
        }
    }

    // MARK: Scoring

    func testAWrongToneFailsAndEarnsNoStar() {
        let d = TinnitusDifficulty.ring
        let target = TinnitusCatalog.target(difficulty: d, act: 0, segment: 3)
        var attempt = target
        attempt.pitch = (attempt.pitch + 2) % 15
        let score = TinnitusScoring.judge(target: target, attempt: attempt, grid: d.grid, threshold: d.passThreshold)
        XCTAssertFalse(score.passed)
        XCTAssertEqual(score.stars, 0)
        XCTAssertLessThan(score.similarity, d.passThreshold)
    }

    func testScreamIsStricterThanMurmurForTheSameMistake() {
        let murmur = TinnitusCatalog.segment(difficulty: .murmur, act: 0, index: 4)
        let scream = TinnitusCatalog.segment(difficulty: .scream, act: 0, index: 4)
        var near = murmur.target
        near.phase = min(near.phase + 1, murmur.grid.phaseSteps - 1)
        let murmurScore = TinnitusScoring.judge(target: murmur.target, attempt: near, grid: murmur.grid, threshold: TinnitusDifficulty.murmur.passThreshold)
        var nearScream = scream.target
        nearScream.phase = min(nearScream.phase + 1, scream.grid.phaseSteps - 1)
        let screamScore = TinnitusScoring.judge(target: scream.target, attempt: nearScream, grid: scream.grid, threshold: TinnitusDifficulty.scream.passThreshold)
        XCTAssertFalse(screamScore.passed, "one detent off must not pass the strictest ear")
        XCTAssertGreaterThan(murmurScore.similarity, 0, "score is always reported")
    }

    func testStarsClimbWithSimilarity() {
        let d = TinnitusDifficulty.murmur
        let target = TinnitusCatalog.target(difficulty: d, act: 0, segment: 0)
        var near = target
        near.decay = min(near.decay + 1, d.grid.decaySteps - 1)
        let nearScore = TinnitusScoring.judge(target: target, attempt: near, grid: d.grid, threshold: d.passThreshold)
        XCTAssertTrue(nearScore.passed)
        XCTAssertEqual(nearScore.stars, 2, "one gentle detent off is a pass with two stars, not three")
        let perfect = TinnitusScoring.judge(target: target, attempt: target, grid: d.grid, threshold: d.passThreshold)
        XCTAssertEqual(perfect.stars, 3)
        XCTAssertGreaterThanOrEqual(perfect.stars, nearScore.stars)
    }

    // MARK: Hints

    func testHintsNameTheWrongHolesButNeverTheAnswer() {
        let target = TinnitusParams(pitch: 7, phase: 4, envelope: 5, noise: 2, decay: 6)
        var attempt = target
        attempt.phase = 9
        attempt.decay = 1
        let hint = TinnitusCatalog.hint(target: target, attempt: attempt, grid: grid)
        XCTAssertTrue(hint.contains("phase"))
        XCTAssertTrue(hint.contains("decay"))
        XCTAssertFalse(hint.contains("pitch"))
        XCTAssertFalse(hint.contains("9"), "the hint must not leak a target value")
        let exact = TinnitusCatalog.hint(target: target, attempt: target, grid: grid)
        XCTAssertFalse(exact.contains("Not yet"))
    }

    // MARK: Progress

    func testOnlyTheFirstSegmentIsOpenAtTheStart() {
        let p = TinnitusProgress()
        XCTAssertTrue(p.isUnlocked(.ring, 0, 0))
        XCTAssertFalse(p.isUnlocked(.ring, 0, 1))
        XCTAssertFalse(p.isUnlocked(.ring, 1, 0))
        XCTAssertFalse(p.isUnlocked(.ring, 3, 9))
        XCTAssertFalse(p.freeModeUnlocked)
        XCTAssertEqual(p.bestScore(.ring, 0, 0), 0)
        XCTAssertEqual(p.stars(.ring, 0, 0), 0)
    }

    func testClearingASegmentOpensTheNext() {
        var p = TinnitusProgress()
        let score = TinnitusScore(similarity: 0.96, passed: true, stars: 2)
        let new = p.record(.ring, 0, 0, score: score)
        XCTAssertTrue(new)
        XCTAssertTrue(p.isCleared(.ring, 0, 0))
        XCTAssertTrue(p.isUnlocked(.ring, 0, 1))
        XCTAssertFalse(p.isUnlocked(.ring, 1, 0))
        XCTAssertEqual(p.bestScore(.ring, 0, 0), 0.96, accuracy: 0.0001)
        let again = p.record(.ring, 0, 0, score: score)
        XCTAssertFalse(again, "re-clearing is not a new clear")
    }

    func testFailingKeepsTheBestScoreButNeverClears() {
        var p = TinnitusProgress()
        let fail = TinnitusScore(similarity: 0.42, passed: false, stars: 0)
        p.record(.scream, 0, 0, score: fail)
        XCTAssertFalse(p.isCleared(.scream, 0, 0))
        XCTAssertEqual(p.bestScore(.scream, 0, 0), 0.42, accuracy: 0.0001)
        let better = TinnitusScore(similarity: 0.55, passed: false, stars: 0)
        p.record(.scream, 0, 0, score: better)
        XCTAssertEqual(p.bestScore(.scream, 0, 0), 0.55, accuracy: 0.0001)
        let pass = TinnitusScore(similarity: 0.97, passed: true, stars: 3)
        p.record(.scream, 0, 0, score: pass)
        XCTAssertTrue(p.isCleared(.scream, 0, 0))
        p.record(.scream, 0, 0, score: fail)
        XCTAssertEqual(p.bestScore(.scream, 0, 0), 0.97, accuracy: 0.0001, "a worse run never lowers the record")
        XCTAssertTrue(p.isCleared(.scream, 0, 0), "a cleared segment stays cleared")
    }

    func testFinishingAnActOpensTheNextAct() {
        var p = TinnitusProgress()
        let pass = TinnitusScore(similarity: 0.95, passed: true, stars: 2)
        for i in 0..<TinnitusCatalog.segmentsPerAct {
            XCTAssertTrue(p.isUnlocked(.ring, 0, i))
            p.record(.ring, 0, i, score: pass)
        }
        XCTAssertTrue(p.actCleared(.ring, 0))
        XCTAssertTrue(p.isUnlocked(.ring, 1, 0))
        XCTAssertFalse(p.isUnlocked(.ring, 1, 1))
        XCTAssertFalse(p.actCleared(.ring, 1))
        XCTAssertEqual(p.totalCleared(.ring), 10)
        XCTAssertFalse(p.isUnlocked(.murmur, 1, 0), "progress is per difficulty")
    }

    func testStarReadoutReflectsTheStoredBest() {
        var p = TinnitusProgress()
        let threshold = TinnitusDifficulty.ring.passThreshold
        p.record(.ring, 0, 0, score: TinnitusScore(similarity: threshold + 0.001, passed: true, stars: 1))
        XCTAssertEqual(p.stars(.ring, 0, 0), 1)
        p.record(.ring, 0, 0, score: TinnitusScore(similarity: 0.97, passed: true, stars: 2))
        XCTAssertEqual(p.stars(.ring, 0, 0), 2)
        p.record(.ring, 0, 0, score: TinnitusScore(similarity: 0.995, passed: true, stars: 3))
        XCTAssertEqual(p.stars(.ring, 0, 0), 3)
    }

    func testFreeShapingOpensOnlyAfterAllFortyOnMurmur() {
        var p = TinnitusProgress()
        let pass = TinnitusScore(similarity: 0.95, passed: true, stars: 2)
        var count = 0
        for act in 0..<TinnitusCatalog.actCount {
            for seg in 0..<TinnitusCatalog.segmentsPerAct {
                count += 1
                p.record(.murmur, act, seg, score: pass)
                if count < 40 { XCTAssertFalse(p.freeModeUnlocked) }
            }
        }
        XCTAssertTrue(p.freeModeUnlocked)
        XCTAssertFalse(p.saveComposition([]))
        XCTAssertTrue(p.saveComposition([TinnitusParams(), TinnitusParams(pitch: 3)]))
        XCTAssertEqual(p.compositions.count, 1)
        let long = (0..<25).map { _ in TinnitusParams() }
        XCTAssertTrue(p.saveComposition(long))
        XCTAssertEqual(p.compositions[1].count, 10, "a sketch is capped at ten steps")
        for _ in 0..<20 { p.saveComposition([TinnitusParams()]) }
        XCTAssertLessThanOrEqual(p.compositions.count, 12)
    }

    func testCompletingRingDoesNotUnlockFreeMode() {
        var p = TinnitusProgress()
        let pass = TinnitusScore(similarity: 0.95, passed: true, stars: 2)
        for act in 0..<TinnitusCatalog.actCount {
            for seg in 0..<TinnitusCatalog.segmentsPerAct { p.record(.ring, act, seg, score: pass) }
        }
        XCTAssertFalse(p.freeModeUnlocked)
        XCTAssertFalse(p.saveComposition([TinnitusParams()]))
    }

    func testProgressRoundTripsThroughJSON() {
        var p = TinnitusProgress()
        p.record(.ring, 0, 0, score: TinnitusScore(similarity: 0.95, passed: true, stars: 2))
        let data = try? JSONEncoder().encode(p)
        XCTAssertNotNil(data)
        let back = data.flatMap { try? JSONDecoder().decode(TinnitusProgress.self, from: $0) }
        XCTAssertEqual(back, p)
    }

    // MARK: Export

    func testThirtySecondWavSketchHasAValidHeader() {
        let steps = (0..<10).map { TinnitusParams(pitch: $0 % 15, phase: 3, envelope: 5, noise: 2, decay: 6) }
        let samples = TinnitusWav.compositionSamples(steps, grid: grid)
        XCTAssertEqual(samples.count, 22_050 * 30)
        let data = TinnitusWav.compositionFile(steps, grid: grid)
        XCTAssertEqual(data.count, 44 + samples.count * 2)
        XCTAssertEqual(String(data: data.prefix(4), encoding: .ascii), "RIFF")
        XCTAssertEqual(String(data: data.subdata(in: 8..<12), encoding: .ascii), "WAVE")
        XCTAssertEqual(String(data: data.subdata(in: 12..<16), encoding: .ascii), "fmt ")
        XCTAssertEqual(String(data: data.subdata(in: 36..<40), encoding: .ascii), "data")
        XCTAssertGreaterThan(samples.filter { $0 != 0 }.count, 1_000, "the file must carry sound")
        XCTAssertTrue(TinnitusWav.compositionSamples([], grid: grid).isEmpty)
    }

    func testCompositionSamplesStayInsideSixteenBitRange() {
        let steps = [TinnitusParams(pitch: 14, phase: 1, envelope: 3, noise: 0, decay: 0)]
        let samples = TinnitusWav.compositionSamples(steps, grid: grid)
        XCTAssertEqual(samples.count, Int(TinnitusWav.stepDuration * Double(TinnitusWav.exportRate)))
        XCTAssertTrue(samples.allSatisfy { $0 > Int16.min && $0 < Int16.max })
    }
}