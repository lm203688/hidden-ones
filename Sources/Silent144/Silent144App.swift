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
    }
}

// MARK: - Campaign

struct MapListView: View {
    @ObservedObject var model: Silent144Model

    private let accent: Accent = .silent

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header

                ForEach(model.maps) { map in
                    row(for: map)
                }

                difficultyPicker
                    .padding(.top, 6)

                InstrumentButton(title: "Begin descent", subtitle: "\(model.selectedMap.name)  ·  \(model.difficulty.title)", accent: accent, enabled: true, filled: true) {
                    model.start()
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(alignment: .top) {
            LinearGradient(colors: [accent.color(0.12), .clear], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("SILENT 144")
                .font(Typo.label(11, weight: .semibold))
                .tracking(3.4)
                .foregroundStyle(accent.color)
            Text("One hundred and forty-four places go quiet at once.")
                .font(Typo.prose(13))
                .foregroundStyle(Palette.inkDim)
        }
        .padding(.bottom, 4)
    }

    private func row(for map: SilenceMap) -> some View {
        let unlocked = model.isUnlocked(map)
        let cleared = model.progress.cleared.contains(map.id)
        let best = model.progress.bestWave[map.id] ?? 0
        let selected = model.selectedMap.id == map.id

        return Button {
            model.select(map)
        } label: {
            HStack(spacing: 12) {
                Text(String(format: "%02d", map.id + 1))
                    .font(Typo.number(13))
                    .foregroundStyle(unlocked ? accent.color : Palette.inkFaint)
                    .frame(width: 26, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(map.name.uppercased())
                        .font(Typo.label(11, weight: .medium))
                        .tracking(1.4)
                        .foregroundStyle(unlocked ? Palette.ink : Palette.inkFaint)
                    Text(unlocked ? (cleared ? "cleared · best 20/20" : (best > 0 ? "best \(best)/20" : "untouched")) : "locked")
                        .font(Typo.number(9))
                        .foregroundStyle(Palette.inkFaint)
                }
                Spacer(minLength: 0)
                if selected && unlocked {
                    Rectangle().fill(accent.color).frame(width: 6, height: 6)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(selected && unlocked ? Palette.panelRaised : Palette.panel)
            .overlay(Rectangle().strokeBorder(selected && unlocked ? accent.color(0.6) : Palette.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
    }

    private var difficultyPicker: some View {
        HStack(spacing: 6) {
            ForEach(Difficulty.allCases, id: \.self) { level in
                let active = model.difficulty == level
                Button {
                    model.setDifficulty(level)
                    Haptics.shared.tick()
                } label: {
                    VStack(spacing: 2) {
                        Text(level.title.uppercased())
                            .font(Typo.label(10, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(active ? Palette.void : Palette.inkDim)
                        Text(String(format: "%.2fx", level.multiplier))
                            .font(Typo.number(8))
                            .foregroundStyle(active ? Palette.void.opacity(0.7) : Palette.inkFaint)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(active ? accent.color(0.9) : Palette.panel)
                    .overlay(Rectangle().strokeBorder(active ? accent.color : Palette.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }
}