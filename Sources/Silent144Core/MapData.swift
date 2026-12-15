import Foundation
import CoreGraphics

/// A point on a map, normalised 0…1 so the same data renders at any size.
public typealias MapPoint = CGPoint

/// Polyline with arc-length lookup. Every distance in the battle is measured in
/// normalised units along this curve, which is why enemies keep their spacing
/// through corners.
public struct PathGeometry {
    public let points: [MapPoint]
    private let cumulative: [Double]
    public let length: Double

    public init(points: [MapPoint]) {
        self.points = points
        var cum: [Double] = [0]
        var total: Double = 0
        if points.count > 1 {
            for i in 1..<points.count {
                let dx = Double(points[i].x - points[i - 1].x)
                let dy = Double(points[i].y - points[i - 1].y)
                total += (dx * dx + dy * dy).squareRoot()
                cum.append(total)
            }
        }
        self.cumulative = cum
        self.length = max(total, 0.0001)
    }

    public func point(at distance: Double) -> MapPoint {
        guard points.count > 1 else { return points.first ?? .zero }
        let d = min(max(distance, 0), length)
        var segment = 0
        while segment < cumulative.count - 2 && cumulative[segment + 1] < d {
            segment += 1
        }
        let span = cumulative[segment + 1] - cumulative[segment]
        let t = span <= 0 ? 0 : (d - cumulative[segment]) / span
        let a = points[segment]
        let b = points[segment + 1]
        return CGPoint(x: a.x + (b.x - a.x) * CGFloat(t),
                       y: a.y + (b.y - a.y) * CGFloat(t))
    }

    /// Unit vector of the tangent at a distance, used for drawing and for the
    /// perpendicular offsets that place tower pads.
    public func tangent(at distance: Double) -> CGVector {
        let ahead = point(at: min(distance + 0.004, length))
        let behind = point(at: max(distance - 0.004, 0))
        let dx = Double(ahead.x - behind.x)
        let dy = Double(ahead.y - behind.y)
        let m = max((dx * dx + dy * dy).squareRoot(), 0.0001)
        return CGVector(dx: dx / m, dy: dy / m)
    }
}

public struct SilenceMap: Identifiable {
    public let id: Int
    public let name: String
    public let path: PathGeometry
    public let pads: [MapPoint]

    public init(id: Int, name: String, points: [MapPoint], pads: [MapPoint]) {
        self.id = id
        self.name = name
        self.path = PathGeometry(points: points)
        self.pads = pads
    }
}

public enum SilenceMaps {
    /// Four base routes, mirrored into twelve. Enough variety that no two maps
    /// feel alike, without hand-authoring 144 waypoints.
    static let shapes: [[MapPoint]] = [
        [
            CGPoint(x: 0.00, y: 0.50), CGPoint(x: 0.26, y: 0.50), CGPoint(x: 0.26, y: 0.18),
            CGPoint(x: 0.56, y: 0.18), CGPoint(x: 0.56, y: 0.82), CGPoint(x: 0.80, y: 0.82),
            CGPoint(x: 0.80, y: 0.50), CGPoint(x: 1.00, y: 0.50)
        ],
        [
            CGPoint(x: 0.00, y: 0.20), CGPoint(x: 0.30, y: 0.20), CGPoint(x: 0.30, y: 0.58),
            CGPoint(x: 0.10, y: 0.58), CGPoint(x: 0.10, y: 0.86), CGPoint(x: 0.62, y: 0.86),
            CGPoint(x: 0.62, y: 0.42), CGPoint(x: 1.00, y: 0.42)
        ],
        [
            CGPoint(x: 0.00, y: 0.50), CGPoint(x: 0.16, y: 0.50), CGPoint(x: 0.16, y: 0.14),
            CGPoint(x: 0.46, y: 0.14), CGPoint(x: 0.46, y: 0.50), CGPoint(x: 0.68, y: 0.50),
            CGPoint(x: 0.68, y: 0.86), CGPoint(x: 1.00, y: 0.86)
        ],
        [
            CGPoint(x: 0.00, y: 0.86), CGPoint(x: 0.22, y: 0.86), CGPoint(x: 0.22, y: 0.50),
            CGPoint(x: 0.50, y: 0.50), CGPoint(x: 0.50, y: 0.14), CGPoint(x: 0.76, y: 0.14),
            CGPoint(x: 0.76, y: 0.50), CGPoint(x: 1.00, y: 0.50)
        ]
    ]

    public static let names: [String] = [
        "Copper Corridor", "Dead Mound", "Dyatlov Ridge", "Voynich Chamber",
        "Nazca Plain", "Gobekli Ring", "Yonaguni Shelf", "Richat Eye",
        "Baalbek Terrace", "Sacsayhuaman", "Gunung Padang", "The Listening Room"
    ]

    static func mirrorX(_ p: CGPoint) -> CGPoint { CGPoint(x: 1 - p.x, y: p.y) }
    static func mirrorY(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: 1 - p.y) }

    /// Pads sit a fixed offset off the route, alternating sides, so every map is
    /// playable with the same tower ranges.
    static func pads(for points: [MapPoint]) -> [MapPoint] {
        let geo = PathGeometry(points: points)
        var result: [MapPoint] = []
        let stops = 9
        for i in 0..<stops {
            let t = (Double(i) + 0.5) / Double(stops)
            let d = geo.length * t
            let base = geo.point(at: d)
            let tangent = geo.tangent(at: d)
            let side: Double = (i % 2 == 0) ? 1 : -1
            let offset = 0.055 * side
            let pad = CGPoint(x: base.x + CGFloat(-tangent.dy * offset),
                              y: base.y + CGFloat(tangent.dx * offset))
            // Keep pads on screen.
            result.append(CGPoint(x: min(max(pad.x, 0.03), 0.97),
                                  y: min(max(pad.y, 0.04), 0.96)))
        }
        return result
    }

    public static func all() -> [SilenceMap] {
        var maps: [SilenceMap] = []
        for i in 0..<12 {
            let shape = shapes[i % shapes.count]
            let variant = i / shapes.count
            let points: [MapPoint]
            switch variant {
            case 0: points = shape
            case 1: points = shape.map(mirrorX)
            default: points = shape.map(mirrorY)
            }
            maps.append(SilenceMap(id: i, name: names[i], points: points, pads: pads(for: points)))
        }
        return maps
    }
}