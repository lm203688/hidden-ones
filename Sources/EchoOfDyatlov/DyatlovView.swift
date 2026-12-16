import SwiftUI
import HiddenOnesKit
import DyatlovCore

// MARK: - Root

struct DyatlovRootView: View {
    @ObservedObject var model: DyatlovAppModel

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            IceBackdrop(previewMode: model.previewMode)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            switch model.screen {
            case .title:
                DyatlovTitleView(model: model)
            case .file:
                DyatlovFileView(model: model)
            case .deduce:
                DyatlovDeduceView(model: model)
            }

            if model.showingSolved {
                DyatlovSolvedOverlay(model: model)
                    .transition(.opacity)
            }
        }
        .dyatlovFilmGrain(0.045)
    }
}

// MARK: - Backdrop

private struct IceBackdrop: View {
    let previewMode: Bool
    @State private var start = Date()

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { context in
                let t = previewMode ? 2.6 : context.date.timeIntervalSince(start)
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(.sRGB, red: 0.035, green: 0.070, blue: 0.115, opacity: 1),
                            Color(.sRGB, red: 0.025, green: 0.038, blue: 0.062, opacity: 1),
                            Palette.void
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    Canvas { ctx, size in
                        let tf = CGFloat(t)
                        // Topographic contour lines across the slope.
                        for i in 0..<7 {
                            let fi = CGFloat(i)
                            let y0 = size.height * (0.12 + fi * 0.085)
                            var p = Path()
                            p.move(to: CGPoint(x: 0, y: y0))
                            var x: CGFloat = 0
                            while x <= size.width + 10 {
                                let jitter = sin(x * 0.014 + fi * 1.9) * 14 + sin(x * 0.032 - fi) * 5
                                p.addLine(to: CGPoint(x: x, y: y0 + jitter + tf * 0.15))
                                x += 16
                            }
                            ctx.stroke(p, with: .color(Accent.dyatlov.color(0.055)), lineWidth: 0.8)
                        }

                        // Drifting ice specks.
                        for i in 0..<44 {
                            let fi = Double(i)
                            let fx = (sin(fi * 17.13) * 9342.1).truncatingRemainder(dividingBy: 1.0).magnitude
                            let fy = (sin(fi * 43.77) * 7213.7).truncatingRemainder(dividingBy: 1.0).magnitude
                            let speed = 8.0 + Double(i % 5) * 3.0
                            let yUnit = (fy + Double(t) * speed / Double(max(size.height, 1)))
                                .truncatingRemainder(dividingBy: 1.0)
                            let x = size.width * CGFloat(fx) + CGFloat(sin(Double(t) * 0.4 + fi) * 9)
                            let y = size.height * CGFloat(yUnit)
                            let r = CGFloat(0.6) + CGFloat(i % 3) * 0.35
                            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                     with: .color(Accent.dyatlov.color(0.10 + Double(i % 4) * 0.03)))
                        }

                        // Diagonal ridge line.
                        var ridge = Path()
                        ridge.move(to: CGPoint(x: 0, y: size.height * 0.28))
                        ridge.addLine(to: CGPoint(x: size.width, y: size.height * 0.44))
                        ctx.stroke(ridge, with: .color(Accent.dyatlov.color(0.07)), lineWidth: 1)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .frostVeil(0.10)
                }
            }
        }
    }
}

// MARK: - Shared controls

private struct DyatlovButton: View {
    let title: String
    var subtitle: String? = nil
    var primary: Bool = false
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(title)
                    .font(Typo.label(12, weight: .semibold))
                    .tracking(1.4)
                if let subtitle {
                    Text(subtitle)
                        .font(Typo.label(8.5))
                        .tracking(0.8)
                        .opacity(0.72)
                }
            }
            .foregroundColor(primary ? Palette.void : Palette.ink)
            .frame(maxWidth: .infinity, minHeight: 46)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(primary ? Accent.dyatlov.color(enabled ? 0.95 : 0.28)
                                  : Palette.panelRaised.opacity(enabled ? 0.9 : 0.4))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(primary ? Accent.dyatlov.color(0.85) : Palette.hairline.opacity(0.85), lineWidth: 0.8)
            )
            .opacity(enabled ? 1 : 0.55)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

