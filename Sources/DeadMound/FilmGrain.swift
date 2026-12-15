import SwiftUI

/// Applies the shared grain pass. 12 Hz is deliberate: grain that re-randomises
/// at 60 Hz reads as video noise, at 12 Hz it reads as film.
struct FilmGrain: ViewModifier {
    var intensity: Double = 0.055
    @State private var start = Date()

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { context in
            let t = context.date.timeIntervalSince(start)
            content.colorEffect(ShaderLibrary.filmGrain(.float(t), .float(intensity)))
        }
    }
}

extension View {
    func filmGrain(_ intensity: Double = 0.055) -> some View {
        modifier(FilmGrain(intensity: intensity))
    }
}
