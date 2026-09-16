import AVFoundation
import MediaPlayer
import Observation
import UIKit

/// All playback state and the AVAudioEngine graph behind it. One instance for the app's life.
///
/// The audio session is `.playback` — so the synth keeps running with the screen locked and shows
/// up on the lock screen — and, by default, `.mixWithOthers`, so it layers under Apple Music,
/// Spotify or anything else instead of interrupting it. That combination is the one thing a web
/// page can never ask iOS for, and the reason this app exists.
@Observable @MainActor
final class BinauralEngine {
    // MARK: Parameters
    private(set) var leftFreq = 200.0
    private(set) var rightFreq = 210.0
    private(set) var waveform: Waveform = .sine
    private(set) var customHarmonics: [Float] = (0..<FrequencyRules.harmonicCount).map { $0 == 0 ? 1 : 0 }
    private(set) var mode: AmbientMode = .off
    private(set) var noiseColor: NoiseColor = .pink
    private(set) var ambientVolume: Float = 0.35
    private(set) var masterVolume: Float = 0.25
    private(set) var isPlaying = false
    private(set) var isAmbientPlaying = false
    /// true → `.mixWithOthers`: plays alongside other apps, no lock-screen controls.
    /// false → exclusive session with Now Playing / remote controls, interrupts other audio.
    private(set) var mixWithOtherApps = true
    private(set) var lastError: String?

    let music = MusicPlayer()

    var carrier: Double { (leftFreq + rightFreq) / 2 }
    var beat: Double { abs(rightFreq - leftFreq) }
    var isSynced: Bool { leftFreq == rightFreq }
    var band: Band { Band.of(beat: beat) }
    var album: Album? { music.album }
    var currentTrack: AlbumTrack? { music.currentTrack }
    var trackIndex: Int { music.trackIndex }
    var anyPlaying: Bool { isPlaying || isAmbientPlaying }

    // MARK: Engine
    @ObservationIgnored private let tone = ToneSynth()
    @ObservationIgnored private let noise = NoiseSynth()
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var idleShutdown: Task<Void, Never>?
    @ObservationIgnored private var interrupted = false
    @ObservationIgnored private let defaults = UserDefaults.standard

    init() {
        restore()
        music.volume = ambientVolume
        music.onTrackChange = { [weak self] in self?.updateNowPlaying() }
        installRemoteCommands()
        observeSession()
        try? configureSession()
        pushTone()
    }

    // MARK: Frequency setters (mirroring the web service)

    func setLeftFreq(_ hz: Double) { leftFreq = FrequencyRules.clamp(hz); pushTone(); persist() }
    func setRightFreq(_ hz: Double) { rightFreq = FrequencyRules.clamp(hz); pushTone(); persist() }
    func nudgeLeft(_ delta: Double) { setLeftFreq(leftFreq + delta) }
    func nudgeRight(_ delta: Double) { setRightFreq(rightFreq + delta) }

    func setCarrier(_ hz: Double) {
        let half = beat / 2
        setLeftFreq(hz - half); setRightFreq(hz + half)
    }
    func setBeat(_ hz: Double) {
        let c = carrier, half = max(0, hz) / 2
        setLeftFreq(c - half); setRightFreq(c + half)
    }
    func nudgeCarrier(_ delta: Double) { setCarrier(carrier + delta) }
    func nudgeBeat(_ delta: Double) { setBeat(beat + delta) }
    func sync() { let c = carrier; setLeftFreq(c); setRightFreq(c) }
    func nudgeSync(_ delta: Double) { let t = carrier + delta; setLeftFreq(t); setRightFreq(t) }
    func smartNudge(_ delta: Double) { isSynced ? nudgeSync(delta) : nudgeBeat(delta) }

