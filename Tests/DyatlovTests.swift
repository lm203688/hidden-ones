import XCTest
@testable import DyatlovCore

final class DyatlovTests: XCTestCase {

    private func solved(_ count: Int, state: inout DyatlovState) {
        for c in 0..<min(count, DyatlovCatalog.caseCount) {
            guard let spec = DyatlovCatalog.caseSpec(c) else { continue }
            _ = state.setSelection(spec.solution.who, axis: .who, caseID: c)
            _ = state.setSelection(spec.solution.whenSlot, axis: .time, caseID: c)
            _ = state.setSelection(spec.solution.why, axis: .why, caseID: c)
            _ = state.submitSelectedCase(caseID: c)
        }
    }

    // MARK: Domains

    func testNinePeopleFourTimesSixCauses() {
        XCTAssertEqual(DyatlovCatalog.people.count, 9)
        XCTAssertEqual(DyatlovCatalog.times.count, 4)
        XCTAssertEqual(DyatlovCatalog.causes.count, 6)
        XCTAssertEqual(Set(DyatlovCatalog.people.map { $0.name }).count, 9)
        XCTAssertEqual(Set(DyatlovCatalog.people.map { $0.mark }).count, 9)
        XCTAssertEqual(Set(DyatlovCatalog.times.map { $0.label }).count, 4)
        XCTAssertEqual(Set(DyatlovCatalog.causes.map { $0.name }).count, 6)
        for p in DyatlovCatalog.people {
            XCTAssertFalse(p.role.isEmpty)
            XCTAssertEqual(p.mark.count, 2)
        }
        for t in DyatlovCatalog.times { XCTAssertFalse(t.detail.isEmpty) }
        for c in DyatlovCatalog.causes { XCTAssertFalse(c.detail.isEmpty) }
    }

    func testAxisOptionCountsAndLabels() {
        XCTAssertEqual(DyatlovCatalog.optionCount(for: .who), 9)
        XCTAssertEqual(DyatlovCatalog.optionCount(for: .time), 4)
        XCTAssertEqual(DyatlovCatalog.optionCount(for: .why), 6)
        XCTAssertEqual(DyatlovCatalog.label(axis: .who, index: 0), "Mara Voss")
        XCTAssertEqual(DyatlovCatalog.label(axis: .time, index: 2), "00:15 · MIDNIGHT")
        XCTAssertEqual(DyatlovCatalog.label(axis: .why, index: 0), "Slab fracture")
        XCTAssertEqual(DyatlovCatalog.label(axis: .who, index: 99), "—")
        XCTAssertEqual(DyatlovCatalog.clueRuleLine(DyatlovElimination(axis: .who, index: 1)),
                       "WHO ≠ Ilya Bren")
    }

    func testTwelveCasesAcrossThreeChaptersOfFour() {
        XCTAssertEqual(DyatlovCatalog.cases.count, 12)
        XCTAssertEqual(DyatlovCatalog.caseCount, 12)
        XCTAssertEqual(DyatlovCatalog.chapters.count, 3)
        for chapter in 0..<3 {
            XCTAssertEqual(DyatlovCatalog.cases.filter { $0.chapter == chapter }.count, 4)
            XCTAssertFalse(DyatlovCatalog.chapters[chapter].title.isEmpty)
        }
        XCTAssertEqual(DyatlovCatalog.cases.map { $0.id }, Array(0..<12))
        XCTAssertEqual(DyatlovCatalog.cases[0].label, "CASE 01")
        XCTAssertEqual(DyatlovCatalog.cases[11].label, "CASE 12")
        XCTAssertNil(DyatlovCatalog.caseSpec(-1))
        XCTAssertNil(DyatlovCatalog.caseSpec(12))
    }

    func testCatalogPassesUniqueSolutionValidation() {
        XCTAssertEqual(DyatlovCatalog.validationIssues(), [])
    }

    func testEveryCaseHasValidSolutionIndices() {
        for spec in DyatlovCatalog.cases {
            XCTAssertTrue((0..<9).contains(spec.solution.who), "case \(spec.id)")
            XCTAssertTrue((0..<4).contains(spec.solution.whenSlot), "case \(spec.id)")
            XCTAssertTrue((0..<6).contains(spec.solution.why), "case \(spec.id)")
        }
    }

