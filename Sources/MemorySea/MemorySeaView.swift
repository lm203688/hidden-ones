import SwiftUI
import HiddenOnesKit
import MemorySeaCore

// MARK: - Root

struct MemorySeaRootView: View {
    @ObservedObject var model: MemorySeaAppModel

    var body: some View {
        ZStack {
            Palette.void.ignoresSafeArea()
            SeaBackdrop(previewMode: model.previewMode)
                .memoryFilmGrain(0.045)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            switch model.screen {
            case .title:
                MemoryTitleView(model: model)
            case .board:
                MemoryBoardView(model: model)
            case .archive:
                MemoryArchiveView(model: model)
            }
        }
    }
}

// MARK: - Backdrop

private struct SeaBackdrop: View {
    let previewMode: Bool
    @State private var start = Date()

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { context in
                let t = previewMode ? 3.4 : context.date.timeIntervalSince(start)
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(.sRGB, red: 0.025, green: 0.055, blue: 0.115, opacity: 1),
                            Color(.sRGB, red: 0.02, green: 0.03, blue: 0.06, opacity: 1),
                            Palette.void
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    Canvas { ctx, size in
                        let tf = CGFloat(t)
                        // Long refraction bands.
                        for band in 0..<8 {
                            let b = CGFloat(band)
                            let yBase = size.height * (0.18 + b * 0.085)
                            let amp = 12 + b * 3
                            var path = Path()
                            var step: CGFloat = 0
                            while step <= size.width + 12 {
                                let y = yBase
                                    + sin(step * 0.018 + tf * (0.35 + b * 0.03) + b) * amp
                                    + sin(step * 0.007 - tf * 0.2) * amp * 0.55
                                if step == 0 { path.move(to: CGPoint(x: step, y: y)) }
                                else { path.addLine(to: CGPoint(x: step, y: y)) }
                                step += 10
                            }
                            let op = 0.035 + (band % 3 == 0 ? 0.035 : 0.0)
                            ctx.stroke(path, with: .color(Accent.memory.color(op)), lineWidth: band % 2 == 0 ? 1.0 : 0.6)
                        }

                        // Suspended flecks of light.
                        for i in 0..<34 {
                            let fi = Double(i)
                            let fx = (sin(fi * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1.0).magnitude
                            let fy = (sin(fi * 78.233) * 12543.21).truncatingRemainder(dividingBy: 1.0).magnitude
                            let x = size.width * CGFloat(0.02 + fx * 0.96)
                            let drift = CGFloat(sin(Double(t) * (0.2 + fi * 0.013) + fi) * 12)
                            let y = size.height * CGFloat(fy) + drift
                            let r = CGFloat(0.7) + CGFloat(i % 4) * 0.35
                            let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                            ctx.fill(Path(ellipseIn: rect),
                                     with: .color(Accent.memory.color(0.08 + Double(i % 4) * 0.025)))
                        }

                        // A low tide line.
                        var tide = Path()
                        let ty = size.height * 0.82
                        tide.move(to: CGPoint(x: 0, y: ty))
                        tide.addCurve(to: CGPoint(x: size.width, y: ty - 18),
                                      control1: CGPoint(x: size.width * 0.33, y: ty + 30),
                                      control2: CGPoint(x: size.width * 0.66, y: ty - 46))
                        ctx.stroke(tide, with: .color(Accent.memory.color(0.10)), lineWidth: 1)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .memoryCaustics(0.12)
                }
            }
        }
    }

    private func unitWave(unit: Double) -> Double {
        0.5 + 0.5 * sin(unit * 9 + tdrift())
    }

    private func tdrift() -> Double { 0 }
}

// MARK: - Shared pieces

private struct SeaButton: View {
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
                        .font(Typo.label(8))
                        .tracking(0.8)
                        .opacity(0.72)
                }
            }
            .foregroundColor(primary ? Palette.void : Palette.ink)
            .frame(maxWidth: .infinity, minHeight: 46)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(primary ? Accent.memory.color(enabled ? 0.94 : 0.28)
                                  : Palette.panelRaised.opacity(enabled ? 0.9 : 0.4))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(primary ? Accent.memory.color(0.8) : Palette.hairline.opacity(0.85),
                            lineWidth: 0.8)
            )
            .opacity(enabled ? 1 : 0.55)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

