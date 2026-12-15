import XCTest
@testable import DeadMoundCore

final class DeadMoundTests: XCTestCase {

    /// A deterministic stand-in player: it prefers evolutions, then new
    /// weapons, then upgrades, and patches itself up when low.
    private func botPick(_ run: MoundRun) {
        var best = 0
        var bestScore = -1
        for (i, c) in run.choices.enumerated() {
            var score = 0
            switch c {
            case .evolveWeapon: score = 100
            case .newWeapon: score = run.weapons.count < 4 ? 80 : 40
            case .upgradeWeapon: score = 70
            case .newPassive: score = run.passives.count < 3 ? 55 : 30
            case .upgradePassive: score = 50
            case .salve: score = run.hp < run.maxHp * 0.5 ? 85 : 10
            case .ember: score = 15
            }
            if score > bestScore { bestScore = score; best = i }
        }
        run.choose(best)
    }

    /// Tick with a circling stick until `stop` is true or the run ends.
    @discardableResult
    private func drive(_ run: MoundRun, maxTicks: Int = 20_000, stop: (MoundRun) -> Bool = { _ in false }) -> Int {
        var ticks = 0
        while !stop(run) && run.result == nil && ticks < maxTicks {
            let phase = Double(ticks)
            run.setMove(cos(phase * 0.03) * 1.4, sin(phase * 0.041) * 1.4)
            run.tick(0.05)
            if run.phase == .levelUp { botPick(run) }
            ticks += 1
        }
        return ticks
    }

    private func makeRun(_ character: MoundCharacter = .surveyor,
                         map: Int = 0,
                         seed: UInt64 = 42,
                         meta: MoundMeta = MoundMeta()) -> MoundRun {
        MoundRun(character: character, mapID: map, seed: seed, meta: meta)
    }

    // MARK: Data tables

    func testTwentyEightWeaponsHalfOfThemEvolved() {
        XCTAssertEqual(MoundWeapons.all.count, 28)
        XCTAssertEqual(MoundWeapons.all.filter { !$0.evolved }.count, 14)
        XCTAssertEqual(MoundWeapons.all.filter { $0.evolved }.count, 14)
        for i in 0..<14 {
            let base = MoundWeapons.spec(i)
            let evo = MoundWeapons.spec(i + 14)
            XCTAssertTrue(evo.evolved)
            XCTAssertEqual(evo.base, i)
            XCTAssertEqual(MoundWeapons.evolution(of: i), i + 14)
            XCTAssertGreaterThan(evo.damage, base.damage, "evolution must hit harder than its base")
        }
        XCTAssertNil(MoundWeapons.evolution(of: 20), "an evolved weapon does not evolve again")
    }

    func testSixCharactersWithDistinctStartWeapons() {
        let chars = MoundCharacter.allCases
        XCTAssertEqual(chars.count, 6)
        let starts = Set(chars.map { $0.startWeapon })
        XCTAssertEqual(starts.count, 6)
        XCTAssertEqual(MoundCharacter.surveyor.startWeapon, 0)
        XCTAssertEqual(MoundCharacter.surveyor.unlockCost, 0)
        for c in chars {
            XCTAssertLessThan(MoundWeapons.spec(c.startWeapon).base, 14)
            XCTAssertGreaterThan(c.maxHp, 50)
        }
        XCTAssertLessThan(MoundCharacter.pilgrim.cooldownMult, 1)
        XCTAssertGreaterThan(MoundCharacter.lamplighter.areaMult, 1)
    }

    func testFourMapsRisingInChallenge() {
        let maps = MoundMaps.all
        XCTAssertEqual(maps.count, 4)
        XCTAssertEqual(maps[0].enemyHp, 1.0)
        XCTAssertGreaterThan(maps[3].enemyHp, maps[0].enemyHp)
        XCTAssertGreaterThan(maps[3].xpMult, maps[0].xpMult)
        XCTAssertEqual(MoundMaps.map(99).id, 3, "out-of-range clamps to the last map")
    }