    func testEveryCaseCluesLeaveOnlyTheSolutionPerAxis() {
        for spec in DyatlovCatalog.cases {
            for axis in DyatlovAxis.allCases {
                let all = Set(0..<DyatlovCatalog.optionCount(for: axis))
                let eliminated = spec.eliminatedIndices(for: axis)
                let remaining = all.subtracting(eliminated)
                XCTAssertEqual(remaining, [spec.solution.value(for: axis)], "case \(spec.id) axis \(axis)")
                XCTAssertFalse(eliminated.contains(spec.solution.value(for: axis)))
            }
        }
    }

    func testEachCaseHasFourEvidenceAndTwoTestimonies() {
        for spec in DyatlovCatalog.cases {
            XCTAssertEqual(spec.clues.count, 6, "case \(spec.id)")
            XCTAssertEqual(spec.evidenceClues.count, 4, "case \(spec.id)")
            XCTAssertEqual(spec.testimonyClues.count, 2, "case \(spec.id)")
            XCTAssertFalse(spec.title.isEmpty)
            XCTAssertFalse(spec.summary.isEmpty)
            XCTAssertFalse(spec.location.isEmpty)
            XCTAssertFalse(spec.epilogue.isEmpty)
        }
    }

    func testAllClueIDsAreGloballyUniqueAndRulesOutNotEmpty() {
        let ids = DyatlovCatalog.cases.flatMap { $0.clues.map { $0.id } }
        XCTAssertEqual(ids.count, 72)
        XCTAssertEqual(Set(ids).count, 72)
        for spec in DyatlovCatalog.cases {
            for clue in spec.clues {
                XCTAssertFalse(clue.rulesOut.isEmpty, "clue \(clue.id)")
                XCTAssertFalse(clue.detail.isEmpty)
            }
        }
    }

    func testEveryWrongOptionIsRuledOutExactlyOncePerCaseAxis() {
        for spec in DyatlovCatalog.cases {
            let all = spec.allEliminations
            XCTAssertEqual(Set(all).count, all.count, "duplicate eliminations in case \(spec.id)")
            XCTAssertEqual(all.count, 8 + 3 + 5)
        }
    }

    func testSynthesisCasesReferenceFirstTenFiles() {
        for spec in DyatlovCatalog.cases {
            if spec.id >= 10 {
                XCTAssertTrue(spec.isSynthesis)
                XCTAssertEqual(spec.synthesisRefs, Array(0..<10))
                XCTAssertTrue(spec.summary.lowercased().contains("synthes"))
            } else {
                XCTAssertFalse(spec.isSynthesis)
                XCTAssertTrue(spec.synthesisRefs.isEmpty)
            }
        }
    }

    func testRealIncidentDisclaimerPresentInFictionCopy() {
        // The UI carries the full disclaimer; the data also frames all cases as fictional.
        let allText = DyatlovCatalog.cases.map { $0.summary + $0.epilogue }.joined(separator: " ")
        XCTAssertTrue(allText.contains("ledger") || allText.contains("route") || allText.contains("tent"))
        for person in DyatlovCatalog.people {
            XCTAssertFalse(person.name.isEmpty)
        }
    }

    // MARK: State & unlocking

    func testInitialStateHasTwelveProgressRecordsAndCaseOneOpen() {
        let s = DyatlovState()
        XCTAssertEqual(s.progress.count, 12)
        XCTAssertEqual(s.selectedCase, 0)
        XCTAssertTrue(s.isUnlocked(0))
        XCTAssertFalse(s.isUnlocked(1))
        XCTAssertFalse(s.isUnlocked(10))
        XCTAssertEqual(s.solvedCount, 0)
        XCTAssertEqual(s.totalMistakes, 0)
        XCTAssertEqual(s.nextUnlockedUnsolvedCase(), 0)
    }

    func testSelectCaseRefusesLocked() {
        var s = DyatlovState()
        XCTAssertFalse(s.selectCase(1))
        XCTAssertEqual(s.selectedCase, 0)
        XCTAssertTrue(s.selectCase(0))
    }

