import AVFoundation

/// White / pink / brown noise, rendered on the audio thread with the same generators the web app used.
final class NoiseSynth: @unchecked Sendable {
    struct Params {
        var color: NoiseColor = .pink
        var gain: Float = 0
    }

    private let lock = NSLock()
    private var pending = Params()
    private var dirty = true

    private var target = Params()
    private var currentGain: Float = 0
    private var sampleRate = 48_000.0
    // Paul Kellet's pink-noise filter state, and the brown-noise integrator.
    private var b0: Float = 0, b1: Float = 0, b2: Float = 0, b3: Float = 0, b4: Float = 0, b5: Float = 0, b6: Float = 0
    private var brown: Float = 0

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
            if dirty { target = pending; dirty = false }
            lock.unlock()
        }
        let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
        guard buffers.count >= 2,
              let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
              let right = buffers[1].mData?.assumingMemoryBound(to: Float.self) else { return }

        let coeff = Float(1 - exp(-1 / (0.02 * sampleRate)))
        for i in 0..<frames {
            currentGain += (target.gain - currentGain) * coeff
            if currentGain < 1e-5 && target.gain == 0 {
                currentGain = 0
                left[i] = 0; right[i] = 0
                continue
            }
            let white = Float.random(in: -1...1)
            let sample: Float
            switch target.color {
            case .white:
                sample = white
            case .pink:
                b0 = 0.99886 * b0 + white * 0.0555179
                b1 = 0.99332 * b1 + white * 0.0750759
                b2 = 0.969 * b2 + white * 0.153852
                b3 = 0.8665 * b3 + white * 0.3104856
                b4 = 0.55 * b4 + white * 0.5329522
                b5 = -0.7616 * b5 - white * 0.016898
                sample = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.11
                b6 = white * 0.115926
            case .brown:
                brown = (brown + 0.02 * white) / 1.02
                sample = brown * 3.5
            }
            let v = sample * currentGain
            left[i] = v
            right[i] = v
        }
    }
}
