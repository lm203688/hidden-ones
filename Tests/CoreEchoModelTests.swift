import XCTest
import CoreEchoCore

final class CoreEchoModelTests: XCTestCase {

    private func freshModel() -> CoreEchoModel {
        CoreEchoModel(loadFromDisk: false)
    }

    func testDrillingAdvancesDepthAndBuildsHeat() {
        let model = freshModel()
        model.setDrilling(true)
        for _ in 0..<30 { model.tick(1.0 / 30.0) }
        XCTAssertGreaterThan(model.state.depth, 0.5)
        XCTAssertGreaterThan(model.state.heat, 0)
        XCTAssertGreaterThan(model.state.resonance, 0)
    }

    func testHeatForcesTheBitOffAtOne() {
        let model = CoreEchoModel(state: {
            var s = CoreEchoState()
            s.bitLevel = 6
            return s
        }())
        model.setDrilling(true)
        for _ in 0..<600 { model.tick(0.1) }
        XCTAssertLessThan(model.state.heat, 1.0001)
        XCTAssertFalse(model.drilling, "the drill must release itself when the rig glows")
    }

    func testVentClearsHeat() {
        let model = freshModel()
        model.setDrilling(true)
        for _ in 0..<60 { model.tick(0.05) }
        XCTAssertGreaterThan(model.state.heat, 0)
        model.vent()
        XCTAssertEqual(model.state.heat, 0, accuracy: 0.0001)
        XCTAssertFalse(model.drilling)
    }

    func testCostCurveRisesGeometrically() {
        let model = CoreEchoModel(state: {
            var s = CoreEchoState()
            s.bitLevel = 5
            return s
        }())
        let first = CoreEchoTrack.bit.baseCost
        let atFive = model.cost(for: .bit)
        XCTAssertGreaterThan(atFive, first)
        XCTAssertEqual(atFive, (first * pow(CoreEchoTrack.bit.growth, 5)).rounded(), accuracy: 0.001)
    }

    func testBuyingRequiresResonanceAndRaisesRate() {
        let model = freshModel()
        XCTAssertFalse(model.buy(.bit), "cannot buy with an empty tank")

        var rich = CoreEchoState()
        rich.resonance = 10_000
        let funded = CoreEchoModel(state: rich)
        let before = funded.drillRate
        XCTAssertTrue(funded.buy(.bit))
        XCTAssertGreaterThan(funded.drillRate, before)
        XCTAssertLessThan(funded.state.resonance, 10_000)
    }

    func testNodesOpenExactlyAtTheirSpacing() {
        var s = CoreEchoState()
        s.rigLevel = 1
        let model = CoreEchoModel(state: s)
        let spacing = CoreEchoConfig.nodeSpacing

        // Stop just short of the first node.
        model.tick(0)
        while model.state.depth < spacing - 1 { model.tick(0.25) }
        XCTAssertEqual(model.state.claimedNodes, 0)
        while model.state.depth < spacing + 1 { model.tick(0.25) }
        XCTAssertEqual(model.state.claimedNodes, 1)
    }

    func testDepthStopsAtTheCore() {
        var s = CoreEchoState()
        s.depth = CoreEchoConfig.totalDepth - 1
        s.rigLevel = 3
        let model = CoreEchoModel(state: s)
        for _ in 0..<400 { model.tick(0.25) }
        XCTAssertEqual(model.state.depth, CoreEchoConfig.totalDepth, accuracy: 0.0001)
        XCTAssertTrue(model.isComplete)
        XCTAssertEqual(model.state.claimedNodes, CoreEchoConfig.nodeCount)
    }

    func testRecalibrateResetsRunAndKeepsInsight() {
        var s = CoreEchoState()
        s.depth = CoreEchoConfig.totalDepth
        s.claimedNodes = CoreEchoConfig.nodeCount
        s.echoLevel = 3
        let model = CoreEchoModel(state: s)

        XCTAssertTrue(model.recalibrate())
        XCTAssertEqual(model.state.depth, 0, accuracy: 0.0001)
        XCTAssertEqual(model.state.echoLevel, 0)
        XCTAssertEqual(model.state.insight, 1)
        XCTAssertEqual(model.state.runs, 2)
        XCTAssertGreaterThan(model.insightMultiplier, 1)
    }

    func testRecalibrateRefusesBeforeTheCore() {
        let model = freshModel()
        XCTAssertFalse(model.recalibrate())
        XCTAssertEqual(model.state.runs, 1)
    }

    func testBandMappingCoversTheFullShaft() {
        XCTAssertEqual(CoreEchoConfig.bandIndex(for: 0), 0)
        XCTAssertEqual(CoreEchoConfig.bandIndex(for: CoreEchoConfig.totalDepth), 11)
        XCTAssertEqual(CoreEchoConfig.bandNames.count, CoreEchoConfig.bandCount)
    }
}