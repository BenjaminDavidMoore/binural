#if DEBUG
import SwiftUI

/// Simulator launch arguments for screenshots, in the same spirit as Tin's:
///   xcrun simctl launch <udid> com.benmoore.binaural -binaural.debugMode music -binaural.debugSheet presets
///
/// | Argument | Effect |
/// |---|---|
/// | `-binaural.debugMode noise|music` | selects the ambient layer (music also picks the first album) |
/// | `-binaural.debugWaveform custom` | selects a waveform (custom shows the harmonic sliders) |
/// | `-binaural.debugSheet presets|faqs|explain` | opens that sheet |
/// | `-binaural.debugSolo 1` | switches the Other apps card to solo |
@MainActor
enum DebugLaunch {
    static func apply(_ audio: BinauralEngine, sheet: Binding<RootView.Sheet?>) {
        let d = UserDefaults.standard   // `-key value` launch arguments land here
        if let m = d.string(forKey: "binaural.debugMode"), let mode = AmbientMode(rawValue: m) {
            audio.setMode(mode)
            if mode == .music, audio.album == nil { audio.setAlbum(ALBUMS.first) }
        }
        if let w = d.string(forKey: "binaural.debugWaveform"), let wf = Waveform(rawValue: w) { audio.setWaveform(wf) }
        if d.bool(forKey: "binaural.debugSolo") { audio.setMixWithOtherApps(false) }
        if let s = d.string(forKey: "binaural.debugSheet"), let which = RootView.Sheet(rawValue: s) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { sheet.wrappedValue = which }
        }
    }
}
#endif
