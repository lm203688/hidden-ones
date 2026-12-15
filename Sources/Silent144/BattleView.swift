import SwiftUI
import Combine
import HiddenOnesKit
import Silent144Core

struct BattleView: View {
    @ObservedObject var model: Silent144Model

    private let accent: Accent = .silent
    private let ticker = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    @State private var selectedPad: Int?
    @State private var selectedTowerID: Int?

    private var battle: Battle? { model.battle }

    var body: some View {
        VStack(spacing: 8) {
            topBar
            battlefield
            bottomPanel
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 12)
        .background(Palette.void.ignoresSafeArea())
        .onReceive(ticker) { _ in
            if let battle, battle.phase != .won, battle.phase != .lost {
                model.tick(1.0 / 30.0)
            }
        }
        .overlay { resultOverlay }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                model.leave()
            } label: {
                Text("EXIT")
                    .font(Typo.label(9, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(Palette.inkDim)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 8)
                    .overlay(Rectangle().strokeBorder(Palette.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)

            if let battle {
                VStack(alignment: .leading, spacing: 3) {
                    Text(battle.map.name.uppercased())
                        .font(Typo.label(9, weight: .medium))
                        .tracking(1.2)
                        .foregroundStyle(Palette.inkDim)
                    HStack(spacing: 3) {
                        ForEach(0..<max(Int(battle.difficulty.integrity), 1), id: \.self) { i in
                            Rectangle()
                                .fill(Double(i) < battle.integrity ? accent.color(0.9) : Palette.hairline.opacity(0.5))
                                .frame(width: 5, height: 8)
                        }
                    }
                }

                Spacer(minLength: 0)

                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(Int(battle.silence))")
                        .font(Typo.number(17))
                        .foregroundStyle(accent.color)
                    Text("SILENCE")
                        .font(Typo.label(7))
                        .tracking(1.4)
                        .foregroundStyle(Palette.inkFaint)
                }

                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(min(battle.wavesStarted, battle.totalWaves))/\(battle.totalWaves)")
                        .font(Typo.number(17))
                        .foregroundStyle(Palette.ink)
                    Text("WAVE")
                        .font(Typo.label(7))
                        .tracking(1.4)
                        .foregroundStyle(Palette.inkFaint)
                }

                Button {
                    model.toggleSpeed()
                } label: {
                    Text(model.speed > 1 ? "2X" : "1X")
                        .font(Typo.label(9, weight: .semibold))
                        .foregroundStyle(model.speed > 1 ? Palette.void : Palette.inkDim)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 7)
                        .background(model.speed > 1 ? accent.color(0.9) : Palette.panel)
                        .overlay(Rectangle().strokeBorder(Palette.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Battlefield

    private var battlefield: some View {
        GeometryReader { geo in
            ZStack {
                Canvas { ctx, size in
                    drawField(ctx, size: size)
                    drawPath(ctx, size: size)
                    drawPads(ctx, size: size)
                    drawTowers(ctx, size: size)
                    drawShots(ctx, size: size)
                    drawEnemies(ctx, size: size)
                }
                .gesture(
                    SpatialTapGesture()
                        .onEnded { value in
                            handleTap(at: value.location, size: geo.size)
                        }
                )
            }
            .background(Palette.panel.opacity(0.6))
            .overlay(Rectangle().strokeBorder(Palette.hairline, lineWidth: 1))
        }
    }

    private func drawField(_ ctx: GraphicsContext, size: CGSize) {
        var grid = Path()
        var x: CGFloat = 0
        while x < size.width {
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: size.height))
            x += 26
        }
        var y: CGFloat = 0
        while y < size.height {
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: size.width, y: y))
            y += 26
        }
        ctx.stroke(grid, with: .color(Palette.hairline.opacity(0.12)), lineWidth: 0.5)
    }

    private func drawPath(_ ctx: GraphicsContext, size: CGSize) {
        guard let battle else { return }
        let points = battle.map.path.points
        guard points.count > 1 else { return }

        var line = Path()
        line.move(to: scaled(points[0], size))
        for p in points.dropFirst() {
            line.addLine(to: scaled(p, size))
        }
        ctx.stroke(line, with: .color(Palette.void.opacity(0.9)), style: StrokeStyle(lineWidth: 24, lineCap: .round, lineJoin: .round))
        ctx.stroke(line, with: .color(accent.color(0.10)), style: StrokeStyle(lineWidth: 22, lineCap: .round, lineJoin: .round))
        ctx.stroke(line, with: .color(accent.color(0.55)), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round, dash: [5, 6]))