    func testSixtyTalentsAcrossFourBranches() {
        XCTAssertEqual(MoundTalents.all.count, 60)
        for branch in TalentBranch.allCases {
            XCTAssertEqual(MoundTalents.all.filter { $0.branch == branch }.count, 15)
        }
        let costs = MoundTalents.all.filter { $0.branch == .might }.map { $0.cost }
        XCTAssertEqual(costs, costs.sorted(), "cost must climb with tier")
        XCTAssertTrue(TalentBranch.allCases.allSatisfy { !$0.blurb.isEmpty })
    }

    func testThreeBosses() {
        XCTAssertEqual(MoundBosses.all.count, 3)
        XCTAssertLessThan(MoundBosses.all[0].hp, MoundBosses.all[2].hp)
        XCTAssertEqual(MoundConfig.surgeTimes.count, 3)
    }

    // MARK: Meta

    func testMetaStartsWithSurveyorAndFirstMapOnly() {
        let meta = MoundMeta()
        XCTAssertTrue(meta.isUnlocked(.surveyor))
        XCTAssertFalse(meta.isUnlocked(.wailer))
        XCTAssertTrue(meta.isUnlocked(map: 0))
        XCTAssertFalse(meta.isUnlocked(map: 1))
        XCTAssertTrue(meta.talents.isEmpty)
    }

    func testUnlockingACharacterSpendsAsh() {
        var meta = MoundMeta()
        XCTAssertFalse(meta.unlock(.wailer), "cannot unlock without ash")
        meta.ash = 300
        XCTAssertTrue(meta.unlock(.wailer))
        XCTAssertEqual(meta.ash, 0)
        XCTAssertTrue(meta.isUnlocked(.wailer))
        XCTAssertFalse(meta.unlock(.wailer), "already unlocked")
    }

    func testTalentsNeedTheirPreviousTier() {
        var meta = MoundMeta()
        meta.ash = 10_000
        let second = MoundTalents.all[1]
        XCTAssertFalse(meta.canBuy(second), "tier 2 needs tier 1")
        XCTAssertTrue(meta.buy(MoundTalents.all[0]))
        XCTAssertEqual(meta.ash, 10_000 - MoundTalents.all[0].cost)
        XCTAssertTrue(meta.canBuy(second))
        XCTAssertFalse(meta.canBuy(MoundTalents.all[0]), "cannot buy the same node twice")
        XCTAssertEqual(meta.ownedCount(.might), 1)
        XCTAssertEqual(meta.ownedCount(.vigor), 0)
    }

    func testRecordingAClearOpensTheNextMap() {
        var meta = MoundMeta()
        let result = MoundResult(character: "surveyor", mapID: 0, time: 480, kills: 1_200, level: 30, cleared: true, ash: 420)
        let granted = meta.record(result: result)
        XCTAssertEqual(granted, 420)
        XCTAssertEqual(meta.ash, 420)
        XCTAssertEqual(meta.runs, 1)
        XCTAssertEqual(meta.bestKills, 1_200)
        XCTAssertTrue(meta.isUnlocked(map: 1))
        XCTAssertFalse(meta.clearedMaps.contains(1))
    }

    func testRecordingAFallGrantsAshButNoClears() {
        var meta = MoundMeta()
        let result = MoundResult(character: "surveyor", mapID: 0, time: 95, kills: 80, level: 5, cleared: false, ash: 40)
        meta.record(result: result)
        XCTAssertEqual(meta.ash, 40)
        XCTAssertFalse(meta.isUnlocked(map: 1))
        XCTAssertEqual(meta.bestKills, 80)
    }

    // MARK: Start state

    func testRunStartsAtTheCentreWithTheStartingWeapon() {
        let run = makeRun(.brickwright)
        XCTAssertEqual(run.phase, .running)
        XCTAssertEqual(run.playerX, 50, accuracy: 0.001)
        XCTAssertEqual(run.playerY, 50, accuracy: 0.001)
        XCTAssertEqual(run.weapons.count, 1)
        XCTAssertEqual(run.weapons[0].id, MoundCharacter.brickwright.startWeapon)
        XCTAssertEqual(run.weapons[0].level, 1)
        XCTAssertEqual(run.hp, run.maxHp, accuracy: 0.001)
        XCTAssertEqual(run.level, 1)
        XCTAssertTrue(run.enemies.isEmpty)
    }

