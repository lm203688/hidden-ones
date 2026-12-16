import XCTest
@testable import MemorySeaCore

final class MemorySeaTests: XCTestCase {

    // MARK: Helpers

    private func makeCells(_ entries: [(Int, Int?)]) -> [Int?] {
        var cells = [Int?](repeating: nil, count: MemoryCatalog.cellCount)
        for (index, value) in entries where index >= 0 && index < cells.count {
            cells[index] = value
        }
        return cells
    }

    private func state(completed: Int = 0, cells: [Int?]? = nil) -> MemorySeaState {
        MemorySeaState(cells: cells ?? makeCells([]),
                       completedOrders: Array(0..<completed),
                       unlockedNarratives: Array(0..<(completed / 3)),
                       totalMerges: completed,
                       totalDraws: completed,
                       totalDelivered: completed)
    }

    // MARK: Catalog

    func testSixtyFragmentChainIsUniqueAndOrdered() {
        XCTAssertEqual(MemoryCatalog.fragments.count, 60)
        XCTAssertEqual(MemoryCatalog.fragmentCount, 60)
        XCTAssertEqual(Set(MemoryCatalog.fragments.map { $0.name }).count, 60)
        XCTAssertEqual(Set(MemoryCatalog.fragments.map { $0.code }).count, 60)
        for (i, spec) in MemoryCatalog.fragments.enumerated() {
            XCTAssertEqual(spec.tier, i)
            XCTAssertEqual(spec.code, String(format: "F-%02d", i))
            XCTAssertFalse(spec.name.isEmpty)
            XCTAssertFalse(spec.note.isEmpty)
            XCTAssertGreaterThanOrEqual(spec.depth, 0)
            XCTAssertLessThanOrEqual(spec.depth, 1)
        }
    }

    func testFragmentClampAndDepth() {
        XCTAssertEqual(MemoryCatalog.fragment(-4).tier, 0)
        XCTAssertEqual(MemoryCatalog.fragment(999).tier, 59)
        XCTAssertEqual(MemoryCatalog.fragment(0).depth, 0, accuracy: 0.0001)
        XCTAssertEqual(MemoryCatalog.fragment(59).depth, 1, accuracy: 0.0001)
    }

    func testSpawnTierRisesByChapterAndClamps() {
        XCTAssertEqual(MemoryCatalog.spawnTier(forChapter: 0), 0)
        XCTAssertEqual(MemoryCatalog.spawnTier(forChapter: 1), 4)
        XCTAssertEqual(MemoryCatalog.spawnTier(forChapter: 2), 8)
        XCTAssertEqual(MemoryCatalog.spawnTier(forChapter: 3), 12)
        XCTAssertEqual(MemoryCatalog.spawnTier(forChapter: 4), 16)
        XCTAssertEqual(MemoryCatalog.spawnTier(forChapter: 99), 16)
        XCTAssertEqual(MemoryCatalog.spawnTier(forChapter: -3), 0)
    }

    func testFiveChaptersEachHaveEightNarratives() {
        XCTAssertEqual(MemoryCatalog.chapters.count, 5)
        XCTAssertEqual(MemoryCatalog.narratives.count, 40)
        for chapter in 0..<5 {
            XCTAssertEqual(MemoryCatalog.narratives.filter { $0.chapter == chapter }.count, 8)
            XCTAssertFalse(MemoryCatalog.chapter(chapter).title.isEmpty)
            XCTAssertFalse(MemoryCatalog.chapter(chapter).prompt.isEmpty)
        }
        XCTAssertEqual(MemoryCatalog.chapter(99).id, 4)
        XCTAssertEqual(MemoryCatalog.chapter(-5).id, 0)
    }

    func testOneHundredTwentySequentialOrders() {
        XCTAssertEqual(MemoryCatalog.orders.count, 120)
        XCTAssertEqual(MemoryCatalog.orders.map { $0.id }, Array(0..<120))
        for chapter in 0..<5 {
            let orders = MemoryCatalog.orders.filter { $0.chapter == chapter }
            XCTAssertEqual(orders.count, 24)
            XCTAssertEqual(orders.map { $0.position }, Array(0..<24))
        }
    }