private struct DyatlovRule: View {
    var body: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Accent.dyatlov.color(0.5)).frame(height: 0.8)
            TickMark().stroke(Accent.dyatlov.color(0.9), lineWidth: 1).frame(width: 8, height: 8)
            Rectangle().fill(Accent.dyatlov.color(0.5)).frame(height: 0.8)
        }
    }
}

private struct TickMark: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

// MARK: - Tent cross-section illustration

private struct TentCrossSection: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Canvas { ctx, size in
                    let w = size.width
                    let h = size.height
                    let groundY = h * 0.82

                    // Background contour ridges.
                    for i in 0..<4 {
                        let fi = CGFloat(i)
                        var ridge = Path()
                        ridge.move(to: CGPoint(x: 0, y: h * (0.18 + fi * 0.13)))
                        ridge.addCurve(to: CGPoint(x: w, y: h * (0.10 + fi * 0.15)),
                                       control1: CGPoint(x: w * 0.28, y: h * (0.08 + fi * 0.13)),
                                       control2: CGPoint(x: w * 0.68, y: h * (0.27 + fi * 0.12)))
                        ctx.stroke(ridge, with: .color(Accent.dyatlov.color(0.11)), lineWidth: 0.8)
                    }

                    // Ground line.
                    var ground = Path()
                    ground.move(to: CGPoint(x: w * 0.04, y: groundY))
                    ground.addLine(to: CGPoint(x: w * 0.96, y: groundY))
                    ctx.stroke(ground, with: .color(Accent.dyatlov.color(0.5)), lineWidth: 1)

                    // Tent: outer canvas, inner lining and centre pole.
                    let apex = CGPoint(x: w * 0.5, y: h * 0.12)
                    let left = CGPoint(x: w * 0.13, y: groundY)
                    let right = CGPoint(x: w * 0.87, y: groundY)
                    var outline = Path()
                    outline.move(to: left)
                    outline.addLine(to: apex)
                    outline.addLine(to: right)
                    ctx.stroke(outline, with: .color(Accent.dyatlov.color(0.8)), lineWidth: 1.4)

                    var inner = Path()
                    inner.move(to: CGPoint(x: w * 0.22, y: groundY))
                    inner.addLine(to: CGPoint(x: w * 0.5, y: h * 0.22))
                    inner.addLine(to: CGPoint(x: w * 0.78, y: groundY))
                    ctx.stroke(inner, with: .color(Accent.dyatlov.color(0.26)), lineWidth: 0.8)

                    var pole = Path()
                    pole.move(to: CGPoint(x: w * 0.5, y: h * 0.12))
                    pole.addLine(to: CGPoint(x: w * 0.5, y: groundY))
                    ctx.stroke(pole, with: .color(Accent.dyatlov.color(0.42)), lineWidth: 0.9)

                    // Door flap, cut open.
                    var flap = Path()
                    flap.move(to: CGPoint(x: w * 0.42, y: groundY))
                    flap.addQuadCurve(to: CGPoint(x: w * 0.5, y: h * 0.44),
                                      control: CGPoint(x: w * 0.37, y: h * 0.55))
                    ctx.stroke(flap, with: .color(Accent.dyatlov.color(0.55)), lineWidth: 1)

                    // Nine figures, reduced to ticks along the floor.
                    for i in 0..<9 {
                        let x = w * (0.25 + CGFloat(i) * 0.0625)
                        let tall = CGFloat(6 + (i % 3) * 2)
                        var figure = Path()
                        figure.addRoundedRect(in: CGRect(x: x - 1.6, y: groundY - tall, width: 3.2, height: tall), cornerSize: CGSize(width: 1.6, height: 1.6))
                        ctx.fill(figure, with: .color(Accent.dyatlov.color(0.55 + Double(i % 3) * 0.1)))
                    }

                    // Snow surface and drifting grain.
                    var snow = Path()
                    snow.move(to: CGPoint(x: w * 0.04, y: groundY + 6))
                    snow.addCurve(to: CGPoint(x: w * 0.96, y: groundY + 6),
                                  control1: CGPoint(x: w * 0.34, y: groundY + 18),
                                  control2: CGPoint(x: w * 0.68, y: groundY - 2))
                    ctx.stroke(snow, with: .color(Accent.dyatlov.color(0.16)), lineWidth: 0.8)