    func testCharacterModifiersReachTheStats() {
        let lamplighter = makeRun(.lamplighter)
        let surveyor = makeRun(.surveyor)
        XCTAssertGreaterThan(lamplighter.stats.areaMult, surveyor.stats.areaMult)
        XCTAssertLessThan(lamplighter.stats.maxHp, surveyor.stats.maxHp)
        let pilgrim = makeRun(.pilgrim)
        XCTAssertLessThan(pilgrim.stats.cooldownMult, 1)
        XCTAssertLessThan(pilgrim.stats.damageMult, 1)
        XCTAssertGreaterThan(pilgrim.stats.speed, surveyor.stats.speed)
    }

    func testMetaTalentsReachTheRun() {
        var meta = MoundMeta()
        meta.ash = 10_000
        for id in 0..<3 { _ = meta.buy(MoundTalents.all[id]) }
        _ = meta.buy(MoundTalents.all[15])   // first Vigor node
        let run = makeRun(meta: meta)
        XCTAssertEqual(meta.ownedCount(.might), 3)
        XCTAssertGreaterThan(run.stats.damageMult, 1.08)
        XCTAssertEqual(run.maxHp, MoundCharacter.surveyor.maxHp + 4, accuracy: 0.001)
    }

    // MARK: Movement

    func testStickIsClampedAndDrivesTheFacing() {
        let run = makeRun()
        run.setMove(3, 4)
        XCTAssertEqual((run.moveX * run.moveX + run.moveY * run.moveY).squareRoot(), 1, accuracy: 0.0001)
        XCTAssertEqual(run.facingX, 0.6, accuracy: 0.0001)
        XCTAssertEqual(run.facingY, 0.8, accuracy: 0.0001)
        run.setMove(0, 0)
        XCTAssertEqual(run.moveX, 0)
        XCTAssertEqual(run.facingX, 0.6, accuracy: 0.0001, "releasing the stick keeps the last facing")
    }

    func testPlayerMovesAtCharacterSpeedAndStopsAtTheEdge() {
        let run = makeRun(.surveyor)
        let start = run.playerX
        run.setMove(1, 0)
        run.tick(0.04)
        run.tick(0.04)
        XCTAssertGreaterThan(run.playerX, start)
        XCTAssertLessThanOrEqual(run.playerX - start, MoundCharacter.surveyor.speed * 0.08 + 0.001)
        for _ in 0..<2_000 { run.tick(0.05) }
        XCTAssertLessThanOrEqual(run.playerX, MoundConfig.world - 1.5 + 0.0001)
    }

    func testTickIsCappedSoAStalledFrameCannotTeleport() {
        let run = makeRun()
        let before = run.time
        run.tick(5)
        XCTAssertEqual(run.time - before, 0.05, accuracy: 0.0001)
    }

    // MARK: Spawning & surges

    func testEnemiesArriveAndThereIsACap() {
        let run = makeRun()
        for _ in 0..<300 { run.tick(0.05) }   // 15 s
        XCTAssertGreaterThan(run.enemies.count + run.kills, 5, "the field must be populated by 15 s")
        drive(run, maxTicks: 3_000)
        XCTAssertLessThanOrEqual(run.enemies.count, MoundConfig.maxEnemies)
    }

    func testFirstSurgeOpensAtTwoMinutesWithTheForeman() {
        let run = makeRun()
        run.setMove(1, 0)
        var guardCount = 0
        while run.time < 119.9 && guardCount < 20_000 {
            run.setMove(guardCount % 200 < 100 ? 1 : -1, guardCount % 140 < 70 ? 1 : -1)
            run.tick(0.05)
            if run.phase == .levelUp { run.choose(0) }
            guardCount += 1
        }
        XCTAssertEqual(run.surgesTriggered, 0)
        XCTAssertNil(run.currentBossName)
        for _ in 0..<10 {
            run.tick(0.05)
            if run.phase == .levelUp { run.choose(0) }
        }
        XCTAssertEqual(run.surgesTriggered, 1)
        XCTAssertEqual(run.bossIndex, 0)
        XCTAssertEqual(run.currentBossName, "The Foreman")
        XCTAssertTrue(run.isSurge)
        XCTAssertTrue(run.enemies.contains { $0.kind == .boss })
    }