    func testEveryOrderHasValidRequirements() {
        for order in MemoryCatalog.orders {
            XCTAssertFalse(order.requirements.isEmpty, "order \(order.id)")
            XCTAssertLessThanOrEqual(order.requirements.count, 2, "order \(order.id)")
            XCTAssertGreaterThan(order.reward, 0)
            XCTAssertFalse(order.client.isEmpty)
            XCTAssertFalse(order.title.isEmpty)
            let tiers = order.requirements.map { $0.tier }
            XCTAssertEqual(Set(tiers).count, tiers.count, "no duplicate tiers in order \(order.id)")
            for req in order.requirements {
                XCTAssertGreaterThanOrEqual(req.tier, 0)
                XCTAssertLessThan(req.tier, 60)
                XCTAssertGreaterThanOrEqual(req.count, 1)
                XCTAssertLessThanOrEqual(req.count, 2)
            }
        }
    }

    func testOrdersUseTwoRequirementVariants() {
        let multi = MemoryCatalog.orders.filter { $0.requirements.count == 2 }
        let double = MemoryCatalog.orders.filter { order in order.requirements.contains { $0.count == 2 } }
        XCTAssertFalse(multi.isEmpty)
        XCTAssertFalse(double.isEmpty)
    }

    func testNarrativeMappingIsOnePerThreeOrders() {
        for order in MemoryCatalog.orders {
            XCTAssertEqual(order.narrativeID, order.id / 3)
            XCTAssertNotNil(MemoryCatalog.narrative(order.narrativeID))
        }
        let ids = Set(MemoryCatalog.orders.map { $0.narrativeID })
        XCTAssertEqual(ids, Set(0..<40))
    }

    // MARK: Board rules

    func testFreshBoardHasThirtyCellsAndLegalMoves() {
        let s = MemorySeaState.fresh()
        XCTAssertEqual(s.cells.count, 30)
        XCTAssertEqual(s.emptyCellCount, 20)
        XCTAssertEqual(s.completedCount, 0)
        XCTAssertTrue(s.hasAnyMerge)
        XCTAssertFalse(s.isStuck)
        XCTAssertEqual(s.currentOrder?.id, 0)
        XCTAssertEqual(s.unlockedChapterCount, 1)
    }

    func testTideDrawFillsFirstEmptyCellForFree() {
        var s = MemorySeaState.fresh()
        let before = s.emptyCellCount
        let index = s.tideDraw()
        XCTAssertEqual(index, 10)
        XCTAssertEqual(s.cells[10], 0)
        XCTAssertEqual(s.emptyCellCount, before - 1)
        XCTAssertEqual(s.totalDraws, 1)
        XCTAssertEqual(s.totalMerges, 0)
    }

    func testTideDrawUsesChapterBaseTier() {
        var s = state(completed: 48, cells: makeCells([]))
        s.tideDraw()
        XCTAssertEqual(s.cells[0], 8)
    }

    func testTideDrawOnFullBoardReturnsNil() {
        let full = Array(repeating: Int?.some(0), count: 30)
        var s = state(cells: full)
        XCTAssertNil(s.tideDraw())
        XCTAssertEqual(s.totalDraws, 0)
    }

    func testMergeEqualTiersProducesNextTier() {
        var s = state(cells: makeCells([(0, 2), (5, 2)]))
        XCTAssertTrue(s.canMerge(0, 5))
        let result = s.merge(0, 5)
        XCTAssertEqual(result, 3)
        XCTAssertNil(s.cells[0])
        XCTAssertEqual(s.cells[5], 3)
        XCTAssertEqual(s.totalMerges, 1)
    }