                    for i in 0..<26 {
                        let fi = Double(i)
                        let fx = (sin(fi * 31.7) * 8172.3).truncatingRemainder(dividingBy: 1.0).magnitude
                        let fy = (sin(fi * 11.3) * 3391.7).truncatingRemainder(dividingBy: 1.0).magnitude
                        let x = w * CGFloat(fx)
                        let y = h * CGFloat(0.28 + fy * 0.5)
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.3, height: 1.3)),
                                 with: .color(Accent.dyatlov.color(0.22)))
                    }

                    // Cut line across the canvas.
                    var cut = Path()
                    cut.move(to: CGPoint(x: w * 0.72, y: groundY - 8))
                    cut.addLine(to: CGPoint(x: w * 0.58, y: h * 0.4))
                    ctx.stroke(cut, with: .color(Palette.warning.opacity(0.55)),
                               style: StrokeStyle(lineWidth: 0.9, dash: [3, 2]))
                }

                VStack {
                    HStack {
                        Text("CAMP 1079 · SECTION")
                            .font(Typo.label(8))
                            .tracking(1.3)
                            .foregroundColor(Accent.dyatlov.color(0.75))
                        Spacer()
                        Text("N 59°26′ · E 59°27′")
                            .font(Typo.label(8))
                            .tracking(0.8)
                            .foregroundColor(Palette.inkFaint)
                    }
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
        }
    }
}

// MARK: - Title

private struct DyatlovTitleView: View {
    @ObservedObject var model: DyatlovAppModel

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 720
            VStack(spacing: compact ? 7 : 11) {
                Spacer(minLength: 2)

                Text("A HIDDEN ONES GAME")
                    .font(Typo.label(10.5, weight: .semibold))
                    .tracking(2.6)
                    .foregroundColor(Accent.dyatlov.color(0.92))

                VStack(spacing: compact ? 0 : 2) {
                    Text("ECHO OF")
                        .font(.system(size: compact ? 31 : 39, weight: .thin, design: .default))
                        .tracking(6)
                        .foregroundColor(Palette.inkDim)
                    Text("DYATLOV")
                        .font(.system(size: compact ? 44 : 53, weight: .thin, design: .default))
                        .tracking(compact ? 6 : 9)
                        .foregroundColor(Palette.ink)
                }

                DyatlovRule()
                    .frame(maxWidth: 250)

                Text("Nine shadows. One frozen night.")
                    .font(Typo.prose(compact ? 16 : 19, weight: .medium))
                    .foregroundColor(Palette.ink)

                Text("Twelve frozen scenes. Read the evidence, weigh the contradictions, and fill one table: WHO, WHEN, WHY.")
                    .font(Typo.prose(compact ? 12 : 13))
                    .foregroundColor(Palette.inkDim)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2.5)
                    .frame(maxWidth: 340)

                TentCrossSection()
                    .frame(maxWidth: 400)
                    .frame(height: compact ? 126 : 176)
                    .padding(.vertical, 1)

                HStack(spacing: 0) {
                    TitleMetric(value: "12", label: "CASES")
                    MetricDivider()
                    TitleMetric(value: "3", label: "CHAPTERS")
                    MetricDivider()
                    TitleMetric(value: "9", label: "WITNESSES")
                }
                .padding(.vertical, 8)
                .frame(maxWidth: 370)
                .background(RoundedRectangle(cornerRadius: 8).fill(Palette.panel.opacity(0.82)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Palette.hairline.opacity(0.7), lineWidth: 0.7))

                VStack(spacing: 8) {
                    if model.state.solvedCount > 0 {
                        let next = model.state.nextUnlockedUnsolvedCase() ?? 0
                        DyatlovButton(title: "CONTINUE THE FILE",
                                      subtitle: "CASE \(String(format: "%02d", next + 1)) OF 12 · \(model.state.solvedCount) CLOSED",
                                      primary: true) { model.enterGame() }
                    } else {
                        DyatlovButton(title: "OPEN CASE 01",
                                      subtitle: "READ-ONLY DEDUCTION · NO TIMERS",
                                      primary: true) { model.enterGame() }
                    }
                }
                .frame(maxWidth: 370)