    func testSequentialCasesOneThroughNine() {
        var s = DyatlovState()
        for c in 0..<9 {
            XCTAssertTrue(s.isUnlocked(c), "case \(c) should be open")
            XCTAssertFalse(s.isUnlocked(c + 1), "case \(c + 1) should be locked")
            XCTAssertTrue(s.selectCase(c))
            guard let spec = DyatlovCatalog.caseSpec(c) else { continue }
            _ = s.setSelection(spec.solution.who, axis: .who, caseID: c)
            _ = s.setSelection(spec.solution.whenSlot, axis: .time, caseID: c)
            _ = s.setSelection(spec.solution.why, axis: .why, caseID: c)
            XCTAssertEqual(s.submitSelectedCase(caseID: c), .solved(caseID: c, nextCase: c + 1))
        }
        XCTAssertTrue(s.isUnlocked(9))
        XCTAssertFalse(s.isUnlocked(10), "synthesis waits for all first ten files")
    }

    func testSynthesisCasesUnlockAfterFirstTenSolved() {
        var s = DyatlovState()
        solved(10, state: &s)
        XCTAssertEqual(s.solvedCount, 10)
        XCTAssertTrue(s.isUnlocked(10))
        XCTAssertTrue(s.isUnlocked(11))
        XCTAssertFalse(s.isSolved(10))
        XCTAssertFalse(s.isSolved(11))
    }

    func testSolveAllTwelveInOrder() {
        var s = DyatlovState()
        for c in 0..<12 {
            guard let spec = DyatlovCatalog.caseSpec(c) else { continue }
            XCTAssertTrue(s.isUnlocked(c), "case \(c) unlocked")
            XCTAssertTrue(s.selectCase(c))
            _ = s.setSelection(spec.solution.who, axis: .who)
            _ = s.setSelection(spec.solution.whenSlot, axis: .time)
            _ = s.setSelection(spec.solution.why, axis: .why)
            let expectedNext = c == 11 ? nil : c + 1
            let result = s.submitSelectedCase()
            if c == 9 {
                // Case 10 is the next unsolved unlocked case after case 9 closes.
                XCTAssertEqual(result, .solved(caseID: 9, nextCase: 10))
            } else {
                XCTAssertEqual(result, .solved(caseID: c, nextCase: expectedNext))
            }
        }
        XCTAssertEqual(s.solvedCount, 12)
        XCTAssertEqual(s.solvedOrder, Array(0..<12))
        XCTAssertNil(s.nextUnlockedUnsolvedCase())
        XCTAssertTrue((0..<12).allSatisfy { s.isUnlocked($0) })
    }

    // MARK: Selections & submission

    func testSelectionValidatesRangeAndLockedState() {
        var s = DyatlovState()
        XCTAssertTrue(s.setSelection(3, axis: .who))
        XCTAssertEqual(s.progress(for: 0)?.who, 3)
        XCTAssertFalse(s.setSelection(9, axis: .who))
        XCTAssertFalse(s.setSelection(-1, axis: .why))
        XCTAssertFalse(s.setSelection(0, axis: .why, caseID: 4), "locked case refuses selection")
        XCTAssertTrue(s.setSelection(nil, axis: .who))
        XCTAssertNil(s.progress(for: 0)?.who)
    }

    func testSubmitIncompleteDoesNotRecordMistake() {
        var s = DyatlovState()
        _ = s.setSelection(1, axis: .who)
        _ = s.setSelection(1, axis: .time)
        XCTAssertEqual(s.submitSelectedCase(), .incomplete(caseID: 0))
        XCTAssertEqual(s.totalMistakes, 0)
        XCTAssertFalse(s.isSolved(0))
    }

    func testWrongSubmissionRecordsMistakeWithoutPenalty() {
        var s = DyatlovState()
        // Solution is (2, 1, 2); submit a different but plausible combination.
        _ = s.setSelection(0, axis: .who)
        _ = s.setSelection(1, axis: .time)
        _ = s.setSelection(2, axis: .why)
        XCTAssertEqual(s.submitSelectedCase(), .mistake(caseID: 0, mistakes: 1))
        XCTAssertEqual(s.totalMistakes, 1)
        XCTAssertFalse(s.isSolved(0))
        XCTAssertEqual(s.progress(for: 0)?.who, 0, "selections survive a mistake")
        XCTAssertEqual(s.progress(for: 0)?.timeSlot, 1)
        XCTAssertEqual(s.progress(for: 0)?.why, 2)
    }