    func setWaveform(_ w: Waveform) { waveform = w; pushTone(); persist() }
    func setCustomHarmonic(_ index: Int, _ amplitude: Float) {
        guard customHarmonics.indices.contains(index) else { return }
        customHarmonics[index] = FrequencyRules.clamp01(amplitude)
        if waveform == .custom { pushTone() }
        persist()
    }

    func apply(_ preset: Preset) {
        setCarrier(preset.carrier)
        setBeat(preset.beat)
        setWaveform(preset.waveform)
    }

    // MARK: Ambient setters

    func setMode(_ m: AmbientMode) {
        mode = m
        if isAmbientPlaying { m == .off ? stopAmbient() : applyAmbientSource() }
        persist()
    }
    func setNoiseColor(_ c: NoiseColor) {
        noiseColor = c
        if isAmbientPlaying && mode == .noise { noise.update { $0.color = c } }
        persist()
    }
    func setAlbum(_ a: Album?) {
        music.select(a)
        persist()
    }
    func skipNext() { music.next(); updateNowPlaying() }
    func skipPrev() { music.previous(); updateNowPlaying() }

    // MARK: Volume setters

    func setAmbientVolume(_ v: Float) {
        ambientVolume = FrequencyRules.clamp01(v)
        music.volume = ambientVolume
        if isAmbientPlaying && mode == .noise { noise.update { $0.gain = ambientVolume } }
        persist()
    }
    func setMasterVolume(_ v: Float) {
        masterVolume = FrequencyRules.clamp01(v)
        pushTone()
        persist()
    }

    // MARK: Transport

    func start() {
        guard !isPlaying else { return }
        guard activateAudio() else { return }
        isPlaying = true
        pushTone()
        updateNowPlaying()
    }

    func stop() {
        guard isPlaying else { return }
        isPlaying = false
        pushTone()
        scheduleIdleShutdown()
        updateNowPlaying()
    }

    func toggle() { isPlaying ? stop() : start() }

    func startAmbient() {
        guard !isAmbientPlaying, mode != .off else { return }
        guard activateAudio() else { return }
        isAmbientPlaying = true
        applyAmbientSource()
        updateNowPlaying()
    }

    func stopAmbient() {
        guard isAmbientPlaying else { return }
        isAmbientPlaying = false
        noise.update { $0.gain = 0 }
        music.stop()
        scheduleIdleShutdown()
        updateNowPlaying()
    }

    func toggleAmbient() { isAmbientPlaying ? stopAmbient() : startAmbient() }

    func stopAll() { stop(); stopAmbient() }

    // MARK: Mix vs. exclusive

    func setMixWithOtherApps(_ mix: Bool) {
        guard mix != mixWithOtherApps else { return }
        mixWithOtherApps = mix
        defaults.set(mix, forKey: Keys.mix)
        if anyPlaying { _ = activateAudio() } else { try? configureSession() }
        updateNowPlaying()
    }

    // MARK: - Internals

    private func pushTone() {
        let amps = HarmonicTable.amplitudes(waveform, custom: customHarmonics)
        let gain: Float = isPlaying ? masterVolume : 0
        let l = leftFreq, r = rightFreq
        tone.update { $0.leftHz = l; $0.rightHz = r; $0.gain = gain; $0.amplitudes = amps }
    }

    private func applyAmbientSource() {
        switch mode {
        case .noise:
            music.stop()
            let c = noiseColor, g = ambientVolume
            noise.update { $0.color = c; $0.gain = g }
        case .music:
            noise.update { $0.gain = 0 }
            music.play()
        case .off:
            noise.update { $0.gain = 0 }
            music.stop()
        }
    }

    private func configureSession() throws {
        let session = AVAudioSession.sharedInstance()
        var options: AVAudioSession.CategoryOptions = []
        if mixWithOtherApps { options.insert(.mixWithOthers) }
        try session.setCategory(.playback, mode: .default, options: options)
    }