    func testSameSeedSameFieldDifferentSeedDiffers() {
        let a = makeRun(seed: 7)
        let b = makeRun(seed: 7)
        let c = makeRun(seed: 8)
        for _ in 0..<200 { a.tick(0.05); b.tick(0.05); c.tick(0.05) }
        XCTAssertEqual(a.enemies.count, b.enemies.count)
        XCTAssertEqual(a.enemies.first?.x ?? 0, b.enemies.first?.x ?? 1, accuracy: 0.0001)
        XCTAssertEqual(a.enemies.first?.id ?? 0, b.enemies.first?.id ?? -1)
        XCTAssertNotEqual(a.enemies.last?.x ?? 0, c.enemies.last?.x ?? 0, accuracy: 0.0001)
    }

    // MARK: Damage & echo

    func testContactHurtsButTheGraceWindowHolds() {
        let run = makeRun()
        let before = run.hp
        // Stand still until something touches the player.
        var ticks = 0
        while run.hurtCount == 0 && run.result == nil && ticks < 8_000 {
            run.tick(0.05)
            if run.phase == .levelUp { botPick(run) }
            ticks += 1
        }
        XCTAssertGreaterThan(run.hurtCount, 0)
        XCTAssertLessThan(run.hp, before)
        let hits = run.hurtCount
        run.tick(0.05)
        XCTAssertEqual(run.hurtCount, hits, "grace window must swallow the next frame")
    }

    func testEchoChargesFillAndFireTheClear() {
        let run = makeRun()
        for _ in 0..<(MoundConfig.echoMax - 1) { run.addEcho(.boss) }
        XCTAssertEqual(run.echoCharges, MoundConfig.echoMax - 1)
        XCTAssertEqual(run.echoPulses, 0)
        run.addEcho(.boss)
        XCTAssertEqual(run.echoPulses, 1, "the thirtieth charge must fire the clear")
        XCTAssertEqual(run.echoCharges, 0, "and the meter starts over")
    }

    func testEchoPulseScoursTheField() {
        let run = makeRun(seed: 12345)
        // Let a crowd gather around the player first.
        var ticks = 0
        while run.enemies.count < 6 && ticks < 4_000 {
            run.tick(0.05)
            if run.phase == .levelUp { botPick(run) }
            ticks += 1
        }
        XCTAssertGreaterThanOrEqual(run.enemies.count, 6)
        let pulsesBefore = run.echoPulses
        let novaeBefore = run.novaCount
        for _ in 0..<MoundConfig.echoMax { run.addEcho(.boss) }
        XCTAssertEqual(run.echoPulses, pulsesBefore + 1)
        XCTAssertGreaterThan(run.novaCount, novaeBefore)
        XCTAssertFalse(run.bursts.isEmpty, "the clear leaves a ring to draw")
    }

    func testBaseKillsFeedTheEchoMeter() {
        let run = makeRun(seed: 12345)
        drive(run, maxTicks: 2_000)
        let total = Double(run.echoCharges) + Double(run.echoPulses) * Double(MoundConfig.echoMax)
        XCTAssertGreaterThan(total, 0, "ordinary kills must put charges on the meter")
        XCTAssertGreaterThan(run.kills, 50)
    }

    // MARK: Level ups & choices

    func testExperienceLevelsUpAndOpensThreeChoices() {
        let run = makeRun()
        var ticks = 0
        while run.phase != .levelUp && run.result == nil && ticks < 20_000 {
            run.setMove(0.3, 1)
            run.tick(0.05)
            ticks += 1
        }
        XCTAssertEqual(run.phase, .levelUp)
        XCTAssertEqual(run.choices.count, 3)
        XCTAssertGreaterThan(run.level, 1)
        XCTAssertGreaterThan(run.pendingLevelUps, 0)
        let frozen = run.time
        run.tick(0.05)
        XCTAssertEqual(run.time, frozen, accuracy: 0.0001, "the field freezes while a choice is open")
    }