    func testMergeRejectsDifferentTiers() {
        var s = state(cells: makeCells([(0, 1), (1, 2)]))
        XCTAssertFalse(s.canMerge(0, 1))
        XCTAssertNil(s.merge(0, 1))
        XCTAssertEqual(s.cells[0], 1)
        XCTAssertEqual(s.cells[1], 2)
    }

    func testMergeRejectsSameCellAndOutOfRange() {
        var s = state(cells: makeCells([(0, 4)]))
        XCTAssertFalse(s.canMerge(0, 0))
        XCTAssertNil(s.merge(0, 0))
        XCTAssertFalse(s.canMerge(-1, 0))
        XCTAssertFalse(s.canMerge(0, 30))
        XCTAssertEqual(s.totalMerges, 0)
    }

    func testTopTierCannotMergeFurther() {
        var s = state(cells: makeCells([(0, 59), (1, 59)]))
        XCTAssertFalse(s.canMerge(0, 1))
        XCTAssertNil(s.merge(0, 1))
        XCTAssertEqual(s.cells[0], 59)
        XCTAssertEqual(s.cells[1], 59)
    }

    func testReleaseRemovesFragmentAndRejectsEmpty() {
        var s = state(cells: makeCells([(4, 7)]))
        XCTAssertTrue(s.release(at: 4))
        XCTAssertNil(s.cells[4])
        XCTAssertFalse(s.release(at: 4))
        XCTAssertFalse(s.release(at: 99))
    }

    func testRepeatedMergesReachHigherTier() {
        var s = MemorySeaState()
        s.cells[0] = 0
        s.cells[1] = 0
        s.cells[2] = 0
        s.cells[3] = 0
        XCTAssertEqual(s.merge(0, 1), 1)
        XCTAssertEqual(s.merge(2, 3), 1)
        XCTAssertEqual(s.merge(1, 3), 2)
        XCTAssertEqual(s.cells[3], 2)
        XCTAssertEqual(s.totalMerges, 3)
    }

    func testStuckDetectionAndReleaseEscape() {
        // Full board with only distinct tiers 1…30: no pair, and the current
        // order needs tier 0, so there is no deliverable and no merge.
        let full = (1...30).map { Int?.some($0) }
        var s = state(cells: full)
        XCTAssertTrue(s.isStuck)
        XCTAssertFalse(s.hasAnyMerge)
        XCTAssertTrue(s.release(at: 17))
        XCTAssertFalse(s.isStuck)
        XCTAssertNotNil(s.tideDraw())
        XCTAssertEqual(s.totalDraws, 1)
    }

    func testFullBoardWithDeliverableIsNotStuck() {
        // Order 0 needs one tier-0 fragment. Fill 30 distinct tiers including 0:
        // no pair exists, but the deliverable order is still a legal move.
        let cells = (0..<30).map { Int?.some($0) }
        let s = state(cells: cells)
        XCTAssertFalse(s.hasAnyMerge)
        XCTAssertFalse(s.isStuck, "a deliverable order is still a legal move")
    }

    func testHighestTierAndCounts() {
        let s = state(cells: makeCells([(0, 3), (1, 3), (2, 8), (3, nil)]))
        XCTAssertEqual(s.highestTier, 8)
        XCTAssertEqual(s.haveCount(tier: 3), 2)
        XCTAssertEqual(s.haveCount(tier: 9), 0)
        XCTAssertEqual(s.fragmentTiersOnBoard.count, 3)
    }

    // MARK: Orders & narratives

    func testCannotDeliverWithoutFragments() {
        var s = MemorySeaState.fresh()
        let order = MemoryCatalog.orders[0]
        // Fresh board starts with tier 0 x4 so order 0 is immediately deliverable.
        XCTAssertTrue(s.canDeliver(order))
        s.cells = makeCells([(0, 1), (1, 2)])
        XCTAssertFalse(s.canDeliver(order))
        XCTAssertNil(s.deliver(order))
        XCTAssertEqual(s.completedCount, 0)
    }