private struct SeaRule: View {
    var body: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Accent.memory.color(0.55)).frame(height: 1)
            DiamondMark().fill(Accent.memory.color(0.9)).frame(width: 7, height: 7)
            Rectangle().fill(Accent.memory.color(0.55)).frame(height: 1)
        }
    }
}

private struct DiamondMark: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Title

private struct MemoryTitleView: View {
    @ObservedObject var model: MemorySeaAppModel

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 760
            VStack(spacing: compact ? 12 : 18) {
                Spacer(minLength: 4)

                Text("A HIDDEN ONES GAME")
                    .font(Typo.label(11, weight: .semibold))
                    .tracking(2.8)
                    .foregroundColor(Accent.memory.color(0.92))

                VStack(spacing: compact ? 2 : 6) {
                    Text("MEMORY")
                        .font(.system(size: compact ? 48 : 60, weight: .thin, design: .default))
                        .tracking(5)
                    Text("SEA")
                        .font(.system(size: compact ? 48 : 60, weight: .thin, design: .default))
                        .tracking(12)
                }
                .foregroundColor(Palette.ink)

                SeaRule()
                    .frame(maxWidth: 260)

                Text("Restore what the tide erased.")
                    .font(Typo.prose(compact ? 17 : 20, weight: .medium))
                    .foregroundColor(Palette.ink)

                Text("Merge recovered fragments, deliver them to the people who lost them, and bring forty erased memories back above the waterline.")
                    .font(Typo.prose(compact ? 13 : 14))
                    .foregroundColor(Palette.inkDim)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 340)

                Spacer(minLength: 4)