                Text("Inspired by the 1959 Dyatlov Pass incident. All characters and events are fictional. No ads, no in-app purchases.")
                    .font(Typo.label(8))
                    .foregroundColor(Palette.inkFaint)
                    .multilineTextAlignment(.center)
                    .lineSpacing(1.5)
                    .frame(maxWidth: 340)

                Spacer(minLength: 2)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 6)
            .frame(maxWidth: 580)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct TitleMetric: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(Typo.number(20, weight: .medium)).foregroundColor(Palette.ink)
            Text(label).font(Typo.label(8)).tracking(1.2).foregroundColor(Palette.inkFaint)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct MetricDivider: View {
    var body: some View {
        Rectangle().fill(Palette.hairline.opacity(0.7)).frame(width: 0.7, height: 26)
    }
}

// MARK: - Case file

private struct DyatlovFileView: View {
    @ObservedObject var model: DyatlovAppModel

    var body: some View {
        let spec = model.spec
        let progress = model.progress

        GeometryReader { geo in
            VStack(spacing: 8) {
                fileTopBar(spec: spec, progress: progress)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 9) {
                        caseHeader(spec: spec, progress: progress)

                        if spec.isSynthesis {
                            synthesisCard(spec: spec)
                        }

                        sectionHeader(title: "SCENE EVIDENCE",
                                      detail: "\(spec.evidenceClues.count) items · read the ruled-out cells")

                        ForEach(spec.evidenceClues, id: \.id) { clue in
                            ClueCard(clue: clue,
                                     index: (spec.evidenceClues.firstIndex(of: clue) ?? 0) + 1)
                        }

                        sectionHeader(title: "WITNESS STATEMENTS",
                                      detail: "\(spec.testimonyClues.count) of nine expedition members")

                        ForEach(spec.testimonyClues, id: \.id) { clue in
                            ClueCard(clue: clue,
                                     index: (spec.testimonyClues.firstIndex(of: clue) ?? 0) + 1)
                        }

                        Text("Fictional reconstruction · inspired by the 1959 Dyatlov Pass incident.")
                            .font(Typo.label(8))
                            .foregroundColor(Palette.inkFaint)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 3)
                    }
                    .padding(.bottom, 10)
                }

