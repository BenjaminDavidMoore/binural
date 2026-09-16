import AVFoundation
import Observation

/// Streams the ambient albums with AVPlayer (AVAudioEngine's player node wants local files).
/// It shares the app's AVAudioSession, so it mixes with the synth and obeys the same category.
@Observable @MainActor
final class MusicPlayer {
    private(set) var album: Album?
    private(set) var trackIndex = 0
    private(set) var isLoading = false
    private(set) var error: String?
    private(set) var isPlaying = false
    var volume: Float = 0.35 { didSet { player?.volume = volume } }
    /// Called whenever the track changes so Now Playing can be refreshed.
    @ObservationIgnored var onTrackChange: (() -> Void)?

    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var endObserver: NSObjectProtocol?

    var currentTrack: AlbumTrack? {
        guard let album, !album.tracks.isEmpty else { return nil }
        return album.tracks[trackIndex % album.tracks.count]
    }

    func select(_ album: Album?) {
        let same = album?.id == self.album?.id
        self.album = album
        if !same { trackIndex = 0 }
        if isPlaying { play() }
    }

    func play() {
        guard let album, !album.tracks.isEmpty else { error = "no album selected"; return }
        isPlaying = true
        load(index: trackIndex, from: album)
    }

    func stop() {
        isPlaying = false
        teardown()
    }

    func next() {
        guard let album, isPlaying, !album.tracks.isEmpty else { return }
        trackIndex = (trackIndex + 1) % album.tracks.count
        load(index: trackIndex, from: album)
    }

    func previous() {
        guard let album, isPlaying, !album.tracks.isEmpty else { return }
        trackIndex = (trackIndex - 1 + album.tracks.count) % album.tracks.count
        load(index: trackIndex, from: album)
    }

    func pauseForInterruption() { player?.pause() }
    func resumeAfterInterruption() { if isPlaying { player?.play() } }

    private func load(index: Int, from album: Album) {
        teardown()
        error = nil
        isLoading = true

        let item = AVPlayerItem(url: album.tracks[index].url)
        let p = AVPlayer(playerItem: item)
        p.volume = volume
        p.automaticallyWaitsToMinimizeStalling = true

        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            let status = item.status
            let message = item.error?.localizedDescription
            Task { @MainActor in
                guard let self else { return }
                switch status {
                case .readyToPlay: self.isLoading = false
                case .failed: self.isLoading = false; self.error = message ?? "failed to load track"
                default: break
                }
            }
        }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.next() }
        }

        player = p
        p.play()
        onTrackChange?()
    }

    private func teardown() {
        statusObservation = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        player?.pause()
        player = nil
        isLoading = false
    }
}