        // Entry and core markers.
        let entry = scaled(points[0], size)
        let core = scaled(points[points.count - 1], size)
        ctx.stroke(Path(ellipseIn: CGRect(x: entry.x - 9, y: entry.y - 9, width: 18, height: 18)),
                   with: .color(accent.color(0.55)), lineWidth: 1)
        ctx.stroke(Path(ellipseIn: CGRect(x: core.x - 13, y: core.y - 13, width: 26, height: 26)),
                   with: .color(Palette.warning.opacity(0.8)), lineWidth: 1.5)
        ctx.stroke(Path(ellipseIn: CGRect(x: core.x - 6, y: core.y - 6, width: 12, height: 12)),
                   with: .color(Palette.warning.opacity(0.9)), lineWidth: 1)
    }

    private func drawPads(_ ctx: GraphicsContext, size: CGSize) {
        guard let battle else { return }
        for (index, pad) in battle.map.pads.enumerated() {
            let p = scaled(pad, size)
            let occupied = battle.tower(atPad: index) != nil
            let selected = selectedPad == index
            let rect = CGRect(x: p.x - 11, y: p.y - 11, width: 22, height: 22)
            ctx.fill(Path(rect), with: .color(occupied ? Palette.panelRaised : Palette.void.opacity(0.5)))
            ctx.stroke(Path(rect), with: .color(selected ? accent.color : Palette.hairline.opacity(occupied ? 0.9 : 0.55)),
                       lineWidth: selected ? 1.5 : 1)
        }
    }

    private func drawTowers(_ ctx: GraphicsContext, size: CGSize) {
        guard let battle else { return }
        for tower in battle.towers {
            let p = scaled(battle.position(of: tower), size)
            let r: CGFloat = tower.kind == .resonator ? 8 : 6
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                     with: .color(accent.color(0.85)))
            ctx.stroke(Path(ellipseIn: CGRect(x: p.x - r - 4, y: p.y - r - 4, width: (r + 4) * 2, height: (r + 4) * 2)),
                       with: .color(accent.color(0.35)), lineWidth: 0.75)
            // Level pips.
            for level in 0..<tower.level {
                let lx = p.x - CGFloat(tower.level - 1) * 2.5 + CGFloat(level) * 5
                ctx.fill(Path(CGRect(x: lx, y: p.y + r + 5, width: 3, height: 3)),
                         with: .color(accent.color(0.9)))
            }
            if tower.id == selectedTowerID {
                let rangeR = CGFloat(tower.range) * min(size.width, size.height)
                ctx.stroke(Path(ellipseIn: CGRect(x: p.x - rangeR, y: p.y - rangeR, width: rangeR * 2, height: rangeR * 2)),
                           with: .color(accent.color(0.35)), lineWidth: 1)
            }
        }
    }

    private func drawEnemies(_ ctx: GraphicsContext, size: CGSize) {
        guard let battle else { return }
        for enemy in battle.enemies {
            let p = scaled(battle.map.path.point(at: enemy.distance), size)
            let r: CGFloat = enemy.kind == .husk ? 6 : (enemy.kind == .swarm ? 2.6 : 4)
            let body = enemy.kind == .signal ? Palette.warning : Palette.ink
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                     with: .color(body.opacity(0.92)))
            // Health bar.
            let ratio = max(0, min(1, enemy.health / max(enemy.maxHealth, 1)))
            ctx.fill(Path(CGRect(x: p.x - 7, y: p.y - r - 6, width: 14, height: 2)),
                     with: .color(Palette.hairline.opacity(0.6)))
            ctx.fill(Path(CGRect(x: p.x - 7, y: p.y - r - 6, width: 14 * ratio, height: 2)),
                     with: .color(accent.color(0.9)))
        }
    }

    private func drawShots(_ ctx: GraphicsContext, size: CGSize) {
        guard let battle else { return }
        for shot in battle.shots {
            let a = CGPoint(x: shot.from.x * Double(size.width), y: shot.from.y * Double(size.height))
            let b = CGPoint(x: shot.to.x * Double(size.width), y: shot.to.y * Double(size.height))
            var line = Path()
            line.move(to: a)
            line.addLine(to: b)
            ctx.stroke(line, with: .color(Palette.ink.opacity(min(1, shot.life * 6))), lineWidth: 1)
        }
    }

    // MARK: - Interaction

    private func handleTap(at location: CGPoint, size: CGSize) {
        guard let battle, size.width > 0, size.height > 0 else { return }
        let normalized = CGPoint(x: location.x / size.width, y: location.y / size.height)

        var bestPad: Int?
        var bestDistance: Double = 0.06
        for (index, pad) in battle.map.pads.enumerated() {
            let dx = Double(pad.x - normalized.x)
            let dy = Double(pad.y - normalized.y)
            let d = (dx * dx + dy * dy).squareRoot()
            if d < bestDistance {
                bestDistance = d
                bestPad = index
            }
        }

        if let pad = bestPad {
            selectedPad = pad
            selectedTowerID = battle.tower(atPad: pad)?.id
            Haptics.shared.tick(intensity: 0.3)
        } else {
            selectedPad = nil
            selectedTowerID = nil
        }
    }

    // MARK: - Bottom panel

    @ViewBuilder
    private var bottomPanel: some View {
        if let battle {
            if let pad = selectedPad, let tower = battle.tower(atPad: pad) {
                towerPanel(tower, battle: battle)
            } else if let pad = selectedPad {
                buildPanel(pad: pad, battle: battle)
            } else {
                commandPanel(battle)
            }
        }
    }

    private func buildPanel(pad: Int, battle: Battle) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text("BUILD ON PAD \(pad + 1)")
                    .font(Typo.label(9))
                    .tracking(1.4)
                    .foregroundStyle(Palette.inkFaint)
                Spacer()
                Text("\(Int(battle.silence)) SD")
                    .font(Typo.number(9))
                    .foregroundStyle(accent.color)
            }
            HStack(spacing: 6) {
                ForEach(TowerKind.allCases, id: \.self) { kind in
                    Button {
                        model.place(pad: pad, kind: kind)
                        if battle.tower(atPad: pad) != nil {
                            selectedTowerID = battle.tower(atPad: pad)?.id
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(kind.title.uppercased())
                                .font(Typo.label(9, weight: .semibold))
                                .tracking(1)
                                .foregroundStyle(battle.silence >= kind.cost ? accent.color : Palette.inkFaint)
                            Text("\(Int(kind.cost)) · \(kind.blurb)")
                                .font(Typo.number(7.5))
                                .foregroundStyle(Palette.inkFaint)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                        .background(Palette.panelRaised)
                        .overlay(Rectangle().strokeBorder(battle.silence >= kind.cost ? accent.color(0.5) : Palette.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(battle.silence < kind.cost)
                }
            }
        }
        .padding(10)
        .background(Palette.panel)
        .overlay(Rectangle().strokeBorder(Palette.hairline, lineWidth: 1))
    }

    private func towerPanel(_ tower: Tower, battle: Battle) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text("\(tower.kind.title.uppercased())  ·  LV \(tower.level)")
                    .font(Typo.label(10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(accent.color)
                Spacer()
                Text(String(format: "%.0f DPS", tower.damage * tower.kind.shotsPerSecond))
                    .font(Typo.number(9))
                    .foregroundStyle(Palette.inkDim)
            }
            HStack(spacing: 8) {
                if tower.isMaxed {
                    Text("MAXED")
                        .font(Typo.label(10))
                        .tracking(1.4)
                        .foregroundStyle(Palette.inkFaint)
                } else {
                    InstrumentButton(title: "Upgrade",
                                     subtitle: "\(Int(tower.upgradeCost)) SD",
                                     accent: accent,
                                     enabled: battle.silence >= tower.upgradeCost) {
                        model.upgrade(towerID: tower.id)
                    }
                }
                Button {
                    selectedPad = nil
                    selectedTowerID = nil
                } label: {
                    Text("DONE")
                        .font(Typo.label(10))
                        .foregroundStyle(Palette.inkDim)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                        .background(Palette.panelRaised)
                        .overlay(Rectangle().strokeBorder(Palette.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(Palette.panel)
        .overlay(Rectangle().strokeBorder(Palette.hairline, lineWidth: 1))
    }

    private func commandPanel(_ battle: Battle) -> some View {
        HStack(spacing: 8) {
            InstrumentButton(title: battle.canStartWave ? "Send wave \(battle.nextWaveNumber)" : "Incoming",
                             subtitle: battle.canStartWave ? "tap to start" : "wave in progress",
                             accent: accent,
                             enabled: battle.canStartWave,
                             filled: true) {
                model.nextWave()
            }
            InstrumentButton(title: "Silence",
                             subtitle: battle.abilityCooldown > 0
                                ? String(format: "%.0fs", battle.abilityCooldown)
                                : "freeze 3s",
                             accent: accent,
                             enabled: battle.abilityCooldown <= 0 && battle.phase == .wave) {
                model.useSilence()
            }
            .frame(width: 120)
        }
        .frame(height: 62)
    }

    // MARK: - Result

    @ViewBuilder
    private var resultOverlay: some View {
        if let battle, battle.phase == .won || battle.phase == .lost {
            let won = battle.phase == .won
            VStack(spacing: 12) {
                Text(won ? "SIGNAL HELD" : "SIGNAL LOST")
                    .font(Typo.label(13, weight: .semibold))
                    .tracking(3)
                    .foregroundStyle(won ? accent.color : Palette.warning)
                Text(won
                     ? "Every node answered. The map is quiet again."
                     : "The core took more than it could return.")
                    .font(Typo.prose(14))
                    .foregroundStyle(Palette.inkDim)
                    .multilineTextAlignment(.center)
                Text("WAVES \(min(battle.wavesStarted, battle.totalWaves))/\(battle.totalWaves)   ·   KILLS \(battle.kills)")
                    .font(Typo.number(10))
                    .foregroundStyle(Palette.inkFaint)
                InstrumentButton(title: won ? "Next map" : "Retry",
                                 subtitle: won ? "back to the chart" : "same difficulty",
                                 accent: accent,
                                 enabled: true,
                                 filled: true) {
                    model.leave()
                }
            }
            .padding(24)
            .frame(maxWidth: 330)
            .background(Palette.panel)
            .overlay(Rectangle().strokeBorder((won ? accent.color : Palette.warning).opacity(0.55), lineWidth: 1))
            .padding(26)
        }
    }

    // MARK: - Helpers

    private func scaled(_ p: CGPoint, _ size: CGSize) -> CGPoint {
        CGPoint(x: p.x * size.width, y: p.y * size.height)
    }
}