                fileBottomBar(spec: spec, progress: progress)
            }
            .padding(.horizontal, 14)
            .padding(.top, 2)
            .padding(.bottom, 6)
            .frame(width: min(geo.size.width - 28, 700))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func fileTopBar(spec: DyatlovCaseSpec, progress: CaseProgress) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Button { model.showTitle() } label: {
                Text("‹ TITLE")
                    .font(Typo.label(10, weight: .medium))
                    .foregroundColor(Palette.inkDim)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text("CHAPTER \(model.chapter.numeral) · \(model.chapter.title.uppercased())")
                    .font(Typo.label(10.5, weight: .semibold))
                    .tracking(1.1)
                    .foregroundColor(Accent.dyatlov.color(0.95))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(model.chapter.subtitle)
                    .font(Typo.prose(10))
                    .foregroundColor(Palette.inkFaint)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 1) {
                Text("\(spec.label) / 12")
                    .font(Typo.label(9.5, weight: .medium))
                    .foregroundColor(Palette.inkDim)
                Text("\(model.state.solvedCount) CLOSED")
                    .font(Typo.label(8))
                    .foregroundColor(Palette.inkFaint)
            }
        }
    }

    private func caseHeader(spec: DyatlovCaseSpec, progress: CaseProgress) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Text(spec.label)
                    .font(Typo.label(9.5, weight: .semibold))
                    .tracking(1.3)
                    .foregroundColor(Accent.dyatlov.color(0.95))
                Text("·")
                    .foregroundColor(Palette.inkFaint)
                Text(spec.location.uppercased())
                    .font(Typo.label(8.5))
                    .tracking(0.8)
                    .foregroundColor(Palette.inkDim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                if progress.solved {
                    Text("CLOSED")
                        .font(Typo.label(8, weight: .semibold))
                        .tracking(1.0)
                        .foregroundColor(Palette.void)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Accent.dyatlov.color(0.95)))
                }
            }

            Text(spec.title)
                .font(Typo.prose(23, weight: .semibold))
                .foregroundColor(Palette.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.75)

            Text(spec.summary)
                .font(Typo.prose(13))
                .foregroundColor(Palette.inkDim)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if progress.solved {
                HStack(spacing: 6) {
                    TickMark().stroke(Accent.dyatlov.color(0.85), lineWidth: 1).frame(width: 7, height: 7)
                    Text("SOLUTION RECORDED · \(progress.mistakes) MISJUDGEMENTS · \(progress.hintsUsed) HINTS")
                        .font(Typo.label(8))
                        .tracking(0.7)
                        .foregroundColor(Accent.dyatlov.color(0.8))
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(LinearGradient(colors: [Accent.dyatlov.color(0.10), Palette.panel.opacity(0.92)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Accent.dyatlov.color(0.26), lineWidth: 0.7)
        )
    }

    private func synthesisCard(spec: DyatlovCaseSpec) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Text("Σ")
                .font(Typo.number(18, weight: .medium))
                .foregroundColor(Accent.dyatlov.color(0.95))
                .frame(width: 28, height: 28)
                .background(Circle().stroke(Accent.dyatlov.color(0.5), lineWidth: 0.9))
            VStack(alignment: .leading, spacing: 3) {
                Text("SYNTHESIS · FILES 01–10")
                    .font(Typo.label(9, weight: .semibold))
                    .tracking(1.1)
                    .foregroundColor(Accent.dyatlov.color(0.92))
                Text("This reconstruction draws on every earlier scene. The ten field files share one timeline; read them together before filling the table.")
                    .font(Typo.prose(12))
                    .foregroundColor(Palette.inkDim)
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Accent.dyatlov.color(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Accent.dyatlov.color(0.35), lineWidth: 0.7))
    }

    private func sectionHeader(title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(title)
                .font(Typo.label(10, weight: .semibold))
                .tracking(1.4)
                .foregroundColor(Accent.dyatlov.color(0.95))
            Rectangle().fill(Accent.dyatlov.color(0.24)).frame(height: 0.7)
            Text(detail)
                .font(Typo.label(8))
                .foregroundColor(Palette.inkFaint)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .padding(.top, 2)
    }

    private func fileBottomBar(spec: DyatlovCaseSpec, progress: CaseProgress) -> some View {
        HStack(spacing: 8) {
            if progress.solved {
                if let next = model.state.nextUnlockedUnsolvedCase() {
                    DyatlovButton(title: "NEXT FILE",
                                  subtitle: "CASE \(String(format: "%02d", next + 1)) OF 12",
                                  primary: true) { model.nextCase() }
                } else {
                    DyatlovButton(title: "ALL FILES CLOSED",
                                  subtitle: "RETURN TO TITLE",
                                  primary: true) { model.showTitle() }
                }
            } else {
                DyatlovButton(title: "OPEN DEDUCTION TABLE",
                              subtitle: "WHO · WHEN · WHY",
                              primary: true) { model.openDeduction() }
            }
        }
    }
}

private struct ClueCard: View {
    let clue: DyatlovClue
    let index: Int

    private var witnessMark: String? {
        guard clue.kind == .testimony else { return nil }
        return DyatlovCatalog.people.first { $0.name == clue.source }?.mark
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            badge

            VStack(alignment: .leading, spacing: 4) {
                Text(clue.title)
                    .font(Typo.prose(14.5, weight: .semibold))
                    .foregroundColor(Palette.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(clue.detail)
                    .font(Typo.prose(12.5))
                    .foregroundColor(Palette.inkDim)
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
                if !clue.rulesOut.isEmpty {
                    Text("RULES OUT  " + clue.rulesOut.map { DyatlovCatalog.clueRuleLine($0) }.joined(separator: "  ·  "))
                        .font(Typo.label(8))
                        .tracking(0.2)
                        .foregroundColor(Accent.dyatlov.color(0.78))
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Palette.panel.opacity(0.88))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Palette.hairline.opacity(0.6), lineWidth: 0.7)
        )
    }

