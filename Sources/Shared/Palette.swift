import SwiftUI

/// Ten accents, one per game. Everything else in the series stays neutral:
/// that is what makes ten titles read as one shelf.
public enum Accent: String, CaseIterable, Sendable {
    case mound, tinnitus, dyatlov, unreadable, core
    case sand, silent, memory, fold, ecology

    public var label: String {
        switch self {
        case .mound: return "DEAD MOUND"
        case .tinnitus: return "TINNITUS"
        case .dyatlov: return "ECHO OF DYATLOV"
        case .unreadable: return "THE UNREADABLE"
        case .core: return "CORE ECHO"
        case .sand: return "SAND PEOPLE"
        case .silent: return "SILENT 144"
        case .memory: return "MEMORY SEA"
        case .fold: return "THE FOLD"
        case .ecology: return "INFORMATION ECOLOGY"
        }
    }

    /// Emissive colour of the instrumentation. Kept desaturated enough to sit
    /// on black without vibrating.
    public var rgb: (r: Double, g: Double, b: Double) {
        switch self {
        case .mound: return (0.92, 0.44, 0.16)        // 死丘橙
        case .tinnitus: return (0.36, 0.85, 0.82)     // 耳鸣青
        case .dyatlov: return (0.56, 0.78, 0.93)      // 冰蓝
        case .unreadable: return (0.72, 0.63, 0.48)   // 墨褐
        case .core: return (0.68, 0.47, 0.95)         // 地磁紫
        case .sand: return (0.90, 0.76, 0.44)         // 沙黄
        case .silent: return (0.44, 0.90, 0.58)       // 信号绿
        case .memory: return (0.30, 0.52, 0.90)       // 深海蓝
        case .fold: return (0.93, 0.66, 0.60)         // 玫瑰金
        case .ecology: return (0.96, 0.66, 0.24)      // 琥珀
        }
    }

    public var color: Color {
        let c = rgb
        return Color(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: 1)
    }

    /// Accent at a given opacity, for hairlines and glows.
    public func color(_ opacity: Double) -> Color {
        let c = rgb
        return Color(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: opacity)
    }
}

/// The neutral instrument body. No pure white, no pure black.
public enum Palette {
    public static let void = Color(.sRGB, red: 0.043, green: 0.047, blue: 0.055, opacity: 1)
    public static let panel = Color(.sRGB, red: 0.075, green: 0.080, blue: 0.090, opacity: 1)
    public static let panelRaised = Color(.sRGB, red: 0.105, green: 0.112, blue: 0.124, opacity: 1)
    public static let hairline = Color(.sRGB, red: 0.22, green: 0.23, blue: 0.25, opacity: 1)
    public static let ink = Color(.sRGB, red: 0.86, green: 0.87, blue: 0.85, opacity: 1)
    public static let inkDim = Color(.sRGB, red: 0.58, green: 0.59, blue: 0.58, opacity: 1)
    public static let inkFaint = Color(.sRGB, red: 0.36, green: 0.37, blue: 0.37, opacity: 1)

    /// Warm warning tone shared by every title; never use the accent for danger.
    public static let warning = Color(.sRGB, red: 0.95, green: 0.36, blue: 0.28, opacity: 1)
}

/// Typography: monospaced numerals everywhere, one humanist face for prose.
public enum Typo {
    public static func number(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    /// Big readings use proportional digits: slashed monospaced zeros read as
    /// noise at display sizes.
    public static func readout(_ size: CGFloat, weight: Font.Weight = .light) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    public static func label(_ size: CGFloat = 11, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    public static func prose(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}