    func testDeliverConsumesFragmentsAndAdvancesOrder() {
        var s = state(cells: makeCells([(0, 0), (1, 0), (2, 1)]))
        let order = MemoryCatalog.orders[0]
        let delivery = s.deliver(order)
        XCTAssertNotNil(delivery)
        XCTAssertEqual(delivery?.orderID, 0)
        XCTAssertEqual(delivery?.reward, order.reward)
        XCTAssertEqual(delivery?.narrativeID, nil)
        XCTAssertEqual(s.completedCount, 1)
        XCTAssertEqual(s.haveCount(tier: 0), 1, "exactly one tier-0 fragment consumed")
        XCTAssertEqual(s.currentOrder?.id, 1)
        XCTAssertEqual(s.totalDelivered, 1)
    }

    func testDeliverSequentialMultiRequirementOrder() {
        var s = state(completed: 3, cells: makeCells([(0, 3), (1, 0), (2, 0)]))
        let order = MemoryCatalog.orders[3]
        XCTAssertEqual(order.requirements.count, 2)
        XCTAssertTrue(s.canDeliver(order))
        let delivery = s.deliver(order)
        XCTAssertEqual(delivery?.orderID, 3)
        XCTAssertEqual(s.completedCount, 4)
        XCTAssertNil(s.cells[0])
        XCTAssertNil(s.cells[1])
        XCTAssertEqual(s.cells[2], 0, "extra matching fragment is left alone")
    }

    func testCannotDeliverWrongOrderOutOfSequence() {
        var s = state(cells: makeCells([(0, 0), (1, 0)]))
        let late = MemoryCatalog.orders[50]
        XCTAssertFalse(s.canDeliver(late))
        XCTAssertNil(s.deliver(late))
        XCTAssertEqual(s.completedCount, 0)
    }

    func testNarrativeUnlocksOnEveryThirdOrder() {
        var s = MemorySeaState.fresh()
        XCTAssertEqual(s.unlockedNarrativeCount, 0)
        XCTAssertEqual(s.grantAndDeliverCurrent()?.narrativeID, nil)
        XCTAssertEqual(s.grantAndDeliverCurrent()?.narrativeID, nil)
        let third = s.grantAndDeliverCurrent()
        XCTAssertEqual(third?.narrativeID, 0)
        XCTAssertEqual(s.unlockedNarratives, [0])
        XCTAssertEqual(s.unlockedNarrativeCount, 1)
        _ = s.grantAndDeliverCurrent()
        _ = s.grantAndDeliverCurrent()
        XCTAssertEqual(s.grantAndDeliverCurrent()?.narrativeID, 1)
    }

    func testNarrativeTriggerIsDecoupledFromBoardShape() {
        var a = MemorySeaState.fresh()
        var b = MemorySeaState.fresh()
        b.cells = makeCells([(0, 0), (1, 0), (2, 0)])
        _ = a.grantAndDeliverCurrent()
        _ = b.grantAndDeliverCurrent()
        _ = a.grantAndDeliverCurrent()
        _ = b.grantAndDeliverCurrent()
        let da = a.grantAndDeliverCurrent()
        let db = b.grantAndDeliverCurrent()
        XCTAssertEqual(da?.narrativeID, 0)
        XCTAssertEqual(db?.narrativeID, 0)
    }

    func testChapterCompletionReportedAtEveryTwentyFourOrders() {
        var s = MemorySeaState.fresh()
        for _ in 0..<23 { XCTAssertNotNil(s.grantAndDeliverCurrent()) }
        let last = s.grantAndDeliverCurrent()
        XCTAssertEqual(last?.chapterCompleted, true)
        XCTAssertEqual(last?.unlockedChapter, 1)
        XCTAssertEqual(s.completedCount, 24)
        XCTAssertEqual(s.currentOrder?.id, 24)
        XCTAssertEqual(s.currentOrder?.chapter, 1)
        XCTAssertEqual(s.unlockedChapterCount, 2)
    }