    @ViewBuilder
    private var badge: some View {
        if let mark = witnessMark {
            Text(mark)
                .font(Typo.label(9, weight: .semibold))
                .foregroundColor(Accent.dyatlov.color(0.95))
                .frame(width: 28, height: 28)
                .background(Circle().fill(Accent.dyatlov.color(0.12)))
                .overlay(Circle().stroke(Accent.dyatlov.color(0.5), lineWidth: 0.8))
        } else {
            Text(String(format: "%02d", index))
                .font(Typo.number(10, weight: .semibold))
                .foregroundColor(Accent.dyatlov.color(0.95))
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 5).fill(Accent.dyatlov.color(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Accent.dyatlov.color(0.42), lineWidth: 0.8))
        }
    }
}

// MARK: - Deduction table

private struct DyatlovDeduceView: View {
    @ObservedObject var model: DyatlovAppModel

    var body: some View {
        let spec = model.spec
        let progress = model.progress

        GeometryReader { geo in
            VStack(spacing: 8) {
                HStack(alignment: .center, spacing: 8) {
                    Button { model.backToFile() } label: {
                        Text("‹ FILE")
                            .font(Typo.label(10, weight: .medium))
                            .foregroundColor(Palette.inkDim)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 8)
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 1) {
                        Text("DEDUCTION TABLE")
                            .font(Typo.label(11, weight: .semibold))
                            .tracking(1.4)
                            .foregroundColor(Accent.dyatlov.color(0.95))
                        Text("\(spec.label) · \(spec.title)")
                            .font(Typo.prose(11))
                            .foregroundColor(Palette.inkFaint)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Text("\(progress.mistakes) MISJUDGEMENTS · \(progress.hintsUsed) HINTS")
                        .font(Typo.label(8))
                        .foregroundColor(Palette.inkFaint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 9) {
                        DeductionLedger(progress: progress)

                        AxisPicker(axis: .who, progress: progress, solved: progress.solved) { value in
                            model.select(value, axis: .who)
                        }
                        AxisPicker(axis: .time, progress: progress, solved: progress.solved) { value in
                            model.select(value, axis: .time)
                        }
                        AxisPicker(axis: .why, progress: progress, solved: progress.solved) { value in
                            model.select(value, axis: .why)
                        }
                    }
                    .padding(.bottom, 4)
                }

                messagePanel

                HStack(spacing: 8) {
                    DyatlovButton(title: "ASK FOR A HINT",
                                  subtitle: "ONE CELL · CERTAINLY WRONG",
                                  primary: false,
                                  enabled: !progress.solved) {
                        model.askForHint()
                    }
                    DyatlovButton(title: "SUBMIT DEDUCTION",
                                  subtitle: progress.solved ? "CASE CLOSED" : "CHECK ALL THREE CELLS",
                                  primary: true,
                                  enabled: !progress.solved) {
                        model.submit()
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 2)
            .padding(.bottom, 6)
            .frame(width: min(geo.size.width - 28, 720))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var messagePanel: some View {
        HStack(alignment: .top, spacing: 7) {
            TickMark()
                .stroke(Accent.dyatlov.color(0.9), lineWidth: 1)
                .frame(width: 7, height: 7)
                .padding(.top, 3)
            Text(model.message ?? "Select one WHO, one WHEN, one WHY. Wrong submissions are recorded, never penalised.")
                .font(Typo.label(9.5))
                .foregroundColor(model.lastHint != nil && model.message != nil ? Accent.dyatlov.color(0.95) : Palette.inkDim)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 7).fill(Palette.panel.opacity(0.85)))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Accent.dyatlov.color(0.22), lineWidth: 0.7))
    }
}

private struct DeductionLedger: View {
    let progress: CaseProgress

