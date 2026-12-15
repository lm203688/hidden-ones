import AVFoundation
import Foundation
import TinnitusCore

/// One live voice: the same waveform the oscilloscope draws, looped through an
/// AVAudioSourceNode. The player hears exactly the shape they are tuning.
final class TinnitusTone {
    static let shared = TinnitusTone()

    private final class Box {
        var params = TinnitusParams()
        var grid = TinnitusGrid.precise
        var active = false
    }

    private let box = Box()
    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    private var running = false
    private let sampleRate: Double = 44_100

    private init() {}

    func start() {
        guard !running else { return }
        configureSession()
        guard buildGraphIfNeeded() else { return }
        do {
            try engine.start()
            running = true
        } catch {
            running = false
        }
    }

    func silence() {
        box.active = false
        guard running else { return }
        engine.pause()
        running = false
    }

    func set(params: TinnitusParams, grid: TinnitusGrid) {
        // Warm the shared noise table on the calling thread before the render
        // thread is asked to read it.
        _ = TinnitusWave.render(params, grid: grid)
        box.grid = grid
        box.params = params
        box.active = true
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
        let b = box
        let rate = sampleRate
        var phase = 0.0
        var gain: Float = 0

        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)
            let dt = 1.0 / rate
            let desired: Float = b.active ? 0.30 : 0
            for frame in 0..<frames {
                gain += (desired - gain) * 0.002
                phase += dt
                if phase >= TinnitusWave.window { phase -= TinnitusWave.window }
                var sample: Double = 0
                if b.active {
                    sample = TinnitusWave.loopSample(at: phase, params: b.params, grid: b.grid)
                }
                let mixed = Float(sample) * gain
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
}
