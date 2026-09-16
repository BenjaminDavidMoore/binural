import SwiftUI

struct AmbientCard: View {
    @Environment(BinauralEngine.self) private var audio
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        Card(title: "Ambient layer") {
            Seg(options: AmbientMode.allCases,
                selection: Binding(get: { audio.mode }, set: { audio.setMode($0) }),
                label: { $0.label })

            if audio.mode != .off {
                VStack(spacing: 12) {
                    VolumeRow(label: "volume", value: Binding(
                        get: { Double(audio.ambientVolume) },
                        set: { audio.setAmbientVolume(Float($0)) }))
                    PlayButton(isPlaying: audio.isAmbientPlaying) { audio.toggleAmbient() }
                }
            }

            if audio.mode == .noise {
                SubSection(label: "noise color") {
                    Seg(options: NoiseColor.allCases,
                        selection: Binding(get: { audio.noiseColor }, set: { audio.setNoiseColor($0) }),
                        label: { $0.rawValue })
                }
            }

            if audio.mode == .music {
                if let album = audio.album { nowPlaying(album) }
                SubSection(label: "album") {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(ALBUMS) { a in
                            AlbumCard(album: a, active: audio.album?.id == a.id) { audio.setAlbum(a) }
                        }
                    }
                }
            }
        }
        .animation(BN.ease, value: audio.mode)
    }

    private func nowPlaying(_ album: Album) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                CapsLabel("now playing")
                Text("\(audio.trackIndex + 1) of \(album.tracks.count)").font(BN.mono(10)).foregroundStyle(BN.ink(0.35))
            }
            if let t = audio.currentTrack {
                Text(t.title).font(BN.ui(15, .regular)).foregroundStyle(BN.ink(0.95))
            }
            Text("\(album.title) — \(album.artist)").font(BN.ui(12)).foregroundStyle(BN.ink(0.5))
            HStack(spacing: 8) {
                skipButton("‹", label: "previous track") { audio.skipPrev() }
                skipButton("›", label: "next track") { audio.skipNext() }
                Spacer()
                Link(destination: album.source) {
                    HStack(spacing: 4) {
                        Text("source").font(BN.ui(11)).tracking(1)
                        Image(systemName: "arrow.up.right").font(.system(size: 9, weight: .medium))
                    }
                    .foregroundStyle(BN.sky.opacity(0.85))
                }
            }
            if audio.music.isLoading {
                Text("loading…").font(BN.ui(11)).foregroundStyle(BN.ink(0.4))
            }
            if let err = audio.music.error {
                Text(err).font(BN.ui(11)).foregroundStyle(BN.amber.opacity(0.9))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BN.ink(0.03), in: RoundedRectangle(cornerRadius: BN.radiusControl))
        .overlay(RoundedRectangle(cornerRadius: BN.radiusControl).stroke(BN.ink(0.06), lineWidth: 1))
        .padding(.top, 4)
    }

    private func skipButton(_ glyph: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(glyph).font(BN.ui(20, .light))
                .foregroundStyle(BN.ink(audio.isAmbientPlaying ? 0.85 : 0.3))
                .frame(width: 36, height: 32)
                .background(BN.controlFill, in: RoundedRectangle(cornerRadius: BN.radiusSmall))
                .overlay(RoundedRectangle(cornerRadius: BN.radiusSmall).stroke(BN.controlLine, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .disabled(!audio.isAmbientPlaying)
        .accessibilityLabel(label)
    }
}

struct AlbumCard: View {
    let album: Album
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                Text(album.title).font(BN.ui(14, .regular)).foregroundStyle(BN.ink(0.95)).lineLimit(2)
                Text(album.artist).font(BN.ui(11)).foregroundStyle(BN.ink(0.55))
                Text(album.description).font(BN.ui(11)).foregroundStyle(BN.ink(0.4)).lineLimit(2)
                HStack {
                    Text("\(album.tracks.count) tracks")
                    Spacer()
                    Text(album.license)
                }
                .font(BN.mono(9)).foregroundStyle(BN.ink(0.35)).padding(.top, 4)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
            .background(active ? BN.violet.opacity(0.12) : BN.ink(0.03), in: RoundedRectangle(cornerRadius: BN.radiusControl))
            .overlay(RoundedRectangle(cornerRadius: BN.radiusControl).stroke(active ? BN.violet.opacity(0.45) : BN.ink(0.06), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}
