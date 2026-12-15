import SwiftUI
import HiddenOnesKit
import Silent144Core

@main
struct Silent144App: App {
    @StateObject private var model = Silent144Model()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @ObservedObject var model: Silent144Model

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            if model.battle != nil {
                BattleView(model: model)
                    .transition(.opacity)
            } else {
                MapListView(model: model)
                    .transition(.opacity)
            }
        }
        .animation(Motion.settle, value: model.battle == nil)
        .onAppear(perform: handlePreviewArguments)
    }

    /// QA hook: CI launches the app with `--screen=campaign|battle|late` so the
    /// capture shows a live field or a worked-through campaign rather than an
    /// empty chart. The older `-previewBattle` flags still work.
    private func handlePreviewArguments() {
        let args = CommandLine.arguments
        let screen = args.first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")

        switch screen {
        case "campaign":
            seedCampaign()
        case "battle":
            openField(mapIndex: 0,
                      towers: [(2, .sonar), (4, .damper), (6, .resonator), (7, .sonar)],
                      waves: 2,
                      upgradeRounds: 1,
                      holdTicks: 90)
        case "late":
            seedCampaign()
            openField(mapIndex: 6,
                      towers: [(0, .sonar), (1, .resonator), (2, .damper), (3, .sonar),
                               (4, .sonar), (5, .resonator), (6, .damper), (7, .sonar)],
                      waves: 9,
                      upgradeRounds: 2,
                      holdTicks: 95)
        default:
            guard args.contains("-previewBattle"), model.battle == nil else { return }
            model.start()
            if args.contains("-withTowers") {
                #if DEBUG
                model.battle?.grantSilenceForPreview(300)
                #endif
                for (pad, kind) in [(2, TowerKind.sonar), (4, TowerKind.damper), (6, TowerKind.resonator)] {
                    model.place(pad: pad, kind: kind)
                }
            }
            if args.contains("-withWave") { model.nextWave() }
        }
    }

    private func seedCampaign() {
        #if DEBUG
        var seeded = Silent144Progress()
        seeded.unlockedMaps = 9
        seeded.cleared = [0, 1, 2, 3, 4, 5]
        seeded.bestWave = [6: 12, 7: 4, 8: 17]
        model.seedProgressForPreview(seeded)
        if model.maps.count > 6 { model.select(model.maps[6]) }
        model.setDifficulty(.signal)
        #endif
    }

    private func openField(mapIndex: Int,
                           towers: [(Int, TowerKind)],
                           waves: Int,
                           upgradeRounds: Int,
                           holdTicks: Int) {
        guard model.battle == nil else { return }
        if mapIndex < model.maps.count { model.select(model.maps[mapIndex]) }
        model.start()
        #if DEBUG
        model.battle?.grantSilenceForPreview(900)
        #endif
        for (pad, kind) in towers { model.place(pad: pad, kind: kind) }
        for _ in 0..<upgradeRounds {
            for tower in model.battle?.towers ?? [] { model.upgrade(towerID: tower.id) }
        }
        // Play the earlier waves at 10x so the capture lands mid-campaign, not on
        // wave one. The clock is the only thing spent; the field is real.
        for _ in 0..<waves {
            model.nextWave()
            for _ in 0..<260 {
                model.tick(0.1)
                holdFieldUp()
                if model.battle?.phase != .wave { break }
            }
        }
        // Leave the last wave running with a few contacts still on the road, so the
        // shot reads as a live field rather than an empty one.
        model.nextWave()
        for _ in 0..<holdTicks {
            model.tick(0.1)
            holdFieldUp()
        }
    }

    /// QA hook: a thin tower line would otherwise lose the field mid-capture and
    /// hand back a "signal lost" card instead of a battle. This tops the core up
    /// every frame so the shot stays inside a running wave.
    private func holdFieldUp() {
        #if DEBUG
        if let battle = model.battle, battle.integrity < 60, battle.phase == .wave {
            battle.grantIntegrityForPreview(90)
        }
        #endif
    }
}

// MARK: - Campaign chart

struct MapListView: View {
    @ObservedObject var model: Silent144Model

    private let accent: Accent = .silent