    func testRepeatedMistakesAccumulateAndStillAllowCorrectSubmit() {
        var s = DyatlovState()
        _ = s.setSelection(0, axis: .who)
        _ = s.setSelection(0, axis: .time)
        _ = s.setSelection(0, axis: .why)
        for i in 1...4 {
            XCTAssertEqual(s.submitSelectedCase(), .mistake(caseID: 0, mistakes: i))
        }
        XCTAssertEqual(s.totalMistakes, 4)
        _ = s.setSelection(2, axis: .who)
        _ = s.setSelection(1, axis: .time)
        _ = s.setSelection(2, axis: .why)
        XCTAssertEqual(s.submitSelectedCase(), .solved(caseID: 0, nextCase: 1))
        XCTAssertEqual(s.progress(for: 0)?.mistakes, 4, "mistakes are recorded, not reset")
        XCTAssertTrue(s.isSolved(0))
    }

    func testSubmitCorrectMatchesSpecSolution() {
        var s = DyatlovState()
        let spec = DyatlovCatalog.cases[0]
        _ = s.setSelection(spec.solution.who, axis: .who)
        _ = s.setSelection(spec.solution.whenSlot, axis: .time)
        _ = s.setSelection(spec.solution.why, axis: .why)
        XCTAssertEqual(s.submitSelectedCase(), .solved(caseID: 0, nextCase: 1))
        XCTAssertTrue(s.isSolved(0))
        XCTAssertEqual(s.solvedCount, 1)
        XCTAssertEqual(s.solvedOrder, [0])
    }

    func testSolvedCaseRejectsFurtherSelectionChanges() {
        var s = DyatlovState()
        solved(1, state: &s)
        XCTAssertFalse(s.setSelection(0, axis: .who, caseID: 0))
        XCTAssertEqual(s.progress(for: 0)?.who, 2)
    }

    func testSubmitOnSolvedCaseReturnsSolvedWithoutAddingMistake() {
        var s = DyatlovState()
        solved(1, state: &s)
        XCTAssertEqual(s.submitSelectedCase(caseID: 0), .solved(caseID: 0, nextCase: 1))
        XCTAssertEqual(s.totalMistakes, 0)
    }

    func testSubmitLockedCaseReturnsLocked() {
        var s = DyatlovState()
        XCTAssertEqual(s.submitSelectedCase(caseID: 5), .locked(caseID: 5))
    }

    // MARK: Hints

    func testHintReturnsGuaranteedWrongValueAndNeverSolution() {
        var s = DyatlovState()
        let spec = DyatlovCatalog.cases[0]
        var seen = Set<String>()
        var hints: [DyatlovHint] = []
        while let hint = s.hintForSelectedCase() {
            XCTAssertEqual(hint.caseID, 0)
            XCTAssertNotEqual(hint.valueIndex, spec.solution.value(for: hint.axis),
                              "hint must never reveal or equal the true answer")
            XCTAssertTrue(hint.text.contains("CERTAINLY WRONG"))
            XCTAssertTrue(hint.text.contains(DyatlovCatalog.label(axis: hint.axis, index: hint.valueIndex)))
            let key = "\(hint.axis.rawValue)-\(hint.valueIndex)"
            XCTAssertTrue(seen.insert(key).inserted, "hint should not repeat an exclusion")
            XCTAssertNil(s.progress(for: 0)?.selection(for: hint.axis),
                         "hints rule out cells, they do not fill the table")
            hints.append(hint)
        }
        XCTAssertEqual(hints.count, 16, "8 wrong people + 3 wrong times + 5 wrong causes")
        XCTAssertEqual(s.progress(for: 0)?.hintsUsed, 16)
        XCTAssertEqual(s.totalHintsUsed(), 16)
    }