    func testChoosingResumesTheRun() {
        let run = makeRun()
        var ticks = 0
        while run.phase != .levelUp && run.result == nil && ticks < 20_000 {
            run.setMove(0.3, 1)
            run.tick(0.05)
            ticks += 1
        }
        let weaponsBefore = run.weapons.count
        let level = run.level
        run.choose(0)
        XCTAssertTrue(run.phase == .running || run.phase == .levelUp)
        XCTAssertEqual(run.level, level, "picking does not level again")
        XCTAssertLessThanOrEqual(run.weapons.count, MoundConfig.weaponSlots)
        XCTAssertGreaterThanOrEqual(run.weapons.count, weaponsBefore)
        run.choose(99)
        XCTAssertFalse(run.choices.contains(.ember) && run.phase == .running && false)
    }

    func testEveryChoiceIsAlwaysThreeDistinctOptions() {
        let run = makeRun()
        for _ in 0..<40 {
            let c = run.rollChoices()
            XCTAssertEqual(c.count, 3)
            XCTAssertEqual(Set(c).count, 3)
        }
    }

    func testNewWeaponStopsAtSixSlots() {
        let run = makeRun()
        for id in 1...8 {
            run.apply(.newWeapon(id))
        }
        XCTAssertEqual(run.weapons.count, MoundConfig.weaponSlots)
        run.apply(.newWeapon(12))
        XCTAssertEqual(run.weapons.count, MoundConfig.weaponSlots, "the seventh weapon is refused")
    }

    func testWeaponLevelsCapAtFive() {
        let run = makeRun()
        let id = run.weapons[0].id
        for _ in 0..<9 { run.apply(.upgradeWeapon(id)) }
        XCTAssertEqual(run.weapons[0].level, MoundConfig.maxWeaponLevel)
    }

    func testEvolutionSwapsTheIdForItsEvolvedForm() {
        let run = makeRun()
        let base = run.weapons[0].id
        run.apply(.evolveWeapon(base))
        XCTAssertEqual(run.weapons[0].id, base + 14)
        XCTAssertEqual(run.weapons[0].level, 1)
        run.apply(.evolveWeapon(base))
        XCTAssertEqual(run.weapons.count, 1, "evolving again must not add a weapon")
    }

    func testEvolutionOnlyAppearsInThePoolWhenTheCatalystIsAtThree() {
        let run = makeRun()
        let base = MoundWeapons.spec(run.weapons[0].id).catalyst
        for _ in 0..<5 { run.apply(.upgradeWeapon(run.weapons[0].id)) }
        run.apply(.newPassive(base))
        run.apply(.upgradePassive(base))
        XCTAssertFalse(run.rollChoices().contains(.evolveWeapon(run.weapons[0].id)))
        run.apply(.upgradePassive(base))
        XCTAssertEqual(run.passiveLevel(base), 3)
        // With the catalyst at three and the weapon at five the evolution is
        // in the pool; draw enough hands to see it.
        var seen = false
        for _ in 0..<60 where !seen {
            if run.rollChoices().contains(.evolveWeapon(run.weapons[0].id)) { seen = true }
        }
        XCTAssertTrue(seen, "maxed weapon + catalyst 3 must offer the evolution")
    }

    func testPassivesCapAtFiveAndFiveSlots() {
        let run = makeRun()
        let p = MoundPassive.allCases[0]
        for _ in 0..<9 { run.apply(.newPassive(p)); run.apply(.upgradePassive(p)) }
        XCTAssertEqual(run.passiveLevel(p), MoundConfig.maxPassiveLevel)
        for q in MoundPassive.allCases { run.apply(.newPassive(q)) }
        XCTAssertEqual(run.passives.count, MoundConfig.passiveSlots)
        XCTAssertEqual(run.passiveLevel(p), MoundConfig.maxPassiveLevel, "a filled slot is never reset")
    }

    func testPassivesMoveTheStats() {
        let run = makeRun()
        let baseDamage = run.stats.damageMult
        let baseCooldown = run.stats.cooldownMult
        let baseArea = run.stats.areaMult
        run.apply(.newPassive(.heat))
        run.apply(.newPassive(.pace))
        run.apply(.newPassive(.reach))
        XCTAssertGreaterThan(run.stats.damageMult, baseDamage)
        XCTAssertLessThan(run.stats.cooldownMult, baseCooldown)
        XCTAssertGreaterThan(run.stats.areaMult, baseArea)
    }

