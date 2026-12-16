import SwiftUI

/// Water-caustic light pass, plus the shared film grain. 12 Hz grain keeps the
/// panel reading as photographed glass rather than video noise.
struct MemoryFilmGrain: ViewModifier {
    var intensity: Double = 0.05
    @State private var start = Date()

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { context in
            let t = context.date.timeIntervalSince(start)
            content.colorEffect(ShaderLibrary.memoryGrain(.float(t), .float(intensity)))
        }
    }
}

struct MemoryCausticPass: ViewModifier {
    var strength: Double = 0.11
    @State private var start = Date()

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 18.0)) { context in
            let t = context.date.timeIntervalSince(start)
            content.colorEffect(ShaderLibrary.memoryCaustic(.float(t), .float(strength)))
        }
    }
}

extension View {
    func memoryFilmGrain(_ intensity: Double = 0.05) -> some View {
        modifier(MemoryFilmGrain(intensity: intensity))
    }

    func memoryCaustics(_ strength: Double = 0.11) -> some View {
        modifier(MemoryCausticPass(strength: strength))
    }
}