    var body: some View {
        ZStack {
            Canvas { ctx, size in
                let y = size.height * 0.5
                var line = Path()
                line.move(to: CGPoint(x: size.width * 0.16, y: y))
                line.addLine(to: CGPoint(x: size.width * 0.84, y: y))
                ctx.stroke(line, with: .color(Accent.dyatlov.color(0.35)), style: StrokeStyle(lineWidth: 0.8, dash: [4, 3]))
                for x in [size.width * 0.16, size.width * 0.5, size.width * 0.84] {
                    var node = Path()
                    node.move(to: CGPoint(x: x, y: y - 4))
                    node.addLine(to: CGPoint(x: x + 4, y: y))
                    node.addLine(to: CGPoint(x: x, y: y + 4))
                    node.addLine(to: CGPoint(x: x - 4, y: y))
                    node.closeSubpath()
                    ctx.fill(node, with: .color(Accent.dyatlov.color(0.85)))
                }
            }

            HStack(spacing: 8) {
                ForEach(DyatlovAxis.allCases, id: \.rawValue) { axis in
                    let selected = progress.selection(for: axis)
                    VStack(spacing: 2) {
                        Text(axis.title)
                            .font(Typo.label(8.5, weight: .semibold))
                            .tracking(1.2)
                            .foregroundColor(Accent.dyatlov.color(0.9))
                        Text(selected.map { DyatlovCatalog.label(axis: axis, index: $0) } ?? "—")
                            .font(Typo.prose(13, weight: .semibold))
                            .foregroundColor(selected == nil ? Palette.inkFaint : Palette.ink)
                            .lineLimit(2)
                            .minimumScaleFactor(0.62)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, minHeight: 62)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Palette.panel.opacity(0.92)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(selected == nil ? Palette.hairline.opacity(0.7) : Accent.dyatlov.color(0.62),
                                    lineWidth: selected == nil ? 0.7 : 1.0)
                    )
                }
            }
            .padding(.horizontal, 2)
        }
        .frame(height: 68)
    }
}

private struct AxisPicker: View {
    let axis: DyatlovAxis
    let progress: CaseProgress
    let solved: Bool
    let onSelect: (Int) -> Void

    private var columnCount: Int {
        switch axis {
        case .who: return 3
        case .time, .why: return 2
        }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 5), count: columnCount)
    }

    var body: some View {
        let count = DyatlovCatalog.optionCount(for: axis)
        let excluded = progress.ruledOut(for: axis)
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(axis.title)
                    .font(Typo.label(9.5, weight: .semibold))
                    .tracking(1.3)
                    .foregroundColor(Accent.dyatlov.color(0.92))
                Text(axis.prompt)
                    .font(Typo.prose(10.5))
                    .foregroundColor(Palette.inkFaint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 2)
                if let selected = progress.selection(for: axis) {
                    Text("LOCKED ON \(DyatlovCatalog.label(axis: axis, index: selected).uppercased())")
                        .font(Typo.label(7.5))
                        .foregroundColor(Accent.dyatlov.color(0.75))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }

            LazyVGrid(columns: columns, spacing: 5) {
                ForEach(0..<count, id: \.self) { index in
                    OptionChip(
                        axis: axis,
                        index: index,
                        selected: progress.selection(for: axis) == index,
                        excluded: excluded.contains(index),
                        disabled: solved
                    ) {
                        onSelect(index)
                    }
                }
            }
        }
        .padding(9)
        .background(RoundedRectangle(cornerRadius: 9).fill(Palette.panel.opacity(0.62)))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Palette.hairline.opacity(0.5), lineWidth: 0.7))
    }
}