    /// Category, active session, running engine. Returns false (and records why) if iOS refused.
    @discardableResult
    private func activateAudio() -> Bool {
        idleShutdown?.cancel(); idleShutdown = nil
        do {
            try configureSession()
            try AVAudioSession.sharedInstance().setActive(true)
            try ensureEngineRunning()
            lastError = nil
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    private func ensureEngineRunning() throws {
        if engine == nil {
            let e = AVAudioEngine()
            let sr = AVAudioSession.sharedInstance().sampleRate
            let format = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2)!
            let toneNode = tone.makeNode(sampleRate: sr)
            let noiseNode = noise.makeNode(sampleRate: sr)
            e.attach(toneNode); e.attach(noiseNode)
            e.connect(toneNode, to: e.mainMixerNode, format: format)
            e.connect(noiseNode, to: e.mainMixerNode, format: format)
            e.mainMixerNode.outputVolume = 1
            engine = e
        }
        guard let engine, !engine.isRunning else { return }
        engine.prepare()
        try engine.start()
    }

    /// Let the fades finish, then stop rendering and give the session back.
    private func scheduleIdleShutdown() {
        guard !anyPlaying else { return }
        idleShutdown?.cancel()
        idleShutdown = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled, let self, !self.anyPlaying else { return }
            self.engine?.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    // MARK: Session events

    private func observeSession() {
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            guard let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            let options = AVAudioSession.InterruptionOptions(rawValue: n.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            Task { @MainActor in self?.handleInterruption(type, options: options) }
        })
        observers.append(nc.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] n in
            guard let raw = n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: raw) else { return }
            Task { @MainActor in self?.handleRouteChange(reason) }
        })
        observers.append(nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handleConfigurationChange() }
        })
        observers.append(nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handleDidBecomeActive() }
        })
    }

    private func handleInterruption(_ type: AVAudioSession.InterruptionType, options: AVAudioSession.InterruptionOptions) {
        switch type {
        case .began:
            // A phone call, Siri, or — in exclusive mode — another app's audio. The engine is already
            // paused by the system; remember that we were playing so `.ended` can decide what to do.
            guard anyPlaying else { return }
            interrupted = true
            music.pauseForInterruption()
        case .ended:
            guard interrupted else { return }
            interrupted = false
            if options.contains(.shouldResume), anyPlaying, activateAudio() {
                music.resumeAfterInterruption()
            } else {
                // iOS says not to come back (e.g. another player took over). Reflect that in the UI
                // rather than claiming to play while silent.
                isPlaying = false
                isAmbientPlaying = false
                pushTone()
                noise.update { $0.gain = 0 }
                music.stop()
                scheduleIdleShutdown()
                updateNowPlaying()
            }
        @unknown default:
            break
        }
    }

    private func handleRouteChange(_ reason: AVAudioSession.RouteChangeReason) {
        // Headphones unplugged: the binaural effect needs them, and blasting a speaker is never wanted.
        if reason == .oldDeviceUnavailable, anyPlaying { stopAll() }
    }

    private func handleConfigurationChange() {
        // Sample rate or route changed under the engine (e.g. AirPods connected). It stops itself; restart.
        guard anyPlaying else { return }
        try? ensureEngineRunning()
    }

    private func handleDidBecomeActive() {
        // Belt and braces: if the engine was torn down while we were away without an `.ended`
        // notification, bring it back rather than showing "stop" over silence.
        guard anyPlaying, let engine, !engine.isRunning, !interrupted else { return }
        _ = activateAudio()
        music.resumeAfterInterruption()
    }

    // MARK: Now Playing / remote controls

    private func installRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if !self.isPlaying { self.start() }
                if !self.isAmbientPlaying && self.mode != .off { self.startAmbient() }
            }
            return .success
        }
        c.pauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.stopAll() }; return .success }
        c.stopCommand.addTarget { [weak self] _ in Task { @MainActor in self?.stopAll() }; return .success }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.anyPlaying { self.stopAll() } else { self.start() }
            }
            return .success
        }
        c.nextTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.skipNext() }; return .success }
        c.previousTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.skipPrev() }; return .success }
    }

    private func updateNowPlaying() {
        let center = MPNowPlayingInfoCenter.default()
        let commands = MPRemoteCommandCenter.shared()
        commands.nextTrackCommand.isEnabled = isAmbientPlaying && mode == .music
        commands.previousTrackCommand.isEnabled = isAmbientPlaying && mode == .music

        guard anyPlaying else {
            center.playbackState = .paused
            center.nowPlayingInfo = nil
            return
        }
        let subtitle = isPlaying
            ? "\(FrequencyRules.format(leftFreq)) / \(FrequencyRules.format(rightFreq)) Hz · \(String(format: "%.1f", beat)) Hz beat"
            : "ambient layer"
        center.nowPlayingInfo = [
            MPMediaItemPropertyTitle: "Binaural — Frequency Lab",
            MPMediaItemPropertyArtist: subtitle,
            MPMediaItemPropertyAlbumTitle: sessionLabel,
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
        center.playbackState = .playing
    }

    private var sessionLabel: String {
        var parts: [String] = []
        if isPlaying { parts.append("binaural") }
        if isAmbientPlaying {
            if mode == .noise { parts.append("\(noiseColor.rawValue) noise") }
            else if mode == .music { parts.append(album?.title ?? "music") }
        }
        return parts.isEmpty ? "binaural session" : parts.joined(separator: " + ")
    }

    // MARK: Persistence

    private enum Keys {
        static let left = "leftFreq", right = "rightFreq", waveform = "waveform", harmonics = "customHarmonics"
        static let mode = "ambientMode", noise = "noiseColor", album = "albumId"
        static let ambientVolume = "ambientVolume", masterVolume = "masterVolume", mix = "mixWithOtherApps"
    }

    private func restore() {
        if defaults.object(forKey: Keys.left) != nil { leftFreq = FrequencyRules.clamp(defaults.double(forKey: Keys.left)) }
        if defaults.object(forKey: Keys.right) != nil { rightFreq = FrequencyRules.clamp(defaults.double(forKey: Keys.right)) }
        if let w = Waveform(rawValue: defaults.string(forKey: Keys.waveform) ?? "") { waveform = w }
        if let h = defaults.array(forKey: Keys.harmonics) as? [Double], h.count == FrequencyRules.harmonicCount { customHarmonics = h.map { Float($0) } }
        if let m = AmbientMode(rawValue: defaults.string(forKey: Keys.mode) ?? "") { mode = m }
        if let n = NoiseColor(rawValue: defaults.string(forKey: Keys.noise) ?? "") { noiseColor = n }
        if let id = defaults.string(forKey: Keys.album), let a = ALBUMS.first(where: { $0.id == id }) { music.select(a) }
        if defaults.object(forKey: Keys.ambientVolume) != nil { ambientVolume = FrequencyRules.clamp01(defaults.float(forKey: Keys.ambientVolume)) }
        if defaults.object(forKey: Keys.masterVolume) != nil { masterVolume = FrequencyRules.clamp01(defaults.float(forKey: Keys.masterVolume)) }
        if defaults.object(forKey: Keys.mix) != nil { mixWithOtherApps = defaults.bool(forKey: Keys.mix) }
    }

    private func persist() {
        defaults.set(leftFreq, forKey: Keys.left)
        defaults.set(rightFreq, forKey: Keys.right)
        defaults.set(waveform.rawValue, forKey: Keys.waveform)
        defaults.set(customHarmonics.map { Double($0) }, forKey: Keys.harmonics)
        defaults.set(mode.rawValue, forKey: Keys.mode)
        defaults.set(noiseColor.rawValue, forKey: Keys.noise)
        defaults.set(album?.id, forKey: Keys.album)
        defaults.set(ambientVolume, forKey: Keys.ambientVolume)
        defaults.set(masterVolume, forKey: Keys.masterVolume)
    }
}
