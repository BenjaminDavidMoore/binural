import Foundation

enum Waveform: String, CaseIterable, Identifiable, Codable {
    case sine, custom, square, triangle, sawtooth
    var id: String { rawValue }
    var label: String { rawValue }
}

enum AmbientMode: String, CaseIterable, Identifiable, Codable {
    case off, noise, music
    var id: String { rawValue }
    var label: String { self == .off ? "none" : rawValue }
}

enum NoiseColor: String, CaseIterable, Identifiable, Codable {
    case white, pink, brown
    var id: String { rawValue }
}

/// Which EEG band a beat frequency falls in — the same thresholds the web app's `band()` uses.
struct Band: Equatable {
    let name: String
    let range: String

    static func of(beat: Double) -> Band {
        if beat < 4 { return Band(name: "Delta", range: "0.5–4 Hz") }
        if beat < 8 { return Band(name: "Theta", range: "4–8 Hz") }
        if beat < 13 { return Band(name: "Alpha", range: "8–13 Hz") }
        if beat < 30 { return Band(name: "Beta", range: "13–30 Hz") }
        return Band(name: "Gamma", range: "30+ Hz")
    }
}

enum FrequencyRules {
    static let minHz = 20.0
    static let maxHz = 2000.0
    static let harmonicCount = 8

    /// Clamp to the audible/binaural range and snap to 0.1 Hz, as every UI control does.
    static func clamp(_ hz: Double) -> Double {
        guard hz.isFinite else { return minHz }
        return max(minHz, min(maxHz, (hz * 10).rounded() / 10))
    }

    static func clamp01(_ v: Float) -> Float { max(0, min(1, v)) }

    /// "200" or "205.5" — one decimal only when there is one, like the web's `number:'1.0-1'` pipe.
    static func format(_ hz: Double) -> String {
        let r = (hz * 10).rounded() / 10
        return r == r.rounded() ? String(format: "%.0f", r) : String(format: "%.1f", r)
    }
}
