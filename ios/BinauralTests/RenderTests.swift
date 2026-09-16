import Testing
import AVFoundation
@testable import Binaural

/// Renders the synth nodes offline through a real AVAudioEngine and inspects the samples.
struct RenderTests {
    private func render(node: AVAudioSourceNode, sampleRate: Double, seconds: Double) throws -> (left: [Float], right: [Float]) {
        let engine = AVAudioEngine()
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.connect(engine.mainMixerNode, to: engine.outputNode, format: format)
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
        try engine.start()
        let total = AVAudioFrameCount(sampleRate * seconds)
        let out = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: total)!
        var left: [Float] = [], right: [Float] = []
        var rendered: AVAudioFrameCount = 0
        while rendered < total {
            let n = min(4096, total - rendered)
            let status = try engine.renderOffline(n, to: out)
            #expect(status == .success)
            left.append(contentsOf: UnsafeBufferPointer(start: out.floatChannelData![0], count: Int(out.frameLength)))
            right.append(contentsOf: UnsafeBufferPointer(start: out.floatChannelData![1], count: Int(out.frameLength)))
            rendered += out.frameLength
        }
        engine.stop()
        return (left, right)
    }

    private func rms(_ x: ArraySlice<Float>) -> Float {
        sqrt(x.reduce(0) { $0 + $1 * $1 } / Float(max(1, x.count)))
    }

    /// Zero crossings per second ≈ 2 × frequency for a sine.
    private func zeroCrossings(_ x: ArraySlice<Float>) -> Int {
        var n = 0, prev = x.first ?? 0
        for v in x.dropFirst() { if (prev < 0) != (v < 0) { n += 1 }; prev = v }
        return n
    }

    @Test func toneRendersDistinctEarsAtTheRightPitch() throws {
        let sr = 48_000.0
        let tone = ToneSynth()
        tone.update { $0.leftHz = 200; $0.rightHz = 210; $0.gain = 1 }
        let (l, r) = try render(node: tone.makeNode(sampleRate: sr), sampleRate: sr, seconds: 2)
        // Skip the first half second so the gain fade-in is over.
        let start = Int(sr / 2)
        let lTail = l[start...], rTail = r[start...]
        #expect(rms(lTail) > 0.2)             // sine at 0.5 peak → rms ≈ 0.35
        #expect(rms(rTail) > 0.2)
        let seconds = Double(lTail.count) / sr
        #expect(abs(Double(zeroCrossings(lTail)) / seconds / 2 - 200) < 2)
        #expect(abs(Double(zeroCrossings(rTail)) / seconds / 2 - 210) < 2)
    }

    @Test func toneIsSilentAtZeroGainAndFadesRatherThanCuts() throws {
        let sr = 48_000.0
        let tone = ToneSynth()
        tone.update { $0.gain = 0 }
        let (l, _) = try render(node: tone.makeNode(sampleRate: sr), sampleRate: sr, seconds: 0.5)
        #expect(rms(l[...]) == 0)

        let tone2 = ToneSynth()
        tone2.update { $0.gain = 1 }
        let (l2, _) = try render(node: tone2.makeNode(sampleRate: sr), sampleRate: sr, seconds: 0.5)
        // First few ms should be quieter than the settled signal: a fade, not a step.
        #expect(rms(l2[0..<96]) < rms(l2[12_000...]) * 0.5)
    }

    @Test func noiseRendersInBothChannels() throws {
        let sr = 48_000.0
        for color in NoiseColor.allCases {
            let noise = NoiseSynth()
            noise.update { $0.color = color; $0.gain = 1 }
            let (l, r) = try render(node: noise.makeNode(sampleRate: sr), sampleRate: sr, seconds: 1)
            let start = Int(sr / 4)
            #expect(rms(l[start...]) > 0.02, "\(color)")
            #expect(l[start...] == r[start...], "\(color) is mono into both ears")
        }
    }
}
