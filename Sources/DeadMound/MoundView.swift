import SwiftUI
import Combine
import HiddenOnesKit
import DeadMoundCore

// MARK: - Root

struct MoundRootView: View {
    @ObservedObject var model: DeadMoundModel
    private let accent: Accent = .mound

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            switch model.screen {
            case .title:
                MoundTitleView(model: model)
            case .talents:
                MoundTalentView(model: model)
            case .run:
                if let run = model.run {
                    MoundRunView(model: model, run: run)
                } else {
                    MoundTitleView(model: model)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Title

struct MoundTitleView: View {
    @ObservedObject var model: DeadMoundModel
    private let accent: Accent = .mound

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            GridBackground(accent: accent)
                .ignoresSafeArea()
                .opacity(0.8)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    readouts
                    sectionLabel("WHO WALKS")
                    VStack(spacing: 6) {
                        ForEach(MoundCharacter.allCases, id: \.self) { c in
                            characterRow(c)
                        }
                    }
                    sectionLabel("WHERE")
                    VStack(spacing: 6) {
                        ForEach(MoundMaps.all, id: \.id) { m in
                            mapRow(m)
                        }
                    }
                    InstrumentButton(
                        title: "Descend",
                        subtitle: "8:00 · \(model.character.title) · \(model.map.name)",
                        accent: accent,
                        enabled: true,
                        filled: true
                    ) {
                        model.startRun()
                    }
                    .padding(.top, 4)
                    InstrumentButton(
                        title: "Talents",
                        subtitle: "\(model.meta.talents.count)/60 carved · \(model.meta.ash) ash held",
                        accent: accent
                    ) {
                        model.showTalents()
                    }
                    footer
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .filmGrain(0.05)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("DEAD MOUND")
                .font(Typo.label(11, weight: .semibold))
                .tracking(3.4)
                .foregroundStyle(accent.color)
            Rectangle().fill(Palette.hairline).frame(width: 18, height: 1)
            Text("THE HIDDEN ONES")
                .font(Typo.label(9))
                .tracking(1.8)
                .foregroundStyle(Palette.inkFaint)
            Spacer(minLength: 0)
            Text("RUN \(model.meta.runs)")
                .font(Typo.label(9))
                .tracking(1.2)
                .foregroundStyle(Palette.inkFaint)
        }
    }

    private var readouts: some View {
        HStack(spacing: 22) {
            Readout(label: "Ash", value: "\(model.meta.ash)", accent: accent, valueSize: 30)
            Readout(label: "Best kills", value: "\(model.meta.bestKills)", valueSize: 30)
            Spacer(minLength: 0)
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(Typo.label(10))
            .tracking(2)
            .foregroundStyle(Palette.inkFaint)
            .padding(.top, 4)
    }

    private func characterRow(_ c: MoundCharacter) -> some View {
        let unlocked = model.meta.isUnlocked(c)
        let selected = model.character == c
        return MoundPickRow(
            title: c.title,
            subtitle: unlocked ? c.blurb : "Locked · \(c.unlockCost) ash",
            trailing: unlocked ? (selected ? "SELECTED" : "READY") : "\(c.unlockCost)",
            selected: selected,
            enabled: true,
            accent: accent
        ) {
            if unlocked {
                model.select(c)
            } else {
                model.unlock(c)
            }
        }
    }

    private func mapRow(_ m: MoundMap) -> some View {
        let unlocked = model.meta.isUnlocked(map: m.id)
        let selected = model.meta.selectedMap == m.id
        return MoundPickRow(
            title: m.name,
            subtitle: unlocked ? m.blurb : "Clear \(MoundMaps.map(m.id - 1).name) to open",
            trailing: unlocked ? (selected ? "SELECTED" : "OPEN") : "LOCKED",
            selected: selected,
            enabled: unlocked,
            accent: accent
        ) {
            model.select(map: m.id)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Hold the stick to move. Shards fire on their own. Every 2:00 an echo surge opens and a boss walks in.")
                .font(Typo.prose(12))
                .foregroundStyle(Palette.inkFaint)
            Text("A Hidden Ones game · full screen, offline, no ads, no purchases.")
                .font(Typo.label(8))
                .tracking(1.1)
                .foregroundStyle(Palette.inkFaint.opacity(0.8))
        }
        .padding(.top, 6)
    }
}

// MARK: - Talents

struct MoundTalentView: View {
    @ObservedObject var model: DeadMoundModel
    private let accent: Accent = .mound
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 5)

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            GridBackground(accent: accent)
                .ignoresSafeArea()
                .opacity(0.7)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text("TALENTS")
                        .font(Typo.label(11, weight: .semibold))
                        .tracking(3.4)
                        .foregroundStyle(accent.color)
                    Spacer(minLength: 0)
                    Text("\(model.meta.ash) ASH")
                        .font(Typo.number(14))
                        .foregroundStyle(accent.color)
                }
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(TalentBranch.allCases, id: \.self) { branch in
                            InstrumentPanel(accent: accent) {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text(branch.title.uppercased())
                                            .font(Typo.label(10, weight: .semibold))
                                            .tracking(1.8)
                                            .foregroundStyle(Palette.ink)
                                        Spacer(minLength: 0)
                                        Text("\(model.meta.ownedCount(branch))/15")
                                            .font(Typo.label(9))
                                            .foregroundStyle(Palette.inkFaint)
                                    }
                                    Text(branch.blurb)
                                        .font(Typo.label(9))
                                        .foregroundStyle(Palette.inkDim)
                                    LazyVGrid(columns: columns, spacing: 6) {
                                        ForEach(talents(in: branch)) { t in
                                            nodeCell(t)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.bottom, 8)
                }
                InstrumentButton(title: "Back", accent: accent) {
                    model.showTitle()
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .filmGrain(0.05)
    }

    private func talents(in branch: TalentBranch) -> [MoundTalent] {
        MoundTalents.all.filter { $0.branch == branch }
    }

    private func nodeCell(_ t: MoundTalent) -> some View {
        let owned = model.meta.talents.contains(t.id)
        let affordable = model.meta.canBuy(t)
        let next = !owned && t.tier > 1 && model.meta.talents.contains(t.id - 1)
        return Button {
            model.buyTalent(t.id)
        } label: {
            VStack(spacing: 1) {
                Text("\(t.tier)")
                    .font(Typo.number(12, weight: .semibold))
                    .foregroundStyle(owned ? Palette.void : (affordable ? accent.color : Palette.inkDim))
                Text("\(t.cost)")
                    .font(Typo.label(8))
                    .foregroundStyle(owned ? Palette.void.opacity(0.7) : Palette.inkFaint)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .background(owned ? accent.color(0.88) : Palette.panelRaised)
            .overlay(Rectangle().strokeBorder(affordable ? accent.color(0.85) : (next ? Palette.inkFaint.opacity(0.7) : Palette.hairline), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shared pick row

struct MoundPickRow: View {
    let title: String
    let subtitle: String
    let trailing: String
    let selected: Bool
    let enabled: Bool
    let accent: Accent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.uppercased())
                        .font(Typo.label(12, weight: .semibold))
                        .tracking(1.1)
                        .foregroundStyle(enabled ? (selected ? accent.color : Palette.ink) : Palette.inkDim.opacity(0.8))
                    Text(subtitle)
                        .font(Typo.label(9))
                        .foregroundStyle(enabled ? Palette.inkDim : Palette.inkFaint)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Text(trailing)
                    .font(Typo.label(8))
                    .tracking(1.2)
                    .foregroundStyle(selected ? accent.color : Palette.inkFaint)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? accent.color(0.14) : Palette.panel)
            .overlay(Rectangle().strokeBorder(selected ? accent.color(0.8) : Palette.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

// MARK: - Run

struct MoundRunView: View {
    @ObservedObject var model: DeadMoundModel
    let run: MoundRun
    private let accent: Accent = .mound
    private let ticker = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            MoundFieldCanvas(run: run)
                .ignoresSafeArea()

            VStack(spacing: 8) {
                topBar
                Spacer(minLength: 0)
                bottomBar
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 14)

            if run.phase == .levelUp {
                choiceOverlay
            }
            if let result = run.result {
                resultOverlay(result)
            }
        }
        .filmGrain(0.045)
        .onAppear {
            Haptics.shared.prepare()
            ResonanceSynth.shared.start()
        }
        .onDisappear {
            model.save()
        }
        .onReceive(ticker) { _ in
            model.tick(1.0 / 30.0)
        }
    }

    // MARK: HUD

    private var topBar: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text("DEAD MOUND")
                    .font(Typo.label(10, weight: .semibold))
                    .tracking(3.0)
                    .foregroundStyle(accent.color)
                Spacer(minLength: 0)
                if run.isSurge {
                    Text("ECHO SURGE · \(run.currentBossName?.uppercased() ?? "")")
                        .font(Typo.label(9, weight: .semibold))
                        .tracking(1.4)
                        .foregroundStyle(Palette.warning)
                } else {
                    Text("THE HIDDEN ONES")
                        .font(Typo.label(8))
                        .tracking(1.6)
                        .foregroundStyle(Palette.inkFaint)
                }
            }
            HStack(alignment: .top, spacing: 16) {
                Readout(label: "Time", value: Self.clock(run.time), valueSize: 26)
                Readout(label: "Level", value: "\(run.level)", valueSize: 26)
                Readout(label: "Kills", value: "\(run.kills)", valueSize: 26)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("ECHO")
                        .font(Typo.label(9))
                        .tracking(1.4)
                        .foregroundStyle(Palette.inkFaint)
                    Text("\(run.echoCharges)/\(MoundConfig.echoMax)")
                        .font(Typo.number(14))
                        .foregroundStyle(accent.color)
                }
            }
            meter("LIFE", value: run.hp01, detail: "\(Int(run.hp))", warn: run.hp01 < 0.3)
            meter("XP", value: run.xp01, detail: "\(Int(run.xp))/\(Int(run.xpNext))", warn: false)
            meter("ECHO", value: run.echo01, detail: "PULSE \(run.echoPulses)", warn: false)
        }
        .padding(12)
        .background(Palette.panel.opacity(0.88))
        .overlay(Rectangle().strokeBorder(Palette.hairline, lineWidth: 1))
    }

    private func meter(_ label: String, value: Double, detail: String, warn: Bool) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(Typo.label(9))
                .tracking(1.3)
                .foregroundStyle(warn ? Palette.warning : Palette.inkFaint)
                .frame(width: 38, alignment: .leading)
            PulsedBar(value: value, accent: accent, height: 4)
            Text(detail)
                .font(Typo.number(9))
                .foregroundStyle(warn ? Palette.warning : Palette.inkDim)
                .frame(width: 78, alignment: .trailing)
        }
    }

