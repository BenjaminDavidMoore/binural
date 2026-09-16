import SwiftUI

/// The web app's canvas backdrop: one sine per ear (blue left, violet right) and a slow pulse at the
/// beat rate. Drawn with `Canvas` inside a `TimelineView`, paused when the app isn't active.
struct VisualizerView: View {
    @Environment(BinauralEngine.self) private var audio
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let left = audio.leftFreq
        let right = audio.rightFreq
        let beat = audio.beat
        let playing = audio.isPlaying
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: phase != .active)) { context in
            Canvas(rendersAsynchronously: true) { g, size in
                let t = context.date.timeIntervalSinceReferenceDate * (playing ? 0.72 : 0.24)
                let intensity = playing ? 0.85 : 0.25
                let cy = size.height / 2
                wave(&g, size: size, y: cy - size.height * 0.08, hz: left, time: t, color: BN.blue, intensity: intensity)
                wave(&g, size: size, y: cy + size.height * 0.08, hz: right, time: t * 1.01, color: BN.violet, intensity: intensity)

                let beatPhase = sin(t * max(0.5, beat) * 0.4)
                let base = min(size.width, size.height)
                let radius = base * 0.18 + beatPhase * base * 0.04
                let center = CGPoint(x: size.width / 2, y: cy)
                let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                g.fill(Path(ellipseIn: rect), with: .radialGradient(
                    Gradient(colors: [BN.sky.opacity(0.08 * intensity), BN.sky.opacity(0)]),
                    center: center, startRadius: radius * 0.2, endRadius: radius))
            }
        }
        .opacity(0.7)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func wave(_ g: inout GraphicsContext, size: CGSize, y: CGFloat, hz: Double, time: Double, color: Color, intensity: Double) {
        let amplitude = size.height * 0.06 * intensity
        let wavelength = size.width / max(2, hz / 8)
        var path = Path()
        var x: CGFloat = 0
        while x <= size.width {
            let yy = y + sin(x / wavelength * 2 * .pi + time * hz * 0.05) * amplitude
            if x == 0 { path.move(to: CGPoint(x: x, y: yy)) } else { path.addLine(to: CGPoint(x: x, y: yy)) }
            x += 3
        }
        g.stroke(path, with: .color(color.opacity(0.35 * intensity)), lineWidth: 1.4)
    }
}