                HStack(spacing: 0) {
                    TitleStat(value: "120", label: "ORDERS")
                    TitleStatDivider()
                    TitleStat(value: "60", label: "FRAGMENTS")
                    TitleStatDivider()
                    TitleStat(value: "5", label: "CHAPTERS")
                }
                .padding(.vertical, 12)
                .frame(maxWidth: 380)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Palette.panel.opacity(0.82))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Palette.hairline.opacity(0.7), lineWidth: 0.7)
                )

                VStack(spacing: 10) {
                    if model.state.completedCount > 0 {
                        SeaButton(title: "CONTINUE",
                                  subtitle: "ORDER \(model.state.completedCount + 1) OF 120",
                                  primary: true) { model.begin() }
                    } else {
                        SeaButton(title: "ENTER THE WATER",
                                  subtitle: "NO TIMERS · NO ENERGY · 120 ORDERS",
                                  primary: true) { model.begin() }
                    }
                    SeaButton(title: "RECOVERED MEMORIES",
                              subtitle: "\(model.state.unlockedNarrativeCount) OF 40 PAGES",
                              primary: false) { model.showArchive() }
                }
                .frame(maxWidth: 380)

                Text("A work of fiction. No ads, no in-app purchases, no tracking.")
                    .font(Typo.label(8.5))
                    .foregroundColor(Palette.inkFaint)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 8)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct TitleStat: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 3) {
            Text(value).font(Typo.number(22, weight: .medium)).foregroundColor(Palette.ink)
            Text(label).font(Typo.label(8.5)).tracking(1.2).foregroundColor(Palette.inkFaint)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct TitleStatDivider: View {
    var body: some View {
        Rectangle().fill(Palette.hairline.opacity(0.7)).frame(width: 0.7, height: 28)
    }
}

// MARK: - Board

private struct MemoryBoardView: View {
    @ObservedObject var model: MemorySeaAppModel

    var body: some View {
        GeometryReader { geo in
            let wide = min(geo.size.width - 28, 620)
            VStack(spacing: 9) {
                boardHeader
                orderCard
                boardGrid
                actionBar
            }
            .padding(.horizontal, 14)
            .padding(.top, 4)
            .padding(.bottom, 8)
            .frame(width: wide)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var boardHeader: some View {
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
                    .font(Typo.label(11, weight: .semibold))
                    .tracking(1.2)
                    .foregroundColor(Accent.memory.color(0.95))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(model.chapter.subtitle)
                    .font(Typo.prose(10))
                    .foregroundColor(Palette.inkFaint)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button { model.showArchive() } label: {
                Text("ARCHIVE \(model.state.unlockedNarrativeCount)/40")
                    .font(Typo.label(9.5, weight: .medium))
                    .tracking(0.8)
                    .foregroundColor(Palette.inkDim)
                    .padding(.vertical, 7)
                    .padding(.horizontal, 8)
                    .background(RoundedRectangle(cornerRadius: 6).stroke(Palette.hairline.opacity(0.8), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
        }
    }

    private var orderCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let order = model.order {
                HStack(spacing: 6) {
                    Text("ORDER \(order.id + 1)/120")
                        .font(Typo.label(9.5, weight: .semibold))
                        .tracking(1.1)
                        .foregroundColor(Accent.memory.color(0.95))
                    Text("·")
                        .foregroundColor(Palette.inkFaint)
                    Text(order.client.uppercased())
                        .font(Typo.label(9.5, weight: .medium))
                        .tracking(1.0)
                        .foregroundColor(Palette.inkDim)
                    Spacer(minLength: 4)
                    Text("+\(order.reward) CLARITY")
                        .font(Typo.label(8.5))
                        .foregroundColor(Palette.inkFaint)
                }

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(order.title)
                        .font(Typo.prose(18, weight: .semibold))
                        .foregroundColor(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                    Spacer(minLength: 4)
                    Text("\(model.state.completedOrders(inChapter: order.chapter))/24")
                        .font(Typo.number(11))
                        .foregroundColor(Palette.inkFaint)
                }

                HStack(spacing: 7) {
                    ForEach(order.requirements, id: \.tier) { req in
                        let have = min(model.state.haveCount(tier: req.tier), req.count)
                        let spec = MemoryCatalog.fragment(req.tier)
                        HStack(spacing: 5) {
                            Text(spec.code)
                                .font(Typo.label(9, weight: .semibold))
                                .foregroundColor(Accent.memory.color(0.95))
                            Text(spec.name)
                                .font(Typo.prose(11, weight: .medium))
                                .foregroundColor(Palette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.66)
                            Spacer(minLength: 2)
                            Text("\(have)/\(req.count)")
                                .font(Typo.number(11, weight: .semibold))
                                .foregroundColor(have >= req.count ? Accent.memory.color(0.95) : Palette.inkDim)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Accent.memory.color(have >= req.count ? 0.13 : 0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .stroke(Accent.memory.color(have >= req.count ? 0.5 : 0.18), lineWidth: 0.7)
                        )
                    }
                }

                if let notice = model.notice {
                    HStack(spacing: 5) {
                        Circle().fill(Accent.memory.color(0.9)).frame(width: 4, height: 4)
                        Text(notice)
                            .font(Typo.label(9))
                            .foregroundColor(Palette.inkDim)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                    }
                    .transition(.opacity)
                }
            } else {
                Text("ALL 120 ORDERS DELIVERED")
                    .font(Typo.label(12, weight: .semibold))
                    .foregroundColor(Accent.memory.color(0.95))
                Text("The town remembers in order now. You can still read the recovered pages in the archive.")
                    .font(Typo.prose(13))
                    .foregroundColor(Palette.inkDim)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Palette.panel.opacity(0.9))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Accent.memory.color(0.22), lineWidth: 0.7)
        )
    }

    private var boardGrid: some View {
        GeometryReader { geo in
            let gap: CGFloat = 7
            let side = max(20, (geo.size.width - gap * 4) / 5)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: 5), spacing: gap) {
                ForEach(0..<MemoryCatalog.cellCount, id: \.self) { index in
                    MemoryTileView(
                        index: index,
                        tier: model.state.cells[index],
                        selected: model.selectedIndex == index,
                        ripple: model.ripple?.index == index ? model.ripple : nil,
                        previewMode: model.previewMode
                    )
                    .frame(height: side)
                    .contentShape(Rectangle())
                    .onTapGesture { model.tapCell(index) }
                }
            }
        }
        .aspectRatio(5.0 / 6.0, contentMode: .fit)
    }

    private var actionBar: some View {
        HStack(spacing: 8) {
            SeaButton(title: "TIDAL DRAW",
                      subtitle: model.state.emptyCellCount > 0 ? "FREE · UNLIMITED" : "BOARD FULL",
                      primary: false) {
                model.drawFromTide()
            }
            .frame(maxWidth: .infinity)

            SeaButton(title: "RELEASE",
                      subtitle: model.selectedIndex == nil ? "SELECT A TILE" : "RETURN TO WATER",
                      primary: false,
                      enabled: model.selectedIndex != nil) {
                model.releaseSelected()
            }
            .frame(maxWidth: .infinity)

            SeaButton(title: "DELIVER",
                      subtitle: model.canDeliverCurrent ? "ORDER READY" : "NEED FRAGMENTS",
                      primary: true,
                      enabled: model.canDeliverCurrent) {
                model.deliverCurrent()
            }
            .frame(maxWidth: .infinity)
        }
    }
}

private struct MemoryTileView: View {
    let index: Int
    let tier: Int?
    let selected: Bool
    let ripple: MemoryRipple?
    let previewMode: Bool

    var body: some View {
        ZStack {
            if let tier {
                let spec = MemoryCatalog.fragment(tier)
                let intensity = spec.depth
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Accent.memory.color(0.10 + intensity * 0.34),
                                Color(.sRGB, red: 0.055, green: 0.085, blue: 0.145, opacity: 0.97)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Accent.memory.color(0.05 + intensity * 0.12))
                    .blendMode(.plusLighter)

                BurntCorner()
                    .fill(Color(.sRGB, red: 0.42, green: 0.24, blue: 0.10, opacity: 0.55))
                    .frame(width: 15, height: 15)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 3) {
                        Text(spec.code)
                            .font(Typo.label(8, weight: .semibold))
                            .foregroundColor(Accent.memory.color(0.95))
                        Spacer(minLength: 0)
                        Text("\(tier)")
                            .font(Typo.number(7.5))
                            .foregroundColor(Palette.inkFaint)
                    }
                    Spacer(minLength: 1)
                    Text(spec.name)
                        .font(Typo.prose(12, weight: .semibold))
                        .foregroundColor(Palette.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                        .multilineTextAlignment(.leading)
                    Text(spec.note)
                        .font(.system(size: 7.5, weight: .regular, design: .serif))
                        .italic()
                        .foregroundColor(Palette.inkDim.opacity(0.9))
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 6)

                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(selected ? Accent.memory.color(1.0) : Accent.memory.color(0.20 + intensity * 0.25),
                            lineWidth: selected ? 2.0 : 0.7)
                if selected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Accent.memory.color(0.35), lineWidth: 5)
                        .blur(radius: 4)
                }
            } else {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(.sRGB, red: 0.04, green: 0.065, blue: 0.11, opacity: 0.55))
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Palette.hairline.opacity(0.48), style: StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                WaveGlyph()
                    .stroke(Accent.memory.color(0.22), lineWidth: 0.9)
                    .frame(width: 24, height: 10)
            }

            if let ripple, ripple.index == index {
                MemoryRippleMark(previewMode: previewMode, serial: ripple.serial)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tier.map { "\(MemoryCatalog.fragment($0).name), tier \($0)" } ?? "Empty water, cell \(index + 1)")
    }
}

