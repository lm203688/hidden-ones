import SwiftUI
import HiddenOnesKit
import CoreEchoCore

struct CoreEchoView: View {
    @ObservedObject var model: CoreEchoModel

    private let accent: Accent = .core
    private let ticker = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    @State private var ventLock: Double = 0
    @State private var showComplete = false

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()

            LinearGradient(
                colors: [accent.color(0.16), accent.color(0.03), .clear],
                startPoint: .top,
                endPoint: .center
            )
            .ignoresSafeArea()

            GridBackground(accent: accent)
                .ignoresSafeArea()
                .opacity(0.9)

            VStack(alignment: .leading, spacing: 10) {
                header
                depthBlock
                shaft
                upgrades
                controls
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 18)

            if showComplete { completeCard.transition(.opacity) }
        }
        .filmGrain(0.055)
        .onAppear {
            Haptics.shared.prepare()
            ResonanceSynth.shared.start()
            syncAudio()
        }
        .onDisappear {
            model.save()
            ResonanceSynth.shared.stop()
        }
        .onReceive(ticker) { _ in
            model.tick(1.0 / 30.0)
            if ventLock > 0 { ventLock = max(0, ventLock - 1.0 / 30.0) }
            syncAudio()
            if model.isComplete && !showComplete {
                withAnimation(Motion.settle) { showComplete = true }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            Text("CORE ECHO")
                .font(Typo.label(11, weight: .semibold))
                .tracking(3.4)
                .foregroundStyle(accent.color)
            Rectangle().fill(Palette.hairline).frame(width: 18, height: 1)
            Text("THE HIDDEN ONES")
                .font(Typo.label(9))
                .tracking(1.8)
                .foregroundStyle(Palette.inkFaint)
            Spacer(minLength: 0)
            Text("RUN \(model.state.runs)")
                .font(Typo.label(9))
                .tracking(1.2)
                .foregroundStyle(Palette.inkFaint)
        }
    }

    // MARK: - Depth

    private var depthBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("DEPTH")
                .font(Typo.label(10))
                .tracking(2)
                .foregroundStyle(Palette.inkFaint)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(Int(model.state.depth))")
                    .font(Typo.readout(44, weight: .light))
                    .monospacedDigit()
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText())
                Text("M")
                    .font(Typo.label(12))
                    .foregroundStyle(Palette.inkDim)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 3) {
                    Text(abbr(model.state.resonance))
                        .font(Typo.number(20))
                        .foregroundStyle(accent.color)
                        .contentTransition(.numericText())
                    Text("RESONANCE")
                        .font(Typo.label(8))
                        .tracking(1.6)
                        .foregroundStyle(Palette.inkFaint)
                }
                .frame(width: 96, alignment: .trailing)
            }

            HStack(spacing: 8) {
                Text(model.bandName.uppercased())
                    .font(Typo.label(10, weight: .medium))
                    .tracking(1.4)
                    .foregroundStyle(Palette.inkDim)
                Spacer(minLength: 0)
                Text("BAND \(String(format: "%02d", model.bandIndex + 1))/12")
                    .font(Typo.label(9))
                    .foregroundStyle(Palette.inkFaint)
            }
            .padding(.top, 2)
        }
    }

    // MARK: - Shaft

    private var strataLayers: [StrataCrossSection.Layer] {
        CoreEchoConfig.bandNames.enumerated().map { index, name in
            // Irregular thicknesses read as real rock, a uniform grid reads as UI.
            let weight = 1.0 + Double((index * 7) % 5) * 0.22
            return StrataCrossSection.Layer(id: index, name: name, weight: weight)
        }
    }

    private var shaft: some View {
        VStack(alignment: .leading, spacing: 8) {
            StrataCrossSection(
                layers: strataLayers,
                accent: accent,
                progress: model.depth01,
                nodesClaimed: model.state.claimedNodes,
                nodeCount: CoreEchoConfig.nodeCount,
                heat: model.state.heat,
                activeIndex: model.bandIndex,
                majorGridlines: 6
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, 4)

            HStack {
                Text("\(model.state.claimedNodes)/\(CoreEchoConfig.nodeCount) NODES OPEN")
                    .font(Typo.label(8))
                    .tracking(1.2)
                    .foregroundStyle(Palette.inkFaint)
                Spacer()
                Text("\(Int(model.depth01 * 100))%")
                    .font(Typo.label(8))
                    .foregroundStyle(Palette.inkFaint)
            }

            heatRow
        }
        .layoutPriority(1)
    }

    private var heatRow: some View {
        HStack(spacing: 10) {
            Text("HEAT")
                .font(Typo.label(9))
                .tracking(1.4)
                .foregroundStyle(model.state.heat > 0.75 ? Palette.warning : Palette.inkFaint)
            PulsedBar(value: model.state.heat,
                      accent: model.state.heat > 0.75 ? .mound : accent,
                      height: 3)
            Text(String(format: "%02d", Int(model.state.heat * 100)))
                .font(Typo.number(10))
                .foregroundStyle(model.state.heat > 0.75 ? Palette.warning : Palette.inkDim)
        }
    }

    // MARK: - Upgrades

    private var upgrades: some View {
        VStack(spacing: 6) {
            ForEach(CoreEchoTrack.allCases, id: \.self) { track in
                InstrumentButton(
                    title: "\(track.title)  ·  LV \(model.level(of: track))",
                    subtitle: "\(Int(model.cost(for: track))) R  —  \(track.detail)",
                    accent: accent,
                    enabled: model.canBuy(track)
                ) {
                    model.buy(track)
                }
            }
        }
    }

    // MARK: - Controls

    private var controls: some View {
        HStack(spacing: 8) {
            drillPad
            VStack(spacing: 6) {
                InstrumentButton(
                    title: "VENT",
                    subtitle: ventLock > 0 ? "LOCKED" : "CLEAR HEAT",
                    accent: accent,
                    enabled: ventLock == 0 && model.state.heat > 0.02
                ) {
                    model.vent()
                    ventLock = 1.2
                }
                .frame(height: 46)
            }
            .frame(width: 118)
        }
        .frame(height: 104)
    }

    private var drillPad: some View {
        ZStack {
            Rectangle()
                .fill(model.drilling ? accent.color(0.92) : Palette.panelRaised)
            Rectangle()
                .strokeBorder(model.drilling ? accent.color : accent.color(0.45), lineWidth: 1)
            VStack(spacing: 4) {
                Text(model.isComplete ? "CORE REACHED" : (model.drilling ? "DRILLING" : "HOLD TO DRILL"))
                    .font(Typo.label(13, weight: .semibold))
                    .tracking(2.2)
                    .foregroundStyle(model.drilling ? Palette.void : accent.color)
                Text(String(format: "%.1f m/s", model.drillRate + model.rigRate))
                    .font(Typo.number(11))
                    .foregroundStyle(model.drilling ? Palette.void.opacity(0.75) : Palette.inkDim)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !model.drilling && !model.isComplete { model.setDrilling(true) }
                }
                .onEnded { _ in model.setDrilling(false) }
        )
        .animation(Motion.snap, value: model.drilling)
    }

    // MARK: - Completion

    private var completeCard: some View {
        VStack(spacing: 14) {
            Text("6800 M")
                .font(Typo.number(34, weight: .light))
                .foregroundStyle(accent.color)
            Text("The rig is standing in the listening room. Everything above is a recording of this floor.")
                .font(Typo.prose(14))
                .foregroundStyle(Palette.inkDim)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)
            InstrumentButton(title: "Recalibrate", subtitle: "Insight +\(model.state.insight + 1)  ·  +15% output", accent: accent, enabled: true, filled: true) {
                model.recalibrate()
                withAnimation(Motion.settle) { showComplete = false }
            }
            Button("Stay at the core") {
                withAnimation(Motion.settle) { showComplete = false }
            }
            .font(Typo.label(10))
            .foregroundStyle(Palette.inkFaint)
        }
        .padding(22)
        .frame(maxWidth: 340)
        .background(Palette.panel)
        .overlay(Rectangle().strokeBorder(accent.color(0.5), lineWidth: 1))
        .padding(28)
    }

    // MARK: - Helpers

    private func syncAudio() {
        ResonanceSynth.shared.setDepth(model.depth01,
                                       heat: model.state.heat,
                                       energy: model.drilling ? 1 : 0.25)
    }

    private func abbr(_ v: Double) -> String {
        if v >= 1_000_000 { return String(format: "%.2fM", v / 1_000_000) }
        if v >= 1_000 { return String(format: "%.1fK", v / 1_000) }
        return String(format: "%.0f", v)
    }
}