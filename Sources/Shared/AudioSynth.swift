import AVFoundation
import Foundation

/// A three-layer synthesiser built on AVAudioEngine source nodes. No sample
/// library, no licensed music: every sound in the series is generated here from
/// a low bed, a metric pulse and an air layer.
///
/// Layers:
/// - **bed**   three sines at 36 / 54 / 90 Hz plus a filtered noise floor
/// - **pulse** a decaying click locked to a tempo that follows the game state
/// - **air**   a high partial with a slow amplitude LFO, the "signal" layer
public final class ResonanceSynth {
    public static let shared = ResonanceSynth()

    private final class Params {
        var bedGain: Float = 0.30
        var pulseGain: Float = 0.22
        var airGain: Float = 0.06
        var bpm: Double = 54
        var bedHz: Double = 36
        var airHz: Double = 1_180
        var masterGain: Float = 0.0
        var running: Bool = false
    }

    private let params = Params()
    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    private let sampleRate: Double = 44_100

    private init() {}

    // MARK: - Lifecycle

    public func start() {
        guard !params.running else { return }
        configureSession()
        guard buildGraphIfNeeded() else { return }
        do {
            try engine.start()
            params.running = true
            rampMaster(to: 0.85)
        } catch {
            params.running = false
        }
    }

    public func stop() {
        guard params.running else { return }
        rampMaster(to: 0)
        params.running = false
        engine.pause()
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    private func buildGraphIfNeeded() -> Bool {
        if source != nil { return true }
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            return false
        }

        // Render state lives in captured locals: one box per closure, touched
        // only by the audio thread.
        var bedPhase1: Double = 0
        var bedPhase2: Double = 0
        var pulsePhase: Double = 0
        var airPhase: Double = 0
        var lfoPhase: Double = 0
        var noiseState: UInt32 = 0x9E3779B9
        var noiseLp: Float = 0
        var envelope: Float = 0
        var beatClock: Double = 0
        var master: Float = 0
        let p = params

        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)
            let dt = 1.0 / p.sampleRateConstant

            let targetMaster: Float = p.running ? p.masterGain : 0
            let beatInterval = 60.0 / max(20.0, p.bpm)

            for frame in 0..<frames {
                // Master fade, ~120 ms toward the target so starts never click.
                master += (targetMaster - master) * 0.0008

                // --- bed -------------------------------------------------------
                bedPhase1 += 2 * Double.pi * p.bedHz * dt
                bedPhase2 += 2 * Double.pi * (p.bedHz * 1.5) * dt
                if bedPhase1 > 2 * Double.pi { bedPhase1 -= 2 * Double.pi }
                if bedPhase2 > 2 * Double.pi { bedPhase2 -= 2 * Double.pi }
                let bedTone = Float(sin(bedPhase1)) * 0.62 + Float(sin(bedPhase2)) * 0.26

                // Cheap one-pole low-passed noise: the rock floor.
                noiseState = noiseState &* 1_664_525 &+ 1_013_904_223
                let white = Float(Int32(bitPattern: noiseState)) / Float(Int32.max)
                noiseLp += (white - noiseLp) * 0.02
                let bed = (bedTone + noiseLp * 0.9) * p.bedGain

                // --- pulse -----------------------------------------------------
                beatClock += dt
                if beatClock >= beatInterval {
                    beatClock -= beatInterval
                    envelope = 1.0
                }
                envelope *= 0.9992
                pulsePhase += 2 * Double.pi * (p.bedHz * 3.0) * dt
                if pulsePhase > 2 * Double.pi { pulsePhase -= 2 * Double.pi }
                let pulse = Float(sin(pulsePhase)) * envelope * p.pulseGain

                // --- air -------------------------------------------------------
                airPhase += 2 * Double.pi * p.airHz * dt
                if airPhase > 2 * Double.pi { airPhase -= 2 * Double.pi }
                lfoPhase += 2 * Double.pi * 0.11 * dt
                if lfoPhase > 2 * Double.pi { lfoPhase -= 2 * Double.pi }
                let airLfo = Float(0.55 + 0.45 * sin(lfoPhase))
                let air = Float(sin(airPhase)) * airLfo * p.airGain

                let mixed = (bed + pulse + air) * master

                for buffer in buffers {
                    guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                    data[frame] = mixed
                }
            }
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        source = node
        return true
    }

    // MARK: - Control surface

    /// Drive the whole bed from one 0…1 "depth" value plus a heat reading.
    public func setDepth(_ depth01: Double, heat: Double, energy: Double) {
        let d = min(max(depth01, 0), 1)
        params.bedHz = 34 + d * 26                 // the deeper, the lower
        params.bpm = 52 + heat * 26                // heat pushes the pulse
        params.bedGain = Float(0.26 + d * 0.12)
        params.pulseGain = Float(0.14 + energy * 0.16)
        params.airGain = Float(0.03 + d * 0.05)
        params.airHz = 900 + d * 700
    }

    public func setMuted(_ muted: Bool) {
        rampMaster(to: muted ? 0 : 0.85)
    }

    private func rampMaster(to value: Float) {
        params.masterGain = value
    }
}

private extension ResonanceSynth.Params {
    var sampleRateConstant: Double { 44_100 }
}