private struct BurntCorner: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY),
                       control: CGPoint(x: rect.midX * 0.7, y: rect.midY * 0.8))
        p.closeSubpath()
        return p
    }
}

private struct WaveGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addCurve(to: CGPoint(x: rect.midX, y: rect.midY),
                   control1: CGPoint(x: rect.width * 0.18, y: rect.minY),
                   control2: CGPoint(x: rect.width * 0.32, y: rect.maxY))
        p.addCurve(to: CGPoint(x: rect.maxX, y: rect.midY),
                   control1: CGPoint(x: rect.width * 0.68, y: rect.minY),
                   control2: CGPoint(x: rect.width * 0.82, y: rect.maxY))
        return p
    }
}

private struct MemoryRippleMark: View {
    let previewMode: Bool
    let serial: Int
    @State private var expanded = false

    var body: some View {
        ZStack {
            if previewMode {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .stroke(Accent.memory.color(0.65 - Double(i) * 0.2), lineWidth: 1.4)
                        .scaleEffect(0.55 + Double(i) * 0.22)
                }
                Circle()
                    .fill(Accent.memory.color(0.16))
            } else {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .stroke(Accent.memory.color(0.8 - Double(i) * 0.25), lineWidth: 1.4)
                        .scaleEffect(expanded ? 1.5 : 0.45)
                        .opacity(expanded ? 0 : 1)
                        .animation(.easeOut(duration: 0.65).delay(Double(i) * 0.05), value: expanded)
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            if !previewMode { expanded = true }
        }
    }
}

