import SwiftUI

/// The shared instrument chrome: hairline panels with corner ticks, ruler
/// scales, and readouts in tabular monospaced digits. Ten games, one body.
public struct InstrumentPanel<Content: View>: View {
    let accent: Accent
    let content: Content

    public init(accent: Accent, @ViewBuilder content: () -> Content) {
        self.accent = accent
        self.content = content()
    }

    public var body: some View {
        content
            .padding(14)
            .background(Palette.panel)
            .overlay(
                Rectangle().strokeBorder(Palette.hairline, lineWidth: 1)
            )
            .overlay(alignment: .topLeading) { cornerTick }.overlay(alignment: .topTrailing) { cornerTick }
            .overlay(alignment: .bottomLeading) { cornerTick }.overlay(alignment: .bottomTrailing) { cornerTick }
    }

    private var cornerTick: some View {
        Path { p in
            p.move(to: CGPoint(x: 0, y: 9))
            p.addLine(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: 9, y: 0))
        }
        .stroke(accent.color(0.85), lineWidth: 1)
        .frame(width: 9, height: 9)
        .padding(3)
    }
}

/// A label above a value, the way an instrument prints its channel name.
public struct Readout: View {
    let label: String
    let value: String
    var accent: Accent?
    var valueSize: CGFloat = 30

    public init(label: String, value: String, accent: Accent? = nil, valueSize: CGFloat = 30) {
        self.label = label
        self.value = value
        self.accent = accent
        self.valueSize = valueSize
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(Typo.label(10))
                .tracking(1.6)
                .foregroundStyle(Palette.inkFaint)
            Text(value)
                .font(Typo.number(valueSize))
                .foregroundStyle(accent?.color ?? Palette.ink)
                .contentTransition(.numericText())
                .monospacedDigit()
        }
    }
}

/// Ruler scale used behind meters; drawn, not an image.
public struct Ruler: View {
    var ticks: Int = 40
    var accent: Accent
    var highlighted: Double = 0

    public init(ticks: Int = 40, accent: Accent, highlighted: Double = 0) {
        self.ticks = ticks
        self.accent = accent
        self.highlighted = highlighted
    }

    public var body: some View {
        Canvas { ctx, size in
            let step = size.width / CGFloat(max(ticks - 1, 1))
            for i in 0..<ticks {
                let x = CGFloat(i) * step
                let major = i % 5 == 0
                let h: CGFloat = major ? 8 : 4
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height - h))
                path.addLine(to: CGPoint(x: x, y: size.height))
                ctx.stroke(path, with: .color(Palette.hairline.opacity(major ? 0.9 : 0.5)), lineWidth: 1)
            }
            let markerX = CGFloat(min(max(highlighted, 0), 1)) * size.width
            var marker = Path()
            marker.move(to: CGPoint(x: markerX, y: 0))
            marker.addLine(to: CGPoint(x: markerX, y: size.height))
            ctx.stroke(marker, with: .color(accent.color(0.9)), lineWidth: 1.5)
        }
    }
}

/// Faint engineering grid. Three layers at different opacities give the panel
/// the parallax feel without any bitmap.
public struct GridBackground: View {
    var accent: Accent
    var spacing: CGFloat = 28

    public init(accent: Accent, spacing: CGFloat = 28) {
        self.accent = accent
        self.spacing = spacing
    }

    public var body: some View {
        Canvas { ctx, size in
            var fine = Path()
            var x: CGFloat = 0
            while x <= size.width { fine.move(to: CGPoint(x: x, y: 0)); fine.addLine(to: CGPoint(x: x, y: size.height)); x += spacing / 2 }
            var y: CGFloat = 0
            while y <= size.height { fine.move(to: CGPoint(x: 0, y: y)); fine.addLine(to: CGPoint(x: size.width, y: y)); y += spacing / 2 }
            ctx.stroke(fine, with: .color(Palette.hairline.opacity(0.10)), lineWidth: 0.5)

            var coarse = Path()
            x = 0
            while x <= size.width { coarse.move(to: CGPoint(x: x, y: 0)); coarse.addLine(to: CGPoint(x: x, y: size.height)); x += spacing * 4 }
            y = 0
            while y <= size.height { coarse.move(to: CGPoint(x: 0, y: y)); coarse.addLine(to: CGPoint(x: size.width, y: y)); y += spacing * 4 }
            ctx.stroke(coarse, with: .color(accent.color(0.07)), lineWidth: 1)
        }
        .allowsHitTesting(false)
    }
}

/// Primary action button: square, hairline, accent fill only when armed.
public struct InstrumentButton: View {
    let title: String
    var subtitle: String?
    var accent: Accent
    var enabled: Bool = true
    var filled: Bool = false
    let action: () -> Void

    public init(title: String, subtitle: String? = nil, accent: Accent, enabled: Bool = true, filled: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.accent = accent
        self.enabled = enabled
        self.filled = filled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.uppercased())
                        .font(Typo.label(12, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(filled ? (enabled ? Palette.void : Palette.inkFaint) : (enabled ? accent.color : Palette.inkDim.opacity(0.75)))
                    if let subtitle {
                        Text(subtitle)
                            .font(Typo.number(10))
                            .foregroundStyle(filled
                                ? (enabled ? Palette.void.opacity(0.68) : Palette.inkFaint.opacity(0.85))
                                : (enabled ? Palette.inkDim : Palette.inkFaint.opacity(0.85)))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(filled ? accent.color(enabled ? 0.92 : 0.2) : Palette.panelRaised)
            .overlay(Rectangle().strokeBorder(enabled ? accent.color(0.55) : Palette.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}