private struct OptionChip: View {
    let axis: DyatlovAxis
    let index: Int
    let selected: Bool
    let excluded: Bool
    let disabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if axis == .who {
                    let person = DyatlovCatalog.people[index]
                    Text(person.mark)
                        .font(Typo.label(7.5, weight: .semibold))
                        .foregroundColor(selected ? Palette.void : Accent.dyatlov.color(0.9))
                        .frame(width: 20, height: 20)
                        .background(
                            Circle().fill(selected ? Accent.dyatlov.color(0.95) : Accent.dyatlov.color(0.12))
                        )
                    VStack(alignment: .leading, spacing: 1) {
                        Text(person.name)
                            .font(Typo.prose(11.5, weight: .semibold))
                            .foregroundColor(selected ? Palette.ink : Palette.inkDim)
                            .strikethrough(excluded)
                            .lineLimit(1)
                            .minimumScaleFactor(0.62)
                        Text(person.role)
                            .font(Typo.label(6.8))
                            .foregroundColor(Palette.inkFaint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(DyatlovCatalog.label(axis: axis, index: index))
                            .font(axis == .time ? Typo.label(9, weight: .semibold) : Typo.prose(11.5, weight: .semibold))
                            .foregroundColor(selected ? Palette.ink : Palette.inkDim)
                            .strikethrough(excluded)
                            .lineLimit(1)
                            .minimumScaleFactor(0.62)
                        if axis == .why, index >= 0, index < DyatlovCatalog.causes.count {
                            Text(DyatlovCatalog.causes[index].detail)
                                .font(.system(size: 8, weight: .regular, design: .serif))
                                .foregroundColor(Palette.inkFaint)
                                .lineLimit(2)
                                .minimumScaleFactor(0.65)
                                .multilineTextAlignment(.leading)
                        } else if axis == .time, index >= 0, index < DyatlovCatalog.times.count {
                            Text(DyatlovCatalog.times[index].detail)
                                .font(.system(size: 8, weight: .regular, design: .serif))
                                .foregroundColor(Palette.inkFaint)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 0)
                if excluded {
                    Text("×")
                        .font(Typo.label(11, weight: .semibold))
                        .foregroundColor(Palette.warning.opacity(0.85))
                } else if selected {
                    TickMark()
                        .stroke(Accent.dyatlov.color(0.95), lineWidth: 1.2)
                        .frame(width: 7, height: 7)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(selected ? Accent.dyatlov.color(0.18) : Palette.panelRaised.opacity(0.62))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(selected ? Accent.dyatlov.color(0.9) : Palette.hairline.opacity(0.55),
                            lineWidth: selected ? 1.1 : 0.6)
            )
            .opacity(excluded ? 0.46 : 1)
        }
        .buttonStyle(.plain)
        .disabled(disabled || excluded)
    }
}

// MARK: - Solved overlay

private struct DyatlovSolvedOverlay: View {
    @ObservedObject var model: DyatlovAppModel

    var body: some View {
        let spec = model.spec
        let next = model.state.nextUnlockedUnsolvedCase()

        ZStack {
            Palette.void.opacity(0.84).ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 12) {
                    Text("CASE CLOSED")
                        .font(Typo.label(11, weight: .semibold))
                        .tracking(2.8)
                        .foregroundColor(Accent.dyatlov.color(0.95))

                    Text(spec.label)
                        .font(Typo.label(9.5))
                        .tracking(1.4)
                        .foregroundColor(Palette.inkFaint)

                    Text(spec.title)
                        .font(Typo.prose(27, weight: .semibold))
                        .foregroundColor(Palette.ink)
                        .multilineTextAlignment(.center)

                    DyatlovRule()
                        .frame(width: 180)

                    Text(spec.epilogue)
                        .font(Typo.prose(14.5))
                        .foregroundColor(Palette.inkDim)
                        .lineSpacing(4)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 0) {
                        OverlayMetric(value: "\(model.state.solvedCount)", label: "OF 12 CLOSED")
                        MetricDivider()
                        OverlayMetric(value: "\(model.progress.mistakes)", label: "MISJUDGEMENTS")
                        MetricDivider()
                        OverlayMetric(value: "\(model.progress.hintsUsed)", label: "HINTS")
                    }
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Palette.panel.opacity(0.85)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(Palette.hairline.opacity(0.7), lineWidth: 0.7))

                    VStack(spacing: 8) {
                        if let next {
                            DyatlovButton(title: "NEXT FILE",
                                          subtitle: "CASE \(String(format: "%02d", next + 1)) OF 12",
                                          primary: true) { model.nextCase() }
                        } else {
                            DyatlovButton(title: "ALL TWELVE FILES CLOSED",
                                          subtitle: "RETURN TO TITLE",
                                          primary: true) { model.nextCase() }
                        }
                        DyatlovButton(title: "BACK TO CASE FILE",
                                      primary: false) { model.closeSolved() }
                    }
                }
                .padding(22)
                .frame(maxWidth: 430)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Palette.panel.opacity(0.98))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Accent.dyatlov.color(0.45), lineWidth: 0.9)
                )
                .padding(.horizontal, 20)
                .padding(.vertical, 28)
            }
        }
    }
}

private struct OverlayMetric: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(Typo.number(18, weight: .medium)).foregroundColor(Palette.ink)
            Text(label).font(Typo.label(7)).tracking(0.8).foregroundColor(Palette.inkFaint).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }
}