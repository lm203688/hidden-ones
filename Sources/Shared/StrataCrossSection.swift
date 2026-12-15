import SwiftUI

/// Geological cross-section: the series' signature visual. Twelve strata drawn
/// as an engineering section, one needle for the current depth, node pips along
/// the bottom edge. Reused by every game that has a place rather than a level.
public struct StrataCrossSection: View {
    public struct Layer: Identifiable, Sendable {
        public let id: Int
        public let name: String
        public let weight: Double
        public init(id: Int, name: String, weight: Double) {
            self.id = id
            self.name = name
            self.weight = weight
        }
    }

    private let layers: [Layer]
    private let accent: Accent
    private let progress: Double
    private let nodesClaimed: Int
    private let nodeCount: Int
    private let heat: Double
    private let activeIndex: Int
    private let majorGridlines: Int

    public init(layers: [Layer],
                accent: Accent,
                progress: Double,
                nodesClaimed: Int,
                nodeCount: Int,
                heat: Double,
                activeIndex: Int = 0,
                majorGridlines: Int = 0) {
        self.layers = layers
        self.accent = accent
        self.progress = progress
        self.nodesClaimed = nodesClaimed
        self.nodeCount = nodeCount
        self.heat = heat
        self.activeIndex = activeIndex
        self.majorGridlines = majorGridlines
    }

    public var body: some View {
        Canvas { ctx, size in
            guard !layers.isEmpty else { return }
            let total = layers.reduce(0) { $0 + $1.weight }
            let w = size.width
            var y: CGFloat = 0

            for layer in layers {
                let h = CGFloat(layer.weight / total) * size.height
                let rect = CGRect(x: 0, y: y, width: w, height: h)
                let depthIn = Double(layer.id) / Double(max(layers.count - 1, 1))
                // Alternating density plus a downward gradient: banding is what
                // makes it read as rock instead of a purple rectangle.
                let alternate = layer.id % 2 == 0 ? 1.0 : 0.45
                ctx.fill(Path(rect), with: .color(accent.color((0.035 + depthIn * 0.10) * alternate)))

                // One soft highlight along the top of each seam.
                var seam = Path()
                seam.move(to: CGPoint(x: 0, y: y + 0.5))
                seam.addLine(to: CGPoint(x: w, y: y + 0.5))
                ctx.stroke(seam, with: .color(accent.color(0.30)), lineWidth: 1)

                // Bedding lines, deterministic, three per layer.
                for k in 0..<3 {
                    let yy = y + h * (CGFloat(k + 1) / 4) + CGFloat(sin(Double(layer.id) * 1.7 + Double(k)) * 2)
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: yy))
                    var x: CGFloat = 0
                    while x < w {
                        x += 16
                        let wobble = CGFloat(sin(Double(x) * 0.06 + Double(layer.id) * 0.9)) * 1.4
                        line.addLine(to: CGPoint(x: x, y: yy + wobble))
                    }
                    ctx.stroke(line, with: .color(accent.color(0.055)), lineWidth: 0.5)
                }

                y += h
            }

            // Major gridlines: the section is an instrument, so it carries a scale.
            if majorGridlines > 1 {
                for i in 1..<majorGridlines {
                    let gx = w * CGFloat(i) / CGFloat(majorGridlines)
                    var p = Path()
                    p.move(to: CGPoint(x: gx, y: 0))
                    p.addLine(to: CGPoint(x: gx, y: size.height))
                    ctx.stroke(p, with: .color(Palette.hairline.opacity(0.35)), lineWidth: 0.5)
                }
            }

            // Active band: a hairline box and its name, set inside the section.
            if activeIndex >= 0 && activeIndex < layers.count {
                let totalW = layers.reduce(0) { $0 + $1.weight }
                var top: CGFloat = 0
                for layer in layers.prefix(activeIndex) {
                    top += CGFloat(layer.weight / totalW) * size.height
                }
                let activeH = CGFloat(layers[activeIndex].weight / totalW) * size.height
                let box = CGRect(x: 1, y: top + 1, width: w - 2, height: max(activeH - 2, 8))
                ctx.stroke(Path(box), with: .color(accent.color(0.55)), lineWidth: 0.75)

                let label = ctx.resolve(
                    Text(layers[activeIndex].name.uppercased())
                        .font(.system(size: 8, weight: .medium, design: .monospaced))
                        .foregroundColor(accent.color(0.85))
                )
                ctx.draw(label, at: CGPoint(x: 8, y: top + max(activeH / 2, 10)), anchor: .leading)
            }

            // Frame
            ctx.stroke(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.hairline), lineWidth: 1)

            // Node pips along the bottom edge.
            let pips = max(nodeCount, 1)
            for i in 0..<pips {
                let px = w * CGFloat(i) / CGFloat(pips)
                let claimed = i < nodesClaimed
                let h: CGFloat = claimed ? 7 : 4
                var p = Path()
                p.move(to: CGPoint(x: px, y: size.height))
                p.addLine(to: CGPoint(x: px, y: size.height - h))
                ctx.stroke(p, with: .color(claimed ? accent.color(0.95) : Palette.hairline.opacity(0.7)), lineWidth: 1)
            }

            // Drill needle: three passes give it a glow without a blur filter.
            let nx = w * CGFloat(min(max(progress, 0), 1))
            let hot = min(max(heat, 0), 1)
            let needleColor = hot > 0.75 ? Palette.warning : accent.color
            for (spread, opacity) in [(7.0, 0.05), (3.0, 0.16), (1.0, 0.95)] {
                var needle = Path()
                needle.move(to: CGPoint(x: nx - CGFloat(spread) / 2, y: 0))
                needle.addLine(to: CGPoint(x: nx + CGFloat(spread) / 2, y: 0))
                needle.addLine(to: CGPoint(x: nx + CGFloat(spread) / 2, y: size.height))
                needle.addLine(to: CGPoint(x: nx - CGFloat(spread) / 2, y: size.height))
                ctx.fill(needle, with: .color(needleColor.opacity(opacity)))
            }

            // Marker triangle at the needle head.
            var head = Path()
            head.move(to: CGPoint(x: nx - 5, y: -2))
            head.addLine(to: CGPoint(x: nx + 5, y: -2))
            head.addLine(to: CGPoint(x: nx, y: 6))
            head.closeSubpath()
            ctx.fill(head, with: .color(needleColor.opacity(0.95)))
        }
    }
}