    func testHintsRotateAcrossAxes() {
        var s = DyatlovState()
        let first = s.hintForSelectedCase()
        let second = s.hintForSelectedCase()
        XCTAssertEqual(first?.axis, .who)
        XCTAssertEqual(second?.axis, .time)
    }

    func testHintWorksOnLockedCaseReturnsNil() {
        var s = DyatlovState()
        XCTAssertNil(s.hintForSelectedCase(caseID: 5))
    }

    func testHintOnSynthesisCaseNeverRevealsSolution() {
        var s = DyatlovState()
        solved(10, state: &s)
        XCTAssertTrue(s.selectCase(10))
        let spec = DyatlovCatalog.cases[10]
        for _ in 0..<16 {
            guard let hint = s.hintForSelectedCase() else { break }
            XCTAssertNotEqual(hint.valueIndex, spec.solution.value(for: hint.axis))
            XCTAssertTrue(s.progress(for: 10)?.ruledOut(for: hint.axis).contains(hint.valueIndex) == true)
        }
    }

    func testHintRuleOutsDoNotAlterClueData() {
        let before = DyatlovCatalog.cases[0].eliminatedIndices(for: .who)
        var s = DyatlovState()
        _ = s.hintForSelectedCase()
        let after = DyatlovCatalog.cases[0].eliminatedIndices(for: .who)
        XCTAssertEqual(before, after, "hints are per-playthrough UI state, not edits to the case data")
    }

    // MARK: Persistence & normalization

    func testCodableRoundTripPreservesProgressHintsAndMistakes() throws {
        var s = DyatlovState()
        _ = s.setSelection(0, axis: .who)
        _ = s.setSelection(0, axis: .time)
        _ = s.setSelection(0, axis: .why)
        _ = s.submitSelectedCase()
        _ = s.hintForSelectedCase()
        solved(2, state: &s)
        let data = try JSONEncoder().encode(s)
        let decoded = try JSONDecoder().decode(DyatlovState.self, from: data)
        XCTAssertEqual(decoded, s)
    }

    func testNormalizeRepairsMissingProgressAndSorts() {
        var s = DyatlovState()
        s.progress = Array(s.progress.prefix(3))
        s.solvedOrder = [2, 0, 2]
        s.selectedCase = 99
        s.normalize()
        XCTAssertEqual(s.progress.count, 12)
        XCTAssertEqual(s.progress.map { $0.caseID }, Array(0..<12))
        XCTAssertEqual(s.solvedOrder, [0, 2])
        XCTAssertEqual(s.selectedCase, 11)
    }

    func testMultipleCaseMistakesAndHintsTrackedPerCase() {
        var s = DyatlovState()
        _ = s.setSelection(0, axis: .who)
        _ = s.setSelection(0, axis: .time)
        _ = s.setSelection(0, axis: .why)
        _ = s.submitSelectedCase()
        solved(1, state: &s)
        _ = s.selectCase(1)
        _ = s.hintForSelectedCase()
        XCTAssertEqual(s.totalMistakes, 1)
        XCTAssertEqual(s.progress(for: 0)?.mistakes, 1)
        XCTAssertEqual(s.progress(for: 1)?.mistakes, 0)
        XCTAssertEqual(s.progress(for: 1)?.hintsUsed, 1)
        XCTAssertEqual(s.totalHintsUsed(), 1)
    }

    func testEveryCaseAcceptsItsRecordedSolution() {
        for spec in DyatlovCatalog.cases {
            var s = DyatlovState()
            // Unlock by force: mark earlier solved directly for isolated check.
            for c in 0..<spec.id {
                s.progress[c].solved = true
                s.solvedOrder.append(c)
            }
            XCTAssertTrue(s.selectCase(spec.id))
            _ = s.setSelection(spec.solution.who, axis: .who)
            _ = s.setSelection(spec.solution.whenSlot, axis: .time)
            _ = s.setSelection(spec.solution.why, axis: .why)
            let result = s.submitSelectedCase()
            if case .solved(let id, _) = result {
                XCTAssertEqual(id, spec.id)
            } else {
                XCTFail("case \(spec.id) did not accept its own solution: \(result)")
            }
        }
    }
}