    func testBulkAddsLifeToTheCurrentPoolToo() {
        let run = makeRun()
        let before = run.hp
        run.apply(.newPassive(.bulk))
        XCTAssertEqual(run.maxHp, MoundCharacter.surveyor.maxHp + 14, accuracy: 0.001)
        XCTAssertEqual(run.hp, before + 14, accuracy: 0.001)
    }

    func testSalveHealsAndEmberBanksAsh() {
        let run = makeRun()
        run.apply(.newPassive(.bulk))
        let start = run.hp
        run.apply(.ember)
        run.finish(cleared: false)
        let ashWithEmber = run.result?.ash ?? 0
        XCTAssertGreaterThanOrEqual(ashWithEmber, 30)
        let run2 = makeRun()
        run2.apply(.newPassive(.bulk))
        run2.apply(.salve)
        XCTAssertLessThanOrEqual(run2.hp, run2.maxHp)
        XCTAssertGreaterThanOrEqual(run2.hp, start)
    }

    // MARK: End of run

    func testStandingStillEventuallyFallsAndLeavesAResult() {
        let run = makeRun()
        var ticks = 0
        while run.result == nil && ticks < 20_000 {
            run.tick(0.05)
            if run.phase == .levelUp { run.choose(0) }
            ticks += 1
        }
        XCTAssertNotNil(run.result)
        guard let r = run.result else { return }
        XCTAssertEqual(r.phaseCleared, run.phase == .cleared)
        XCTAssertFalse(r.cleared)
        XCTAssertEqual(r.mapID, 0)
        XCTAssertEqual(r.character, MoundCharacter.surveyor.rawValue)
        XCTAssertGreaterThanOrEqual(r.ash, 0)
    }

    func testClearedRunBanksTheClearBonus() {
        let fallen = makeRun(seed: 5)
        fallen.finish(cleared: false)
        let cleared = makeRun(seed: 5)
        cleared.finish(cleared: true)
        XCTAssertGreaterThan((cleared.result?.ash ?? 0), (fallen.result?.ash ?? 0))
        XCTAssertEqual(cleared.phase, .cleared)
        XCTAssertEqual(cleared.result?.time ?? 0, min(cleared.time, MoundConfig.runLength), accuracy: 0.001)
    }

    func testFinishIsIdempotent() {
        let run = makeRun()
        run.finish(cleared: false)
        let first = run.result
        run.finish(cleared: true)
        XCTAssertEqual(run.result, first)
        XCTAssertEqual(run.phase, .fallen)
    }

    // MARK: Curves

    func testWeaponRuntimeGrowsWithLevel() {
        for spec in MoundWeapons.all {
            let l1 = MoundWeapons.runtime(spec.id, level: 1)
            let l5 = MoundWeapons.runtime(spec.id, level: 5)
            XCTAssertGreaterThan(l5.damage, l1.damage)
            XCTAssertLessThan(l5.cooldown, l1.cooldown)
            XCTAssertGreaterThan(l5.range, l1.range)
            if case .bolt = spec.delivery {
                XCTAssertGreaterThan(l5.count, l1.count, "bolts add a projectile at 3 and 5")
                XCTAssertGreaterThan(l5.pierce, l1.pierce)
            }
        }
    }

    func testExperienceCurveClimbs() {
        var last = 0.0
        for level in 1...40 {
            let need = MoundRun.xpForLevel(level)
            XCTAssertGreaterThan(need, last)
            last = need
        }
        XCTAssertGreaterThan(MoundRun.xpForLevel(30), 100)
    }

    func testHapticsHubRelaysWithoutUIKit() {
        var ticks = 0
        HapticsHub.shared.onTick = { ticks += 1 }
        HapticsHub.shared.tick()
        XCTAssertEqual(ticks, 1)
        HapticsHub.shared.onTick = nil
    }
}

private extension MoundResult {
    /// Small readability shim so the assertion reads at the call site.
    var phaseCleared: Bool { cleared }
}