    var body: some View {
        VStack(spacing: 10) {
            header
                .padding(.horizontal, 18)
                .padding(.top, 10)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 6) {
                    ForEach(model.maps) { map in
                        row(for: map)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 6)
            }

            controls
                .padding(.horizontal, 18)
                .padding(.bottom, 6)
        }
        .background(alignment: .top) {
            LinearGradient(colors: [accent.color(0.10), .clear], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text("SILENT 144")
                    .font(Typo.label(11, weight: .semibold))
                    .tracking(3.4)
                    .foregroundStyle(accent.color)
                Spacer(minLength: 0)
                Text("12 MAPS · 20 WAVES")
                    .font(Typo.number(8))
                    .foregroundStyle(Palette.inkFaint)
            }
            Text("One hundred and forty-four places go quiet at once. Hold the route.")
                .font(Typo.prose(12.5))
                .foregroundStyle(Palette.inkDim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(for map: SilenceMap) -> some View {
        let unlocked = model.isUnlocked(map)
        let cleared = model.progress.cleared.contains(map.id)
        let best = model.progress.bestWave[map.id] ?? 0
        let selected = model.selectedMap.id == map.id

        return Button {
            model.select(map)
            Haptics.shared.tick()
        } label: {
            HStack(spacing: 10) {
                RouteGlyph(path: map.path, accent: accent, dimmed: !unlocked)
                    .frame(width: 42, height: 34)

                VStack(alignment: .leading, spacing: 1) {
                    Text(map.name.uppercased())
                        .font(Typo.label(10.5, weight: .medium))
                        .tracking(1.3)
                        .foregroundStyle(unlocked ? Palette.ink : Palette.inkFaint)
                    Text(unlocked ? (cleared ? "cleared  ·  20/20" : (best > 0 ? "best  \(best)/20" : "untouched")) : "locked")
                        .font(Typo.number(8.5))
                        .foregroundStyle(Palette.inkFaint)
                }

                Spacer(minLength: 0)

                Text(String(format: "%02d", map.id + 1))
                    .font(Typo.number(11))
                    .foregroundStyle(unlocked ? (selected ? accent.color : Palette.inkDim) : Palette.inkFaint)

                Rectangle()
                    .fill(selected && unlocked ? accent.color : .clear)
                    .frame(width: 5, height: 5)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(selected && unlocked ? Palette.panelRaised : Palette.panel)
            .overlay(Rectangle().strokeBorder(selected && unlocked ? accent.color(0.55) : Palette.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
    }

    private var controls: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(Difficulty.allCases, id: \.self) { level in
                    let active = model.difficulty == level
                    Button {
                        model.setDifficulty(level)
                        Haptics.shared.tick()
                    } label: {
                        VStack(spacing: 1) {
                            Text(level.title.uppercased())
                                .font(Typo.label(9, weight: .semibold))
                                .tracking(1.1)
                                .foregroundStyle(active ? Palette.void : Palette.inkDim)
                            Text(String(format: "%.2fx · %d core", level.multiplier, Int(level.integrity)))
                                .font(Typo.number(7))
                                .foregroundStyle(active ? Palette.void.opacity(0.72) : Palette.inkFaint)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(active ? accent.color(0.9) : Palette.panel)
                        .overlay(Rectangle().strokeBorder(active ? accent.color : Palette.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            InstrumentButton(title: "Begin descent",
                             subtitle: "\(model.selectedMap.name)  ·  \(model.difficulty.title)",
                             accent: accent,
                             enabled: true,
                             filled: true) {
                model.start()
            }
        }
    }
}

/// Miniature of the route: twelve maps need to look twelve different ways.
struct RouteGlyph: View {
    let path: PathGeometry
    let accent: Accent
    var dimmed: Bool = false

    var body: some View {
        Canvas { ctx, size in
            var line = Path()
            for (index, p) in path.points.enumerated() {
                let point = CGPoint(x: p.x * size.width, y: p.y * size.height)
                if index == 0 { line.move(to: point) } else { line.addLine(to: point) }
            }
            let tone = dimmed ? Palette.hairline : accent.color(0.75)
            ctx.stroke(line, with: .color(tone), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            let ends = [path.points.first, path.points.last].compactMap { $0 }
            for end in ends {
                let p = CGPoint(x: end.x * size.width, y: end.y * size.height)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 1.8, y: p.y - 1.8, width: 3.6, height: 3.6)),
                         with: .color(dimmed ? Palette.hairline : accent.color))
            }
        }
        .padding(3)
        .overlay(Rectangle().strokeBorder(Palette.hairline.opacity(0.6), lineWidth: 0.75))
    }
}