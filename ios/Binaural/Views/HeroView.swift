import SwiftUI

/// Left / beat / right displays with nudges and direct entry, then master volume and play.
struct HeroView: View {
    @Environment(BinauralEngine.self) private var audio

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            bandTag

            HStack(alignment: .top, spacing: 6) {
                EarColumn(label: "left", value: audio.leftFreq,
                          nudge: { audio.nudgeLeft($0) }, commit: { audio.setLeftFreq($0) })
                beatColumn
                EarColumn(label: "right", value: audio.rightFreq,
                          nudge: { audio.nudgeRight($0) }, commit: { audio.setRightFreq($0) })
            }

            VStack(spacing: 12) {
                VolumeRow(label: "volume", value: Binding(
                    get: { Double(audio.masterVolume) },
                    set: { audio.setMasterVolume(Float($0)) }))
                PlayButton(isPlaying: audio.isPlaying) { audio.toggle() }
                if let err = audio.lastError {
                    Text(err).font(BN.ui(11)).foregroundStyle(BN.amber.opacity(0.9))
                }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BN.ink(0.03), in: RoundedRectangle(cornerRadius: BN.radiusCard))
        .overlay(RoundedRectangle(cornerRadius: BN.radiusCard).stroke(BN.violet.opacity(0.15), lineWidth: 1))
    }

    private var bandTag: some View {
        HStack(spacing: 10) {
            Text(audio.band.name.uppercased()).font(BN.ui(11, .medium)).tracking(3).foregroundStyle(BN.violet)
            Text(audio.band.range).font(BN.ui(11)).foregroundStyle(BN.ink(0.4))
        }
        .padding(.horizontal, 12).frame(height: 28)
        .background(BN.violet.opacity(0.1), in: Capsule())
        .overlay(Capsule().stroke(BN.violet.opacity(0.25), lineWidth: 1))
        .animation(BN.ease, value: audio.band)
    }

    private var beatColumn: some View {
        VStack(spacing: 8) {
            CapsLabel("beat", size: 9, tracking: 2.5)
            FreqDisplay(value: audio.beat, accent: true)
            HStack(spacing: 4) {
                NudgeButton(symbol: "−", label: audio.isSynced ? "decrease both channels by 1 Hz" : "decrease beat by 1 Hz") { audio.smartNudge(-1) }
                syncButton
                NudgeButton(symbol: "+", label: audio.isSynced ? "increase both channels by 1 Hz" : "increase beat by 1 Hz") { audio.smartNudge(1) }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var syncButton: some View {
        Button { audio.sync() } label: {
            // Icon only: the three columns leave ~40pt here, not enough for a word.
            Image(systemName: "link").font(.system(size: 13, weight: .medium))
            .foregroundStyle(audio.isSynced ? .white : BN.ink(0.6))
            .frame(maxWidth: .infinity).frame(height: 34)
            .background(audio.isSynced ? BN.violet.opacity(0.22) : BN.controlFill, in: RoundedRectangle(cornerRadius: BN.radiusSmall))
            .overlay(RoundedRectangle(cornerRadius: BN.radiusSmall).stroke(audio.isSynced ? BN.violet.opacity(0.5) : BN.controlLine, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(audio.isSynced ? "L and R locked together — buttons nudge both channels" : "match L and R — buttons nudge the beat")
    }
}

struct EarColumn: View {
    let label: String
    let value: Double
    let nudge: (Double) -> Void
    let commit: (Double) -> Void

    var body: some View {
        VStack(spacing: 8) {
            CapsLabel(label, size: 9, tracking: 2.5)
            FreqDisplay(value: value)
            HStack(spacing: 4) {
                NudgeButton(symbol: "−", label: "decrease \(label) 1 Hz") { nudge(-1) }
                FreqField(value: value, commit: commit)
                NudgeButton(symbol: "+", label: "increase \(label) 1 Hz") { nudge(1) }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

struct FreqDisplay: View {
    let value: Double
    var accent = false
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(FrequencyRules.format(value))
                .font(BN.display(30)).monospacedDigit()
                .foregroundStyle(accent ? BN.sky : BN.ink(0.95))
                .contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.6)
            Text("Hz").font(BN.ui(10)).foregroundStyle(BN.ink(0.35))
        }
        .frame(height: 36)
        .animation(BN.ease, value: value)
    }
}

/// Direct entry. Commits on Done or when focus leaves; while unfocused it tracks the live value.
struct FreqField: View {
    let value: Double
    let commit: (Double) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.center)
            .font(BN.mono(12))
            .foregroundStyle(BN.ink(0.85))
            .focused($focused)
            .frame(maxWidth: .infinity).frame(height: 34)
            .background(BN.ink(0.04), in: RoundedRectangle(cornerRadius: BN.radiusSmall))
            .overlay(RoundedRectangle(cornerRadius: BN.radiusSmall).stroke(focused ? BN.violet.opacity(0.5) : BN.controlLine, lineWidth: 1))
            .onAppear { text = FrequencyRules.format(value) }
            .onChange(of: value) { if !focused { text = FrequencyRules.format(value) } }
            .onChange(of: focused) {
                if !focused {
                    if let v = Double(text.replacingOccurrences(of: ",", with: ".")) { commit(v) }
                    text = FrequencyRules.format(value)
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = false }.font(BN.ui(15, .medium)).tint(BN.violet)
                }
            }
    }
}