    func testFullPlaythroughUnlocksAllNarrativesAndFinishes() {
        var s = MemorySeaState.fresh()
        var deliveryCount = 0
        var narrativeIDs: [Int] = []
        while let delivery = s.grantAndDeliverCurrent() {
            deliveryCount += 1
            if let nid = delivery.narrativeID { narrativeIDs.append(nid) }
            XCTAssertLessThanOrEqual(deliveryCount, 120)
        }
        XCTAssertEqual(deliveryCount, 120)
        XCTAssertEqual(s.completedCount, 120)
        XCTAssertNil(s.currentOrder)
        XCTAssertNil(s.currentOrderIndex)
        XCTAssertEqual(s.unlockedNarratives, Array(0..<40))
        XCTAssertEqual(narrativeIDs, Array(0..<40))
        XCTAssertEqual(s.unlockedChapterCount, 5)
        XCTAssertEqual(s.totalDelivered, 120)
    }

    func testChapterProgressHelpers() {
        let s = state(completed: 30)
        XCTAssertEqual(s.completedOrders(inChapter: 0), 24)
        XCTAssertEqual(s.completedOrders(inChapter: 1), 6)
        XCTAssertEqual(s.completedOrders(inChapter: 2), 0)
        XCTAssertEqual(s.chapterCompletedOrders, 6)
        XCTAssertEqual(s.currentChapter, 1)
    }

    // MARK: Persistence & determinism

    func testCodableRoundTripPreservesBoardAndProgress() throws {
        var s = MemorySeaState.fresh()
        _ = s.grantAndDeliverCurrent()
        _ = s.grantAndDeliverCurrent()
        _ = s.grantAndDeliverCurrent()
        _ = s.merge(0, 1)
        let data = try JSONEncoder().encode(s)
        let decoded = try JSONDecoder().decode(MemorySeaState.self, from: data)
        XCTAssertEqual(decoded, s)
    }

    func testNormalizePadsClampsAndSorts() {
        var s = MemorySeaState(cells: [99, -3], completedOrders: [2, 0, 2], unlockedNarratives: [1, 0, 1])
        s.normalize()
        XCTAssertEqual(s.cells.count, 30)
        XCTAssertEqual(s.cells[0], 59)
        XCTAssertEqual(s.cells[1], 0)
        XCTAssertNil(s.cells[2])
        XCTAssertEqual(s.completedOrders, [0, 2])
        XCTAssertEqual(s.unlockedNarratives, [0, 1])
    }

    func testRNGIsDeterministicAndBounded() {
        var a = MemoryRNG(seed: 42)
        var b = MemoryRNG(seed: 42)
        for _ in 0..<20 {
            XCTAssertEqual(a.next(), b.next())
        }
        var c = MemoryRNG(seed: 7)
        for _ in 0..<50 {
            let v = c.int(5)
            XCTAssertTrue((0..<5).contains(v))
        }
        XCTAssertEqual(c.int(0), 0)
    }

    func testMultiOrderSequenceHasNoDeadEnds() {
        var s = MemorySeaState.fresh()
        for _ in 0..<240 {
            if s.emptyCellCount == 0 && !s.hasAnyMerge {
                // Release always reopens the board if a client order is not ready.
                if let first = s.cells.firstIndex(where: { $0 != nil }) {
                    XCTAssertTrue(s.release(at: first))
                }
            }
            if s.emptyCellCount > 0 {
                XCTAssertNotNil(s.tideDraw())
            } else if s.hasAnyMerge {
                var idx = 0
                while idx < 29 && !s.canMerge(idx, idx + 1) { idx += 1 }
                if s.canMerge(idx, idx + 1) { XCTAssertNotNil(s.merge(idx, idx + 1)) }
            }
            if let order = s.currentOrder, s.canDeliver(order) {
                XCTAssertNotNil(s.deliver(order))
            }
        }
        XCTAssertGreaterThan(s.completedCount, 0)
    }
}