import Foundation
import CoreHaptics
import UIKit

/// Shared haptic vocabulary. Three gestures only: tick (data), thud (mass),
/// and pulse (event). Every game in the series uses the same three, so muscle
/// memory carries between titles.
public final class Haptics {
    public static let shared = Haptics()

    private var engine: CHHapticEngine?
    private var supportsHaptics: Bool = false

    private init() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        supportsHaptics = true
        do {
            let e = try CHHapticEngine()
            e.playsHapticsOnly = true
            e.isAutoShutdownEnabled = true
            e.stoppedHandler = { _ in }
            e.resetHandler = { [weak self] in
                try? self?.engine?.start()
            }
            engine = e
        } catch {
            supportsHaptics = false
        }
    }

    public func prepare() {
        guard supportsHaptics else { return }
        try? engine?.start()
    }

    /// Small confirmation: a value landed.
    public func tick(intensity: Float = 0.32) {
        play(intensity: intensity, sharpness: 0.7, duration: 0.03)
    }

    /// Mass: drilling, digging, a heavy object seating.
    public func thud(intensity: Float = 0.62) {
        play(intensity: intensity, sharpness: 0.2, duration: 0.09)
    }

    /// Discrete event: a stratum node opens, a file closes.
    public func pulse(intensity: Float = 0.85) {
        guard supportsHaptics, let engine else { return }
        let events = [
            CHHapticEvent(eventType: .hapticTransient, parameters: [
                .init(parameterID: .hapticIntensity, value: intensity),
                .init(parameterID: .hapticSharpness, value: 0.55)
            ], relativeTime: 0),
            CHHapticEvent(eventType: .hapticTransient, parameters: [
                .init(parameterID: .hapticIntensity, value: intensity * 0.6),
                .init(parameterID: .hapticSharpness, value: 0.75)
            ], relativeTime: 0.11)
        ]
        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            // Haptics are decoration; never surface a failure to the player.
        }
    }

    private func play(intensity: Float, sharpness: Float, duration: TimeInterval) {
        guard supportsHaptics, let engine else { return }
        let event = CHHapticEvent(eventType: .hapticContinuous, parameters: [
            .init(parameterID: .hapticIntensity, value: intensity),
            .init(parameterID: .hapticSharpness, value: sharpness)
        ], relativeTime: 0, duration: duration)
        do {
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch { }
    }
}