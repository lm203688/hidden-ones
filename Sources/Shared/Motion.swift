import SwiftUI

/// Two duration rails and three curves. Nothing in the series animates outside
/// these values, which is what makes the ten titles feel machined rather than
/// hand-waved.
public enum Motion {
    public static let fast: Double = 0.22
    public static let slow: Double = 0.32

    public static var snap: Animation { .timingCurve(0.2, 0.9, 0.1, 1.0, duration: fast) }
    public static var settle: Animation { .timingCurve(0.16, 1.0, 0.3, 1.0, duration: slow) }
    public static var spring: Animation { .spring(response: slow, dampingFraction: 0.86) }

    /// 12 frames of anticipation, 6 frames of settle, expressed as a scale curve.
    public static func pressScale(_ pressed: Bool) -> CGFloat { pressed ? 0.972 : 1.0 }
}

/// A pulse used for meters that must feel like hardware, not like a progress bar.
public struct PulsedBar: View {
    let value: Double
    let accent: Accent
    var height: CGFloat = 4

    public init(value: Double, accent: Accent, height: CGFloat = 4) {
        self.value = value
        self.accent = accent
        self.height = height
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle().fill(Palette.hairline.opacity(0.55))
                Rectangle()
                    .fill(accent.color(0.9))
                    .frame(width: max(0, min(1, value)) * geo.size.width)
                    .animation(Motion.snap, value: value)
            }
        }
        .frame(height: height)
        .clipShape(Rectangle())
    }
}