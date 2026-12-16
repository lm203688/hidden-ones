import SwiftUI

/// 12 Hz grain plus a slow frost veil. Kept in the app target so each game
/// carries its own shader and can be built independently.
struct DyatlovFilmGrain: ViewModifier {
    var intensity: Double = 0.05
    @State private var start = Date()

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { context in
            let t = context.date.timeIntervalSince(start)
            content.colorEffect(ShaderLibrary.dyatlovGrain(.float(t), .float(intensity)))
        }
    }
}

struct DyatlovFrostPass: ViewModifier {
    var strength: Double = 0.09
    @State private var start = Date()

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { context in
            let t = context.date.timeIntervalSince(start)
            content.colorEffect(ShaderLibrary.frostVeil(.float(t), .float(strength)))
        }
    }
}

extension View {
    func dyatlovFilmGrain(_ intensity: Double = 0.05) -> some View {
        modifier(DyatlovFilmGrain(intensity: intensity))
    }

    func frostVeil(_ strength: Double = 0.09) -> some View {
        modifier(DyatlovFrostPass(strength: strength))
    }
}