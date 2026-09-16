import AVFoundation

/// The binaural pair: one additive oscillator per ear, rendered on the audio thread.
///
/// Parameters are written from the main thread into `pending` under a lock. The render callback
/// copies them once per buffer (with a non-blocking `try`) and then eases every value — both
/// frequencies, the gain, and each harmonic's amplitude — towards its target per sample. Phase is
/// continuous across changes, so nudging a frequency, switching waveform, or pressing stop never clicks.
final class ToneSynth: @unchecked Sendable {
    struct Params {
        var leftHz = 200.0
        var rightHz = 210.0
        /// 0 when stopped; the tone fades out and the node keeps rendering silence.
        var gain: Float = 0
        var amplitudes = HarmonicTable.amplitudes(.sine, custom: [])
    }

    private let lock = NSLock()
    private var pending = Params()
    private var dirty = true

    // Audio-thread state.
    private var target = Params()
    private var currentL = 200.0, currentR = 210.0
    private var currentGain: Float = 0
    private var currentAmp = [Float](repeating: 0, count: HarmonicTable.count)
    private var targetAmp = [Float](repeating: 0, count: HarmonicTable.count)
    private var phaseL = 0.0, phaseR = 0.0
    private var sampleRate = 48_000.0

    func update(_ change: (inout Params) -> Void) {
        lock.lock()
        change(&pending)
        dirty = true
        lock.unlock()
    }

    func makeNode(sampleRate: Double) -> AVAudioSourceNode {
        self.sampleRate = sampleRate
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        return AVAudioSourceNode(format: format) { [self] _, _, frameCount, bufferList -> OSStatus in
            render(frames: Int(frameCount), bufferList: bufferList)
            return noErr
        }
    }

    private func render(frames: Int, bufferList: UnsafeMutablePointer<AudioBufferList>) {
        if lock.try() {
            if dirty {
                target = pending
                for k in 0..<HarmonicTable.count { targetAmp[k] = k < target.amplitudes.count ? target.amplitudes[k] : 0 }
                dirty = false
            }
            lock.unlock()
        }

        let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
        guard buffers.count >= 2,
              let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
              let right = buffers[1].mData?.assumingMemoryBound(to: Float.self) else { return }

        let sr = sampleRate
        let nyquist = sr / 2
        // One-pole smoothing: ~30 ms for pitch, ~20 ms for levels.
        let freqCoeff = 1 - exp(-1 / (0.03 * sr))
        let ampCoeff = Float(1 - exp(-1 / (0.02 * sr)))
        let twoPi = 2 * Double.pi

        for i in 0..<frames {
            currentL += (target.leftHz - currentL) * freqCoeff
            currentR += (target.rightHz - currentR) * freqCoeff
            currentGain += (target.gain - currentGain) * ampCoeff

            phaseL += currentL / sr; if phaseL >= 1 { phaseL -= 1 }
            phaseR += currentR / sr; if phaseR >= 1 { phaseR -= 1 }

            var sumL: Float = 0, sumR: Float = 0
            for k in 0..<HarmonicTable.count {
                let t = targetAmp[k]
                var a = currentAmp[k]
                if a == 0 && t == 0 { continue }
                a += (t - a) * ampCoeff
                if t == 0 && abs(a) < 1e-5 { a = 0 }
                currentAmp[k] = a
                let h = Double(k + 1)
                if h * currentL < nyquist { sumL += a * Float(sin(twoPi * h * phaseL)) }
                if h * currentR < nyquist { sumR += a * Float(sin(twoPi * h * phaseR)) }
            }
            // 0.5 per ear, matching the web app's per-channel gain.
            left[i] = sumL * currentGain * 0.5
            right[i] = sumR * currentGain * 0.5
        }
    }
}
