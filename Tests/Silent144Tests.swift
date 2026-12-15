import XCTest
@testable import Silent144Core

final class Silent144Tests: XCTestCase {

    func testWaveTableShapesTheCurve() {
        let waves = WaveSpec.table(mapIndex: 0, difficulty: 1.0)
        XCTAssertEqual(waves.count, 20)
        XCTAssertEqual(waves[0].kind, .echo)
        XCTAssertEqual(waves[2].kind, .swarm)
        XCTAssertEqual(waves[4].kind, .signal)
        XCTAssertEqual(waves[9].kind, .husk)
        XCTAssertEqual(waves[19].kind, .husk)
        XCTAssertGreaterThan(waves[19].health, waves[0].health * 12)
        XCTAssertGreaterThan(waves[19].count, waves[0].count)
        for wave in waves {
            XCTAssertGreaterThanOrEqual(wave.interval, 0.32)
            XCTAssertGreaterThan(wave.count, 0)
        }
    }

    func testLaterMapsAreHarder() {
        let first = WaveSpec.table(mapIndex: 0, difficulty: 1.0)
        let last = WaveSpec.table(mapIndex: 11, difficulty: 1.0)
        XCTAssertGreaterThan(last[0].health, first[0].health * 2)
    }

    func testTwelveMapsWithNinePadsEach() {
        let maps = SilenceMaps.all()
        XCTAssertEqual(maps.count, 12)
        for map in maps {
            XCTAssertEqual(map.pads.count, 9)
            XCTAssertGreaterThan(map.path.length, 1.0)
            for pad in map.pads {
                XCTAssertTrue(pad.x >= 0 && pad.x <= 1)
                XCTAssertTrue(pad.y >= 0 && pad.y <= 1)
            }
        }
        XCTAssertNotEqual(maps[0].path.points.first, maps[4].path.points.first)
        // Mirroring a route whose ends sit on y = 0.5 keeps both ends, so the
        // route body is what must differ.
        XCTAssertNotEqual(maps[0].path.points[3], maps[8].path.points[3])
        XCTAssertNotEqual(maps[0].pads, maps[8].pads)
    }

    func testPathLookupWalksTheWholeRoute() {
        let map = SilenceMaps.all()[0]
        let start = map.path.point(at: 0)
        let middle = map.path.point(at: map.path.length * 0.5)
        let end = map.path.point(at: map.path.length)
        XCTAssertEqual(Double(start.x), 0, accuracy: 0.001)
        XCTAssertEqual(Double(end.x), 1, accuracy: 0.001)
        XCTAssertGreaterThan(abs(Double(middle.x) - 0.5), 0.0)
    }

    func testBuildingSpendsSilenceAndClaimsThePad() {
        let battle = Battle(map: SilenceMaps.all()[0], difficulty: .signal)
        XCTAssertEqual(battle.silence, 90, accuracy: 0.0001)
        XCTAssertTrue(battle.placeTower(atPad: 0, kind: .sonar))
        XCTAssertEqual(battle.silence, 30, accuracy: 0.0001)
        XCTAssertFalse(battle.placeTower(atPad: 0, kind: .sonar), "one tower per pad")
        XCTAssertFalse(battle.placeTower(atPad: 1, kind: .sonar), "cannot afford it")
        XCTAssertTrue(battle.placeTower(atPad: 1, kind: .sonar) == false)
        XCTAssertEqual(battle.towers.count, 1)
        XCTAssertEqual(battle.upgradeTower(id: battle.towers[0].id), false, "no funds to upgrade")
    }

    func testUpgradeLadderCapsAtThree() {
        var tower = Tower(id: 1, padIndex: 0, kind: .sonar, level: 1)
        let base = tower.damage
        tower.level = 2
        XCTAssertEqual(tower.damage, base * 1.7, accuracy: 0.001)
        tower.level = 3
        XCTAssertEqual(tower.damage, base * 1.7 * 1.7, accuracy: 0.001)
        XCTAssertTrue(tower.isMaxed)
        XCTAssertEqual(tower.upgradeCost, (45 * 1.6 * 1.6).rounded(), accuracy: 0.001)
    }

