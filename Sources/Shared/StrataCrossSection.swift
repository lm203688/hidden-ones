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

    public init(layers: [Layer], accent: Accent, progress: Double, nodesClaimed: Int, nodeCount: Int, heat: Double) {
        self.layers = layers
        self.accent = accent
        self.progress = progress
        self.nodesClaimed = nodesClaimed
        self.nodeCount = nodeCount
        self.heat = heat
    }

    public var body: some View {
        Canvas { ctx, size in
            guard !layers.isEmpty else { return }
            let total = layers.reduce(0) { $0 + $1.weight }
            var y: CGFloat = 0
            let w = size.width

            for layer in layers {
                let h = CGFloat(layer.weight / total) * size.height
                let rect = CGRect(x: 0, y: y, width: w, height: h)
                let depthIn = Double(layer.id) / Double(max(layers.count - 1, 1))
                // Strata get denser and more emissive further down.
                ctx.fill(Path(rect), with: .color(accent.color(0.05 + depthIn * 0.10)))
                ctx.stroke(Path { p in
                    p.move(to: CGPoint(x: 0, y: y))
                    p.addLine(to: CGPoint(x: w, y: y))
                }, with: .color(Palette.hairline.opacity(0.55)), lineWidth: 0.5)

                // Sediment lines: three deterministic hairlines per stratum.
                for k in 0..<3 {
                    let frac = CGFloat(k + 1) / 4
                    let yy = y + h * frac + CGFloat(sin(Double(layer.id) * 1.7 + Double(k)) * 2)
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: yy))
                    var x: CGFloat = 0
                    while x < w {
                        x += 18
                        let wobble = CGFloat(sin(Double(x) * 0.07 + Double(layer.id))) * 1.6
                        line.addLine(to: CGPoint(x: x, y: yy + wobble))
                    }
                    ctx.stroke(line, with: .color(accent.color(0.06)), lineWidth: 0.5)
                }
                y += h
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
            for (spread, opacity, width) in [(6.0, 0.06, 7.0), (2.5, 0.18, 3.0), (0.0, 0.95, 1.2)] {
                var needle = Path()
                needle.move(to: CGPoint(x: nx - CGFloat(spread) / 2, y: 0))
                needle.addLine(to: CGPoint(x: nx + CGFloat(spread) / 2, y: 0))
                needle.addLine(to: CGPoint(x: nx + CGFloat(spread) / 2, y: size.height))
                needle.addLine(to: CGPoint(x: nx - CGFloat(spread) / 2, y: size.height))
                ctx.fill(needle, with: .color(needleColor.opacity(opacity * 0.5 + (width > 1 ? 0 : opacity))))
            }

            // Marker triangle at the needle head.
            var head = Path()
            head.move(to: CGPoint(x: nx - 5, y: -1))
            head.addLine(to: CGPoint(x: nx + 5, y: -1))
            head.addLine(to: CGPoint(x: nx, y: 7))
            head.closeSubpath()
            ctx.fill(head, with: .color(needleColor.opacity(0.95)))
        }
        .drawingGroup()
    }
}