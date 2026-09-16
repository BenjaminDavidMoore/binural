import Foundation

/// Additive-synthesis amplitude tables. Index k holds the amplitude of harmonic k+1.
/// Band-limited by construction (the synth drops any harmonic above Nyquist), so square/saw
/// don't alias the way naive waveforms do — the same idea as Web Audio's PeriodicWave.
enum HarmonicTable {
    static let count = 32

    static func amplitudes(_ waveform: Waveform, custom: [Float]) -> [Float] {
        var a = [Float](repeating: 0, count: count)
        switch waveform {
        case .sine:
            a[0] = 1
        case .square:
            for k in stride(from: 1, through: count, by: 2) { a[k - 1] = 1 / Float(k) }
        case .triangle:
            var sign: Float = 1
            for k in stride(from: 1, through: count, by: 2) { a[k - 1] = sign / Float(k * k); sign = -sign }
        case .sawtooth:
            for k in 1...count { a[k - 1] = (k % 2 == 1 ? 1 : -1) / Float(k) }
        case .custom:
            for (i, v) in custom.prefix(count).enumerated() { a[i] = v }
        }
        return normalized(a)
    }

    /// Scale so the summed waveform peaks at 1.0 — Web Audio's default PeriodicWave normalisation —
    /// so switching waveform doesn't also change loudness.
    static func normalized(_ a: [Float]) -> [Float] {
        let active = a.enumerated().filter { $0.element != 0 }
        guard !active.isEmpty else { return a }
        var peak: Float = 0
        let n = 2048
        for i in 0..<n {
            let phase = Double(i) / Double(n)
            var s: Float = 0
            for (k, amp) in active { s += amp * Float(sin(2 * Double.pi * Double(k + 1) * phase)) }
            peak = max(peak, abs(s))
        }
        guard peak > 0 else { return a }
        return a.map { $0 / peak }
    }
}
