import Foundation

/// Writes a free-shaping sketch as a 30-second mono WAV: ten 3-second steps,
/// each the player's waveform looped. Pure arithmetic over the same renderer
/// the oscilloscope uses, so the file sounds like what was on screen.
public enum TinnitusWav {
    public static let exportRate: Int = 22_050
    public static let stepDuration: Double = 3.0
    public static let compositionLength: Double = 30.0

    public static func compositionSamples(_ steps: [TinnitusParams], grid: TinnitusGrid) -> [Int16] {
        guard !steps.isEmpty else { return [] }
        let total = Double(steps.count) * stepDuration
        let count = Int(total * Double(exportRate))
        var out = [Int16]()
        out.reserveCapacity(count)
        let dt = 1 / Double(exportRate)
        for i in 0..<count {
            let time = Double(i) * dt
            let stepIndex = min(Int(time / stepDuration), steps.count - 1)
            let local = time - Double(stepIndex) * stepDuration
            let value = TinnitusWave.loopSample(at: local, params: steps[stepIndex], grid: grid) * 0.62
            let clipped = min(max(value, -1), 1)
            out.append(Int16(clipped * 32_767))
        }
        return out
    }

    /// 44-byte RIFF header + 16-bit little-endian PCM.
    public static func wavData(samples: [Int16], sampleRate: Int = 22_050) -> Data {
        let dataBytes = samples.count * 2
        var d = Data()
        func append(_ s: String) { d.append(contentsOf: Array(s.utf8)) }
        func append32(_ v: UInt32) { var le = v.littleEndian; withUnsafeBytes(of: &le) { d.append(contentsOf: $0) } }
        func append16(_ v: UInt16) { var le = v.littleEndian; withUnsafeBytes(of: &le) { d.append(contentsOf: $0) } }
        append("RIFF")
        append32(UInt32(36 + dataBytes))
        append("WAVE")
        append("fmt ")
        append32(16)
        append16(1)                        // PCM
        append16(1)                        // mono
        append32(UInt32(sampleRate))
        append32(UInt32(sampleRate * 2))   // byte rate
        append16(2)                        // block align
        append16(16)                       // bits
        append("data")
        append32(UInt32(dataBytes))
        for s in samples {
            var le = s.littleEndian
            withUnsafeBytes(of: &le) { d.append(contentsOf: $0) }
        }
        return d
    }

    public static func compositionFile(_ steps: [TinnitusParams], grid: TinnitusGrid) -> Data {
        wavData(samples: compositionSamples(steps, grid: grid), sampleRate: exportRate)
    }
}