// MARK: - Archive

private struct MemoryArchiveView: View {
    @ObservedObject var model: MemorySeaAppModel

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Button { model.begin() } label: {
                    Text("‹ BOARD")
                        .font(Typo.label(10, weight: .medium))
                        .foregroundColor(Palette.inkDim)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 8)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 1) {
                    Text("RECOVERED MEMORIES")
                        .font(Typo.label(12, weight: .semibold))
                        .tracking(1.5)
                        .foregroundColor(Accent.memory.color(0.95))
                    Text("\(model.state.unlockedNarrativeCount) of 40 pages restored · one page every three orders")
                        .font(Typo.prose(10))
                        .foregroundColor(Palette.inkFaint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 2)
                Button { model.showTitle() } label: {
                    Text("TITLE")
                        .font(Typo.label(9.5, weight: .medium))
                        .foregroundColor(Palette.inkDim)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 8)
                        .background(RoundedRectangle(cornerRadius: 6).stroke(Palette.hairline.opacity(0.8), lineWidth: 0.7))
                }
                .buttonStyle(.plain)
            }

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(MemoryCatalog.chapters, id: \.id) { chapter in
                        archiveChapter(chapter)
                    }
                }
                .padding(.bottom, 18)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func archiveChapter(_ chapter: MemoryChapter) -> some View {
        let entries = MemoryCatalog.narratives.filter { $0.chapter == chapter.id }
        let unlockedCount = entries.filter { model.state.unlockedNarratives.contains($0.id) }.count

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Text("CHAPTER \(chapter.numeral)")
                    .font(Typo.label(10, weight: .semibold))
                    .tracking(1.3)
                    .foregroundColor(Accent.memory.color(0.9))
                Rectangle().fill(Accent.memory.color(0.25)).frame(height: 0.7)
                Text("\(unlockedCount)/\(entries.count)")
                    .font(Typo.number(10))
                    .foregroundColor(Palette.inkFaint)
            }
            Text(chapter.title)
                .font(Typo.prose(19, weight: .semibold))
                .foregroundColor(Palette.ink)

            ForEach(entries, id: \.id) { entry in
                if model.state.unlockedNarratives.contains(entry.id) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Text(String(format: "PAGE %02d", entry.id + 1))
                                .font(Typo.label(8.5, weight: .semibold))
                                .foregroundColor(Accent.memory.color(0.9))
                            Spacer()
                            BurntMark()
                                .fill(Color(.sRGB, red: 0.42, green: 0.24, blue: 0.10, opacity: 0.55))
                                .frame(width: 11, height: 11)
                        }
                        Text(entry.title)
                            .font(Typo.prose(15, weight: .semibold))
                            .foregroundColor(Palette.ink)
                        Text(entry.body)
                            .font(Typo.prose(13))
                            .foregroundColor(Palette.inkDim)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(LinearGradient(colors: [Accent.memory.color(0.11), Palette.panel.opacity(0.85)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Accent.memory.color(0.24), lineWidth: 0.7)
                    )
                } else {
                    HStack(spacing: 8) {
                        Text(String(format: "PAGE %02d", entry.id + 1))
                            .font(Typo.label(8.5, weight: .semibold))
                            .foregroundColor(Palette.inkFaint)
                        Text("Still under the surface")
                            .font(.system(size: 12, weight: .regular, design: .serif))
                            .italic()
                            .foregroundColor(Palette.inkFaint)
                        Spacer()
                        WaveGlyph()
                            .stroke(Palette.hairline.opacity(0.9), lineWidth: 0.8)
                            .frame(width: 22, height: 9)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 7).stroke(Palette.hairline.opacity(0.45), style: StrokeStyle(lineWidth: 0.7, dash: [3, 3])))
                }
            }
        }
        .padding(.top, 4)
    }
}

private struct BurntMark: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY),
                       control: CGPoint(x: rect.midX * 0.7, y: rect.midY * 0.8))
        p.closeSubpath()
        return p
    }
}