    private var bottomBar: some View {
        HStack(alignment: .bottom, spacing: 12) {
            MoundStick(accent: accent) { dx, dy in
                model.setMove(dx, dy)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(run.isSurge ? "THE SURGE IS OPEN" : "HOLD TO WALK")
                    .font(Typo.label(9, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(run.isSurge ? Palette.warning : accent.color)
                Text("Drag the pad. Ash on the field is picked up by the blade, not the hand.")
                    .font(Typo.prose(11))
                    .foregroundStyle(Palette.inkDim)
                    .lineLimit(3)
                Spacer(minLength: 0)
                Text("BURSTS \(run.echoPulses) · WEAPONS \(run.weapons.count)/\(MoundConfig.weaponSlots)")
                    .font(Typo.label(8))
                    .tracking(1.1)
                    .foregroundStyle(Palette.inkFaint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 6)
        }
    }

    // MARK: Level up

    private var choiceOverlay: some View {
        ZStack {
            Palette.void.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 12) {
                Text("LEVEL \(run.level)")
                    .font(Typo.number(30, weight: .light))
                    .foregroundStyle(accent.color)
                Text("The mound offers three.")
                    .font(Typo.prose(13))
                    .foregroundStyle(Palette.inkDim)
                ForEach(Array(run.choices.enumerated()), id: \.offset) { item in
                    InstrumentButton(
                        title: item.element.title,
                        subtitle: item.element.detail,
                        accent: accent,
                        enabled: true,
                        filled: item.offset == 0
                    ) {
                        model.choose(item.offset)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: 360)
            .background(Palette.panel)
            .overlay(Rectangle().strokeBorder(accent.color(0.5), lineWidth: 1))
            .padding(22)
        }
    }

    // MARK: Result

    private func resultOverlay(_ result: MoundResult) -> some View {
        ZStack {
            Palette.void.opacity(0.8).ignoresSafeArea()
            VStack(spacing: 12) {
                Text(result.cleared ? "THE MOUND IS QUIET" : "TAKEN BY THE DUST")
                    .font(Typo.label(12, weight: .semibold))
                    .tracking(2.4)
                    .foregroundStyle(result.cleared ? accent.color : Palette.warning)
                Text(result.cleared
                     ? "Eight minutes. Three surges. Nothing left standing."
                     : "The brick dust closes over you. The ash you carried out stays.")
                    .font(Typo.prose(13))
                    .foregroundStyle(Palette.inkDim)
                    .multilineTextAlignment(.center)
                HStack(spacing: 18) {
                    Readout(label: "Time", value: Self.clock(result.time), valueSize: 22)
                    Readout(label: "Kills", value: "\(result.kills)", valueSize: 22)
                    Readout(label: "Level", value: "\(result.level)", valueSize: 22)
                }
                Readout(label: "Ash carried out", value: "+\(result.ash)", accent: accent, valueSize: 26)
                InstrumentButton(title: "Descend again", subtitle: "Same walker, same ground", accent: accent, enabled: true, filled: true) {
                    model.restartRun()
                }
                Button("Return to the surface") {
                    model.leaveRun()
                }
                .font(Typo.label(10))
                .foregroundStyle(Palette.inkFaint)
            }
            .padding(22)
            .frame(maxWidth: 350)
            .background(Palette.panel)
            .overlay(Rectangle().strokeBorder((result.cleared ? accent.color : Palette.warning).opacity(0.6), lineWidth: 1))
            .padding(24)
        }
    }

    // MARK: Helpers

    static func clock(_ t: Double) -> String {
        let remaining = max(0, Int(MoundConfig.runLength - min(t, MoundConfig.runLength)))
        return String(format: "%02d:%02d", remaining / 60, remaining % 60)
    }
}

// MARK: - Field canvas

struct MoundFieldCanvas: View {
    let run: MoundRun
    private let accent: Accent = .mound

    var body: some View {
        Canvas { ctx, size in
            let spanX: CGFloat = 22                       // world units across the width
            let scale = size.width / spanX
            let px = run.playerX
            let py = run.playerY

            func pt(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: CGFloat(x - px) * scale + size.width / 2,
                        y: CGFloat(y - py) * scale + size.height / 2)
            }

            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.void))

            // Warm glow where the surge is: the field heats up from the edges.
            let heat = run.isSurge ? 0.12 : 0.04
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(accent.color(heat)))

            let halfW = Double(size.width / scale) / 2
            let halfH = Double(size.height / scale) / 2

            // Brick course: a grid every four world units, drawn in the ground.
            var grid = Path()
            let step = 4.0
            var gx = ((px - halfW) / step).rounded(.down) * step
            while gx <= px + halfW {
                grid.move(to: pt(gx, py - halfH))
                grid.addLine(to: pt(gx, py + halfH))
                gx += step
            }
            var gy = ((py - halfH) / step).rounded(.down) * step
            while gy <= py + halfH {
                grid.move(to: pt(px - halfW, gy))
                grid.addLine(to: pt(px + halfW, gy))
                gy += step
            }
            ctx.stroke(grid, with: .color(accent.color(0.07)), lineWidth: 1)

            // The edge of the mound.
            let arena = CGRect(x: pt(0, 0).x, y: pt(0, 0).y,
                               width: CGFloat(MoundConfig.world) * scale,
                               height: CGFloat(MoundConfig.world) * scale)
            ctx.stroke(Path(arena), with: .color(accent.color(0.35)), lineWidth: 2)

            // Glyph mines.
            for z in run.zones {
                let c = pt(z.x, z.y)
                let r = CGFloat(z.radius) * scale
                let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(accent.color(0.08)))
                ctx.stroke(Path(ellipseIn: rect), with: .color(accent.color(0.5)), lineWidth: 1)
            }

            // Burnt silhouettes.
            for e in run.enemies {
                let c = pt(e.x, e.y)
                let r = max(CGFloat(e.radius) * scale, 3)
                let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                let body = Palette.panelRaised
                let edge: Color
                switch e.kind {
                case .ash: edge = accent.color(0.30)
                case .husk: edge = accent.color(0.45)
                case .brick: edge = accent.color(0.55)
                case .wailer: edge = accent.color(0.65)
                case .elite: edge = Palette.warning.opacity(0.7)
                case .boss: edge = Palette.warning
                }
                let flashed = e.flash > 0.05
                ctx.fill(Path(ellipseIn: rect), with: .color(flashed ? Palette.warning.opacity(0.85) : body))
                ctx.stroke(Path(ellipseIn: rect), with: .color(edge), lineWidth: e.kind == .boss ? 2.5 : 1)

                if e.kind == .boss {
                    let w = r * 2
                    let bar = CGRect(x: c.x - w / 2, y: c.y - r - 10, width: w, height: 3)
                    ctx.fill(Path(bar), with: .color(Palette.hairline))
                    let frac = min(max(e.hp / max(e.maxHp, 1), 0), 1)
                    let fill = CGRect(x: c.x - w / 2, y: c.y - r - 10, width: w * CGFloat(frac), height: 3)
                    ctx.fill(Path(fill), with: .color(Palette.warning))
                }
            }

            // Shards in flight.
            for s in run.shots {
                var line = Path()
                line.move(to: pt(s.x, s.y))
                line.addLine(to: pt(s.x - s.vx * 0.025, s.y - s.vy * 0.025))
                ctx.stroke(line, with: .color(accent.color(0.95)), lineWidth: 2)
            }

            // Rings: novas, pulses, boss arrivals.
            for b in run.bursts {
                let t = min(max(b.age / max(b.ttl, 0.001), 0), 1)
                let r = CGFloat(b.radius * (0.25 + 0.75 * t)) * scale
                let c = pt(b.x, b.y)
                let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                ctx.stroke(Path(ellipseIn: rect), with: .color(accent.color((1 - t) * 0.8 * min(b.power, 1.4))), lineWidth: 2)
            }

            // The walker.
            let pc = pt(px, py)
            let pr = CGFloat(0.55) * scale
            let pRect = CGRect(x: pc.x - pr, y: pc.y - pr, width: pr * 2, height: pr * 2)
            ctx.fill(Path(ellipseIn: pRect), with: .color(accent.color(0.95)))
            let halo = CGRect(x: pc.x - pr * 1.7, y: pc.y - pr * 1.7, width: pr * 3.4, height: pr * 3.4)
            ctx.stroke(Path(ellipseIn: halo), with: .color(accent.color(0.35)), lineWidth: 1)
            var facing = Path()
            facing.move(to: pc)
            facing.addLine(to: CGPoint(x: pc.x + CGFloat(run.facingX) * pr * 2.2,
                                       y: pc.y + CGFloat(run.facingY) * pr * 2.2))
            ctx.stroke(facing, with: .color(Palette.ink.opacity(0.8)), lineWidth: 1.5)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Stick

struct MoundStick: View {
    let accent: Accent
    let onMove: (Double, Double) -> Void
    @State private var knob: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let radius = min(w, h) / 2
            ZStack {
                Circle()
                    .fill(Palette.panel.opacity(0.8))
                Circle()
                    .strokeBorder(accent.color(0.35), lineWidth: 1)
                Circle()
                    .fill(accent.color(0.9))
                    .frame(width: radius * 0.44, height: radius * 0.44)
                    .offset(knob)
            }
            .frame(width: w, height: h)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let dx = value.location.x - w / 2
                        let dy = value.location.y - h / 2
                        let len = max((dx * dx + dy * dy).squareRoot(), 0.0001)
                        let reach = min(len, radius) / len
                        let nx = dx * reach
                        let ny = dy * reach
                        knob = CGSize(width: nx, height: ny)
                        onMove(Double(nx / radius), Double(ny / radius))
                    }
                    .onEnded { _ in
                        knob = .zero
                        onMove(0, 0)
                    }
            )
        }
        .frame(width: 164, height: 164)
    }
}