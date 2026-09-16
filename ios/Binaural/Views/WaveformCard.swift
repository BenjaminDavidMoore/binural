import SwiftUI

struct WaveformCard: View {
    @Environment(BinauralEngine.self) private var audio

    var body: some View {
        Card(title: "Waveform") {
            Seg(options: Waveform.allCases,
                selection: Binding(get: { audio.waveform }, set: { audio.setWaveform($0) }),
                scrolls: true,
                label: { $0.label })

            if audio.waveform == .custom {
                SubSection(label: "harmonics") {
                    VStack(spacing: 6) {
                        ForEach(0..<FrequencyRules.harmonicCount, id: \.self) { i in
                            HStack(spacing: 12) {
                                Text("\(i + 1)").font(BN.mono(11)).foregroundStyle(BN.ink(0.45)).frame(width: 16, alignment: .trailing)
                                Slider(value: Binding(
                                    get: { Double(audio.customHarmonics[i]) },
                                    set: { audio.setCustomHarmonic(i, Float($0)) }), in: 0...1)
                                    .tint(i == 0 ? BN.violet : BN.blue.opacity(0.8))
                                Text("\(Int((audio.customHarmonics[i] * 100).rounded()))")
                                    .font(BN.mono(10)).foregroundStyle(BN.ink(0.35)).frame(width: 28, alignment: .trailing)
                            }
                        }
                    }
                }
            }
        }
        .animation(BN.ease, value: audio.waveform)
    }
}

struct OtherAppsCard: View {
    @Environment(BinauralEngine.self) private var audio

    var body: some View {
        Card(title: "Other apps") {
            Seg(options: [true, false],
                selection: Binding(get: { audio.mixWithOtherApps }, set: { audio.setMixWithOtherApps($0) }),
                label: { $0 ? "mix" : "solo" })
            Text(audio.mixWithOtherApps
                 ? "Plays alongside Apple Music, Spotify and anything else — including with the screen locked. iOS only shows lock-screen controls for one app at a time, so in this mode you control Binaural from here."
                 : "Takes over the audio session: shows on the lock screen with play/stop and track controls, but pauses whatever else was playing, and another app starting audio will pause this.")
                .font(BN.ui(12)).foregroundStyle(BN.ink(0.42)).lineSpacing(3)
        }
    }
}
