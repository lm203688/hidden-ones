import SwiftUI
import Combine
import HiddenOnesKit
import TinnitusCore

// MARK: - Root

struct TinnitusRootView: View {
    @ObservedObject var model: TinnitusAppModel
    private let accent: Accent = .tinnitus

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            switch model.screen {
            case .title:
                TinnitusTitleView(model: model)
            case .play:
                TinnitusPlayView(model: model)
            case .free:
                TinnitusFreeView(model: model)
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Title

struct TinnitusTitleView: View {
    @ObservedObject var model: TinnitusAppModel
    private let accent: Accent = .tinnitus

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            GridBackground(accent: accent)
                .ignoresSafeArea()
                .opacity(0.75)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    Text("The ear is not broken. It is filling in a shape.")
                        .font(Typo.prose(15))
                        .foregroundStyle(Palette.inkDim)
                    difficultyRow
                    ForEach(0..<TinnitusCatalog.actCount, id: \.self) { act in
                        actCard(act)
                    }
                    InstrumentButton(
                        title: "Continue",
                        subtitle: continueSubtitle,
                        accent: accent,
                        enabled: true,
                        filled: true
                    ) {
                        model.continueRun()
                    }
                    InstrumentButton(
                        title: "Free shaping",
                        subtitle: model.progress.freeModeUnlocked
                            ? "Shape a tone, stack ten steps, export 30 s"
                            : "Clear all forty on Murmur to open the instrument",
                        accent: accent,
                        enabled: model.progress.freeModeUnlocked
                    ) {
                        model.openFree()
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
            Text("TINNITUS")
                .font(Typo.label(11, weight: .semibold))
                .tracking(3.4)
                .foregroundStyle(accent.color)
            Rectangle().fill(Palette.hairline).frame(width: 18, height: 1)
            Text("THE HIDDEN ONES")
                .font(Typo.label(9))
                .tracking(1.8)
                .foregroundStyle(Palette.inkFaint)
            Spacer(minLength: 0)
            Text("\(model.progress.cleared.count) CLEARED")
                .font(Typo.label(9))
                .foregroundStyle(Palette.inkFaint)
        }
    }

    private var difficultyRow: some View {
        HStack(spacing: 6) {
            ForEach(TinnitusDifficulty.allCases, id: \.self) { d in
                Button {
                    model.setDifficulty(d)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(d.title.uppercased())
                            .font(Typo.label(10, weight: .semibold))
                            .tracking(1.4)
                            .foregroundStyle(model.difficulty == d ? Palette.void : accent.color)
                        Text("need \(String(format: "%.2f", d.passThreshold))")
                            .font(Typo.label(8))
                            .foregroundStyle(model.difficulty == d ? Palette.void.opacity(0.75) : Palette.inkFaint)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(model.difficulty == d ? accent.color(0.92) : Palette.panelRaised)
                    .overlay(Rectangle().strokeBorder(model.difficulty == d ? accent.color : Palette.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var continueSubtitle: String {
        let done = model.progress.totalCleared(model.difficulty)
        return "\(model.difficulty.title) · \(done)/40 segments hold"
    }

    private func actCard(_ act: Int) -> some View {
        let cleared = (0..<TinnitusCatalog.segmentsPerAct).filter { model.progress.isCleared(model.difficulty, act, $0) }.count
        return InstrumentPanel(accent: accent) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("ACT \(act + 1)")
                        .font(Typo.label(9, weight: .semibold))
                        .tracking(1.6)
                        .foregroundStyle(accent.color)
                    Text(TinnitusCatalog.actNames[act].uppercased())
                        .font(Typo.label(10, weight: .medium))
                        .tracking(1.2)
                        .foregroundStyle(Palette.ink)
                    Spacer(minLength: 0)
                    Text("\(cleared)/10")
                        .font(Typo.label(9))
                        .foregroundStyle(Palette.inkFaint)
                }
                HStack(spacing: 5) {
                    ForEach(0..<TinnitusCatalog.segmentsPerAct, id: \.self) { seg in
                        dot(act: act, seg: seg)
                    }
                }
            }
        }
    }

    private func dot(act: Int, seg: Int) -> some View {
        let unlocked = model.progress.isUnlocked(model.difficulty, act, seg)
        let isCleared = model.progress.isCleared(model.difficulty, act, seg)
        let stars = model.progress.stars(model.difficulty, act, seg)
        return Button {
            model.open(act: act, segment: seg)
        } label: {
            VStack(spacing: 2) {
                Text("\(seg + 1)")
                    .font(Typo.number(10, weight: .semibold))
                    .foregroundStyle(isCleared ? Palette.void : (unlocked ? accent.color : Palette.inkFaint.opacity(0.6)))
                Rectangle()
                    .fill(stars >= 2 ? Palette.void.opacity(0.85) : Palette.void.opacity(0.0))
                    .frame(width: 8, height: 2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(isCleared ? accent.color(0.88) : Palette.panelRaised)
            .overlay(Rectangle().strokeBorder(unlocked ? accent.color(0.7) : Palette.hairline, lineWidth: 1))
            .opacity(unlocked ? 1 : 0.55)
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Two traces share one oscilloscope. Turn five knobs until yours sits on top of the ringing in your head. The score is the overlap of the two waves, not a beat clock.")
                .font(Typo.prose(12))
                .foregroundStyle(Palette.inkFaint)
            Text("Headphones make the ear honest. A Hidden Ones game · full screen, offline, no ads, no purchases.")
                .font(Typo.label(8))
                .tracking(1.0)
                .foregroundStyle(Palette.inkFaint.opacity(0.8))
        }
        .padding(.top, 4)
    }
}

// MARK: - Play

struct TinnitusPlayView: View {
    @ObservedObject var model: TinnitusAppModel
    private let accent: Accent = .tinnitus
    private let beat = Timer.publish(every: 0.6, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            GridBackground(accent: accent)
                .ignoresSafeArea()
                .opacity(0.45)

            GeometryReader { geo in
                VStack(alignment: .leading, spacing: 10) {
                    topBar
                    TinnitusScopeView(target: model.target, attempt: model.attempt, grid: model.grid, accent: accent)
                        .frame(height: min(210, max(110, geo.size.height * 0.22)))
                    meterBlock
                    VStack(spacing: 5) {
                        ForEach(TinnitusKnob.allCases) { knob in
                            knobRow(knob)
                        }
                    }
                    Spacer(minLength: 0)
                    actions
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 14)
            }

            if model.showingResult, let score = model.lastScore {
                resultOverlay(score)
            }
        }
        .filmGrain(0.045)
        .onAppear {
            Haptics.shared.prepare()
            model.beginAudition()
        }
        .onDisappear {
            model.endAudition()
        }
        .onReceive(beat) { _ in
            if !model.showingResult {
                Haptics.shared.tick(intensity: 0.2)
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Button {
                model.showTitle()
            } label: {
                Text("‹ ACTS")
                    .font(Typo.label(10, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(accent.color)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            Text("ACT \(model.act + 1) · \(TinnitusCatalog.actNames[model.act].uppercased())")
                .font(Typo.label(9))
                .tracking(1.4)
                .foregroundStyle(Palette.inkDim)
            Spacer(minLength: 0)
            Text(String(format: "%02d/10", model.segmentIndex + 1))
                .font(Typo.number(12))
                .foregroundStyle(accent.color)
        }
    }

    private var meterBlock: some View {
        let sim = model.liveScore.similarity
        let good = model.liveScore.passed
        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("OVERLAP")
                    .font(Typo.label(10))
                    .tracking(1.8)
                    .foregroundStyle(Palette.inkFaint)
                Text(String(format: "%.3f", sim))
                    .font(Typo.number(22, weight: .semibold))
                    .foregroundStyle(good ? accent.color : Palette.ink)
                    .contentTransition(.numericText())
                Spacer(minLength: 0)
                Text(String(format: "NEED %.2f", model.threshold))
                    .font(Typo.label(9))
                    .foregroundStyle(good ? accent.color : Palette.inkFaint)
            }
            PulsedBar(value: sim, accent: accent, height: 5)
            HStack {
                Text("DISTORTION \(String(format: "%.0f%%", model.distortion * 100))")
                    .font(Typo.label(8))
                    .tracking(1.2)
                    .foregroundStyle(good ? accent.color : Palette.warning)
                Spacer(minLength: 0)
                Text(model.auditionTarget ? "HEARING: TARGET" : "HEARING: YOURS")
                    .font(Typo.label(8))
                    .tracking(1.2)
                    .foregroundStyle(Palette.inkFaint)
            }
        }
    }

    private func knobRow(_ knob: TinnitusKnob) -> some View {
        let g = model.grid
        let v = model.value(knob, of: model.attempt)
        let maxV = model.steps(knob, grid: g) - 1
        return TinnitusKnobRow(
            title: knob.title,
            blurb: knob.blurb,
            valueText: model.valueText(knob, of: model.attempt),
            accent: accent,
            canDecrease: v > 0,
            canIncrease: v < maxV,
            onMinus: { model.step(knob, by: -1) },
            onPlus: { model.step(knob, by: 1) }
        )
    }

    private var actions: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Button {
                    model.toggleAuditionTarget()
                } label: {
                    Text(model.auditionTarget ? "HEARING TARGET" : "HEAR TARGET")
                        .font(Typo.label(10, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(model.auditionTarget ? Palette.void : accent.color)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .background(model.auditionTarget ? accent.color(0.92) : Palette.panelRaised)
                        .overlay(Rectangle().strokeBorder(accent.color(0.55), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    model.resetAttempt()
                } label: {
                    Text("RESET")
                        .font(Typo.label(10, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(Palette.inkDim)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(Palette.panelRaised)
                        .overlay(Rectangle().strokeBorder(Palette.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            InstrumentButton(title: "Hold the shape", subtitle: "Judge this waveform", accent: accent, enabled: true, filled: true) {
                model.submit()
            }
        }
    }

    private func resultOverlay(_ score: TinnitusScore) -> some View {
        ZStack {
            Palette.void.opacity(0.82).ignoresSafeArea()
            VStack(spacing: 12) {
                Text(score.passed ? "THE TRACES LOCK" : "STILL OUT OF PHASE")
                    .font(Typo.label(12, weight: .semibold))
                    .tracking(2.4)
                    .foregroundStyle(score.passed ? accent.color : Palette.warning)
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: i < score.stars ? "star.fill" : "star")
                            .font(.system(size: 24, weight: .regular))
                            .foregroundStyle(i < score.stars ? accent.color : Palette.inkFaint)
                    }
                }
                Text(String(format: "OVERLAP %.3f · NEEDED %.2f", score.similarity, model.threshold))
                    .font(Typo.number(12))
                    .foregroundStyle(Palette.inkDim)
                if !score.passed {
                    Text(TinnitusCatalog.hint(target: model.target, attempt: model.attempt, grid: model.grid))
                        .font(Typo.prose(13))
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                } else {
                    Text(score.stars == 3
                         ? "Both traces sit exactly on top of each other."
                         : "Close enough to hold. There is still a cleaner match in it.")
                        .font(Typo.prose(13))
                        .foregroundStyle(Palette.inkDim)
                        .multilineTextAlignment(.center)
                }
                if score.passed {
                    InstrumentButton(title: "Next segment", subtitle: "Keep the ear tuned", accent: accent, enabled: true, filled: true) {
                        model.next()
                    }
                    Button("Tune it again") {
                        model.retry()
                    }
                    .font(Typo.label(10))
                    .foregroundStyle(inkDimOrAccent)
                } else {
                    InstrumentButton(title: "Tune again", subtitle: "Nothing is lost by missing", accent: accent, enabled: true, filled: true) {
                        model.retry()
                    }
                }
                Button("Back to the acts") {
                    model.showTitle()
                }
                .font(Typo.label(10))
                .foregroundStyle(Palette.inkFaint)
            }
            .padding(22)
            .frame(maxWidth: 350)
            .background(Palette.panel)
            .overlay(Rectangle().strokeBorder((score.passed ? accent.color : Palette.warning).opacity(0.6), lineWidth: 1))
            .padding(22)
        }
    }

    private var inkDimOrAccent: Color {
        Palette.inkDim
    }
}

// MARK: - Free shaping

struct TinnitusFreeView: View {
    @ObservedObject var model: TinnitusAppModel
    private let accent: Accent = .tinnitus
    private let beat = Timer.publish(every: 0.6, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            GridBackground(accent: accent)
                .ignoresSafeArea()
                .opacity(0.45)
            GeometryReader { geo in
                VStack(alignment: .leading, spacing: 10) {
                    topBar
                    TinnitusScopeView(target: nil, attempt: model.attempt, grid: TinnitusGrid.precise, accent: accent)
                        .frame(height: min(190, max(100, geo.size.height * 0.20)))
                    VStack(spacing: 5) {
                        ForEach(TinnitusKnob.allCases) { knob in
                            knobRow(knob)
                        }
                    }
                    stepsStrip
                    Spacer(minLength: 0)
                    actions
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 14)
            }
        }
        .filmGrain(0.045)
        .onAppear {
            Haptics.shared.prepare()
            model.beginAudition()
        }
        .onDisappear {
            model.endAudition()
        }
        .onReceive(beat) { _ in
            Haptics.shared.tick(intensity: 0.18)
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Button {
                model.showTitle()
            } label: {
                Text("‹ ACTS")
                    .font(Typo.label(10, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(accent.color)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            Text("FREE SHAPING")
                .font(Typo.label(10, weight: .semibold))
                .tracking(2.0)
                .foregroundStyle(Palette.ink)
            Spacer(minLength: 0)
            Button {
                model.randomiseAttempt()
            } label: {
                Text("VARY")
                    .font(Typo.label(9, weight: .semibold))
                    .foregroundStyle(accent.color)
            }
            .buttonStyle(.plain)
        }
    }

    private func knobRow(_ knob: TinnitusKnob) -> some View {
        let g = TinnitusGrid.precise
        let v = model.value(knob, of: model.attempt)
        let maxV = model.steps(knob, grid: g) - 1
        return TinnitusKnobRow(
            title: knob.title,
            blurb: knob.blurb,
            valueText: model.valueText(knob, of: model.attempt),
            accent: accent,
            canDecrease: v > 0,
            canIncrease: v < maxV,
            onMinus: { model.step(knob, by: -1) },
            onPlus: { model.step(knob, by: 1) }
        )
    }

    private var stepsStrip: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("SKETCH · \(model.composition.count)/10 STEPS")
                    .font(Typo.label(9))
                    .tracking(1.4)
                    .foregroundStyle(Palette.inkFaint)
                Spacer(minLength: 0)
                if !model.composition.isEmpty {
                    Button {
                        model.clearComposition()
                    } label: {
                        Text("CLEAR")
                            .font(Typo.label(9))
                            .foregroundStyle(Palette.inkDim)
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack(spacing: 4) {
                ForEach(0..<10, id: \.self) { i in
                    Rectangle()
                        .fill(i < model.composition.count ? accent.color(0.85) : Palette.panelRaised)
                        .frame(height: 18)
                        .overlay(Rectangle().strokeBorder(i == model.composition.count ? accent.color(0.7) : Palette.hairline, lineWidth: 1))
                }
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 6) {
            InstrumentButton(
                title: "Capture step",
                subtitle: model.composition.count < 10 ? "Adds this tone to the 30-second sketch" : "Sketch is full",
                accent: accent,
                enabled: model.composition.count < 10,
                filled: true
            ) {
                model.captureStep()
            }
            HStack(spacing: 8) {
                InstrumentButton(
                    title: "Export WAV",
                    subtitle: "30 s · mono 22 kHz",
                    accent: accent,
                    enabled: !model.composition.isEmpty
                ) {
                    model.exportComposition()
                }
                if let url = model.exportedFile {
                    ShareLink(item: url) {
                        Text("SHARE")
                            .font(Typo.label(10, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(Palette.void)
                            .padding(.horizontal, 16)
                            .frame(height: 58)
                            .background(accent.color(0.92))
                            .overlay(Rectangle().strokeBorder(accent.color, lineWidth: 1))
                    }
                }
            }
        }
    }
}

// MARK: - Oscilloscope

struct TinnitusScopeView: View {
    let target: TinnitusParams?
    let attempt: TinnitusParams
    let grid: TinnitusGrid
    let accent: Accent

    var body: some View {
        Canvas { ctx, size in
            let mid = size.height / 2
            let amp = size.height * 0.40

            var axis = Path()
            axis.move(to: CGPoint(x: 0, y: mid))
            axis.addLine(to: CGPoint(x: size.width, y: mid))
            ctx.stroke(axis, with: .color(Palette.hairline.opacity(0.55)), lineWidth: 1)

            var bars = Path()
            for i in 1..<8 {
                let x = size.width * CGFloat(i) / 8
                bars.move(to: CGPoint(x: x, y: 0))
                bars.addLine(to: CGPoint(x: x, y: size.height))
            }
            ctx.stroke(bars, with: .color(Palette.hairline.opacity(0.22)), lineWidth: 0.5)

            func trace(_ samples: [Double]) -> Path {
                var path = Path()
                guard samples.count > 1 else { return path }
                var first = true
                var i = 0
                while i < samples.count {
                    let x = size.width * CGFloat(i) / CGFloat(samples.count - 1)
                    let y = mid - CGFloat(samples[i]) * amp
                    let p = CGPoint(x: x, y: y)
                    if first { path.move(to: p); first = false } else { path.addLine(to: p) }
                    i += 4
                }
                return path
            }

            if let target {
                let targetSamples = TinnitusWave.render(target, grid: grid)
                ctx.stroke(trace(targetSamples), with: .color(accent.color(0.42)), lineWidth: 1.2)
            }
            let attemptSamples = TinnitusWave.render(attempt, grid: grid)
            ctx.stroke(trace(attemptSamples), with: .color(accent.color(0.95)), lineWidth: 2.2)
        }
        .background(Palette.panel)
        .overlay(Rectangle().strokeBorder(Palette.hairline, lineWidth: 1))
        .overlay(alignment: .topLeading) {
            Text(target == nil ? "YOUR TRACE" : "TRACE = RINGING · BRIGHT = YOURS")
                .font(Typo.label(8))
                .tracking(1.2)
                .foregroundStyle(Palette.inkFaint)
                .padding(6)
        }
    }
}

// MARK: - Knob row

struct TinnitusKnobRow: View {
    let title: String
    let blurb: String
    let valueText: String
    let accent: Accent
    let canDecrease: Bool
    let canIncrease: Bool
    let onMinus: () -> Void
    let onPlus: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title.uppercased())
                    .font(Typo.label(10, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(Palette.ink)
                Text(blurb)
                    .font(Typo.label(8))
                    .foregroundStyle(Palette.inkFaint)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            stepButton("\u{2212}", enabled: canDecrease, action: onMinus)
            Text(valueText)
                .font(Typo.number(14, weight: .semibold))
                .foregroundStyle(accent.color)
                .frame(width: 44)
                .multilineTextAlignment(.center)
            stepButton("+", enabled: canIncrease, action: onPlus)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Palette.panel)
        .overlay(Rectangle().strokeBorder(Palette.hairline, lineWidth: 1))
    }

    private func stepButton(_ glyph: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(glyph)
                .font(Typo.number(18, weight: .semibold))
                .frame(width: 40, height: 34)
                .foregroundStyle(enabled ? accent.color : Palette.inkFaint.opacity(0.45))
                .background(Palette.panelRaised)
                .overlay(Rectangle().strokeBorder(enabled ? accent.color(0.6) : Palette.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}