    func testArmourTakesTheEdgeOffFastTowers() {
        let map = SilenceMaps.all()[0]
        let battle = Battle(map: map, difficulty: .signal)
        XCTAssertTrue(battle.placeTower(atPad: 4, kind: .sonar))
        let centre = map.path.length * 0.5
        battle.spawnEnemy(kind: .husk, health: 1000, at: centre)
        battle.tick(0.05)
        guard let husk = battle.enemies.first else { return XCTFail("husk should still be alive") }
        // 7 damage minus 4 armour, but never below a quarter of the raw hit.
        XCTAssertEqual(husk.health, 1000 - max(7 - 4, 7 * 0.25), accuracy: 0.001)
        XCTAssertEqual(battle.shots.count, 1)
    }

    func testResonatorOutrangesSonar() {
        XCTAssertGreaterThan(TowerKind.resonator.range, TowerKind.sonar.range * 1.5)
        XCTAssertGreaterThan(TowerKind.resonator.damagePerShot, TowerKind.sonar.damagePerShot * 5)
        XCTAssertGreaterThan(TowerKind.damper.splash, 0)
    }

    func testLeaksCostIntegrity() {
        let map = SilenceMaps.all()[0]
        let battle = Battle(map: map, difficulty: .signal)
        XCTAssertEqual(battle.integrity, 12, accuracy: 0.0001)
        battle.spawnEnemy(kind: .husk, health: 100, at: map.path.length - 0.0005)
        battle.tick(0.1)
        XCTAssertEqual(battle.integrity, 12 - 3, accuracy: 0.0001)
        XCTAssertTrue(battle.enemies.isEmpty)
    }

    func testSilenceFreezesAndCoolsDown() {
        let battle = Battle(map: SilenceMaps.all()[0], difficulty: .signal)
        XCTAssertFalse(battle.triggerSilence(), "cannot freeze before a wave starts")
        XCTAssertTrue(battle.startWave())
        XCTAssertTrue(battle.triggerSilence())
        XCTAssertFalse(battle.triggerSilence(), "one freeze per cooldown")
        XCTAssertGreaterThan(battle.abilityCooldown, 0)

        battle.tick(0.2)
        let before = Dictionary(uniqueKeysWithValues: battle.enemies.map { ($0.id, $0.distance) })
        battle.tick(0.4)
        for enemy in battle.enemies {
            if let frozen = before[enemy.id] {
                XCTAssertEqual(enemy.distance, frozen, accuracy: 0.0001, "nothing moves while frozen")
            }
        }
    }

    func testUndefendedRunEndsInALoss() {
        let battle = Battle(map: SilenceMaps.all()[0], difficulty: .signal)
        var guardrail = 0
        while battle.phase != .lost && guardrail < 4000 {
            if battle.canStartWave { battle.startWave() }
            battle.tick(0.1)
            guardrail += 1
        }
        XCTAssertEqual(battle.phase, .lost)
        XCTAssertLessThanOrEqual(battle.integrity, 0.0001)
        XCTAssertLessThan(battle.wavesStarted, 6, "twelve leaks should not take all twenty waves")
    }

    func testDifficultyScalesBothSides() {
        XCTAssertEqual(Difficulty.signal.multiplier, 1.0, accuracy: 0.0001)
        XCTAssertGreaterThan(Difficulty.silence.multiplier, Difficulty.staticNoise.multiplier)
        XCTAssertLessThan(Difficulty.silence.integrity, Difficulty.signal.integrity)

        let easy = Battle(map: SilenceMaps.all()[0], difficulty: .signal)
        let hard = Battle(map: SilenceMaps.all()[0], difficulty: .silence)
        XCTAssertEqual(hard.integrity, 8, accuracy: 0.0001)
        XCTAssertGreaterThan(hard.waves[0].health, easy.waves[0].health * 2)
    }

    func testProgressLadderUnlocksTheNextMapOnly() {
        var progress = Silent144Progress()
        XCTAssertEqual(progress.unlockedMaps, 1)

        progress.record(mapID: 0, wavesReached: 9, cleared: false, mapCount: 12)
        XCTAssertEqual(progress.unlockedMaps, 1)
        XCTAssertEqual(progress.bestWave[0], 9)

        progress.record(mapID: 0, wavesReached: 20, cleared: true, mapCount: 12)
        XCTAssertEqual(progress.unlockedMaps, 2)
        XCTAssertTrue(progress.cleared.contains(0))

        progress.record(mapID: 0, wavesReached: 4, cleared: false, mapCount: 12)
        XCTAssertEqual(progress.bestWave[0], 20, "a worse run never lowers the record")

        var last = Silent144Progress()
        last.record(mapID: 11, wavesReached: 20, cleared: true, mapCount: 12)
        XCTAssertEqual(last.unlockedMaps, 12, "the twelfth clear must not unlock a thirteenth")
    }
}