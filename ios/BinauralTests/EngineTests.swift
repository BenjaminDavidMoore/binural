import Testing
import Foundation
@testable import Binaural

struct FrequencyRulesTests {
    @Test func clampSnapsToTenths() {
        #expect(FrequencyRules.clamp(200.04) == 200.0)
        #expect(FrequencyRules.clamp(200.05) == 200.1)
        #expect(FrequencyRules.clamp(5) == 20)
        #expect(FrequencyRules.clamp(5000) == 2000)
        #expect(FrequencyRules.clamp(.nan) == 20)
    }

    @Test func formatDropsTrailingZero() {
        #expect(FrequencyRules.format(200) == "200")
        #expect(FrequencyRules.format(205.5) == "205.5")
        #expect(FrequencyRules.format(199.96) == "200")
    }

    @Test func bands() {
        #expect(Band.of(beat: 3).name == "Delta")
        #expect(Band.of(beat: 6).name == "Theta")
        #expect(Band.of(beat: 10).name == "Alpha")
        #expect(Band.of(beat: 15).name == "Beta")
        #expect(Band.of(beat: 40).name == "Gamma")
    }
}

struct HarmonicTableTests {
    private func peak(_ a: [Float]) -> Float {
        var p: Float = 0
        for i in 0..<4096 {
            let ph = Double(i) / 4096
            var s: Float = 0
            for (k, amp) in a.enumerated() where amp != 0 { s += amp * Float(sin(2 * Double.pi * Double(k + 1) * ph)) }
            p = max(p, abs(s))
        }
        return p
    }

    @Test func sineIsFundamentalOnly() {
        let a = HarmonicTable.amplitudes(.sine, custom: [])
        #expect(a[0] == 1)
        #expect(a.dropFirst().allSatisfy { $0 == 0 })
    }

    @Test func squareAndTriangleUseOddHarmonicsOnly() {
        for w in [Waveform.square, .triangle] {
            let a = HarmonicTable.amplitudes(w, custom: [])
            for k in stride(from: 2, through: HarmonicTable.count, by: 2) { #expect(a[k - 1] == 0, "\(w) harmonic \(k)") }
            #expect(a[0] != 0)
        }
    }

    @Test func everyWaveformPeaksAtUnity() {
        for w in [Waveform.sine, .square, .triangle, .sawtooth] {
            let p = peak(HarmonicTable.amplitudes(w, custom: []))
            #expect(abs(p - 1) < 0.02, "\(w) peaks at \(p)")
        }
        let custom = HarmonicTable.amplitudes(.custom, custom: [1, 0.5, 0.25, 0, 0, 0, 0, 0])
        #expect(abs(peak(custom) - 1) < 0.02)
    }

    @Test func allZeroCustomStaysSilent() {
        let a = HarmonicTable.amplitudes(.custom, custom: [0, 0, 0, 0, 0, 0, 0, 0])
        #expect(a.allSatisfy { $0 == 0 })
    }
}

struct PresetTests {
    @Test func presetsResolveToValidFrequencies() {
        for p in PRESETS {
            let l = FrequencyRules.clamp(p.carrier - p.beat / 2)
            let r = FrequencyRules.clamp(p.carrier + p.beat / 2)
            #expect(abs((r - l) - p.beat) < 0.11, "\(p.name)")
        }
    }

    @Test func albumsHaveTracks() {
        for a in ALBUMS { #expect(!a.tracks.isEmpty, "\(a.title)") }
    }
}
