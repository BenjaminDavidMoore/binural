import SwiftUI

/// The web app's palette: near-black navy, violet + sky-blue accents, white at graded opacities.
enum BN {
    static let bg = Color(hex: 0x050608)
    static let bg2 = Color(hex: 0x0A0C12)
    static let violet = Color(hex: 0xA78BFA)
    static let blue = Color(hex: 0x60A5FA)
    static let sky = Color(hex: 0x7DD3FC)
    static let green = Color(hex: 0x6EE7B7)
    static let amber = Color(hex: 0xFCD34D)

    static func ink(_ alpha: Double) -> Color { .white.opacity(alpha) }
    static let cardFill = ink(0.02)
    static let cardLine = ink(0.05)
    static let controlFill = ink(0.06)
    static let controlLine = ink(0.08)

    static let radiusCard: CGFloat = 18
    static let radiusControl: CGFloat = 12
    static let radiusSmall: CGFloat = 8

    static func ui(_ size: CGFloat, _ weight: Font.Weight = .light) -> Font { .system(size: size, weight: weight) }
    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .ultraLight, design: .default) }
    static func mono(_ size: CGFloat) -> Font { .system(size: size, weight: .regular, design: .monospaced) }

    static let ease = Animation.easeInOut(duration: 0.18)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: Background

struct BackgroundView: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [BN.bg2, BN.bg], startPoint: .top, endPoint: .bottom)
            GeometryReader { geo in
                RadialGradient(colors: [BN.violet.opacity(0.18), .clear], center: .center, startRadius: 0, endRadius: geo.size.width * 0.8)
                    .frame(width: geo.size.width * 1.6, height: geo.size.height * 1.2)
                    .position(x: geo.size.width / 2, y: -geo.size.height * 0.1)
                RadialGradient(colors: [BN.blue.opacity(0.12), .clear], center: .center, startRadius: 0, endRadius: geo.size.width * 0.7)
                    .frame(width: geo.size.width * 1.4, height: geo.size.height)
                    .position(x: geo.size.width / 2, y: geo.size.height * 1.1)
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: Labels

/// Small uppercase tracking label — the web's `.ear-label` / `.card-title` / `.sub-label`.
struct CapsLabel: View {
    let text: String
    var size: CGFloat = 10
    var tracking: CGFloat = 3
    var color: Color = BN.ink(0.4)
    init(_ text: String, size: CGFloat = 10, tracking: CGFloat = 3, color: Color = BN.ink(0.4)) {
        self.text = text; self.size = size; self.tracking = tracking; self.color = color
    }
    var body: some View {
        Text(text.uppercased()).font(BN.ui(size, .regular)).tracking(tracking).foregroundStyle(color)
    }
}

// MARK: Card

struct Card<Content: View>: View {
    var title: String? = nil
    var subtitle: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if title != nil || subtitle != nil {
                HStack(alignment: .firstTextBaseline) {
                    if let title { CapsLabel(title, size: 11, color: BN.ink(0.55)) }
                    Spacer()
                    if let subtitle { Text(subtitle).font(BN.ui(11)).foregroundStyle(BN.ink(0.3)) }
                }
            }
            content
        }
        .padding(.horizontal, 20).padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BN.cardFill, in: RoundedRectangle(cornerRadius: BN.radiusCard))
        .overlay(RoundedRectangle(cornerRadius: BN.radiusCard).stroke(BN.cardLine, lineWidth: 1))
    }
}

struct SubSection<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CapsLabel(label)
            content
        }
        .padding(.top, 4)
    }
}

// MARK: Segmented control

struct Seg<T: Hashable>: View {
    let options: [T]
    @Binding var selection: T
    var scrolls = false
    let label: (T) -> String

    var body: some View {
        let row = HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                let active = option == selection
                Button { withAnimation(BN.ease) { selection = option } } label: {
                    Text(label(option).uppercased())
                        .font(BN.ui(12, .regular)).tracking(1.2)
                        .lineLimit(1).fixedSize()
                        .foregroundStyle(active ? .white : BN.ink(0.5))
                        .padding(.horizontal, 12).frame(height: 34)
                        .frame(maxWidth: scrolls ? nil : .infinity)
                        .background(active ? BN.violet.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: BN.radiusSmall))
                        .overlay(RoundedRectangle(cornerRadius: BN.radiusSmall).stroke(active ? BN.violet.opacity(0.4) : .clear, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.black.opacity(0.25), in: RoundedRectangle(cornerRadius: BN.radiusControl))
        .overlay(RoundedRectangle(cornerRadius: BN.radiusControl).stroke(BN.ink(0.04), lineWidth: 1))

        if scrolls {
            ScrollView(.horizontal, showsIndicators: false) { row }
        } else {
            row
        }
    }
}

// MARK: Buttons

struct NudgeButton: View {
    let symbol: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(symbol)
                .font(BN.ui(18, .light))
                .foregroundStyle(BN.ink(0.85))
                .frame(width: 36, height: 34)
                .background(BN.controlFill, in: RoundedRectangle(cornerRadius: BN.radiusSmall))
                .overlay(RoundedRectangle(cornerRadius: BN.radiusSmall).stroke(BN.controlLine, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }
}

struct PlayButton: View {
    let isPlaying: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(isPlaying ? "■" : "▶").font(BN.ui(13, .regular))
                Text(isPlaying ? "STOP" : "PLAY").font(BN.ui(12, .medium)).tracking(3)
            }
            .foregroundStyle(isPlaying ? .white : BN.ink(0.85))
            .frame(maxWidth: .infinity).frame(height: 46)
            .background(isPlaying ? BN.violet.opacity(0.22) : BN.controlFill, in: RoundedRectangle(cornerRadius: BN.radiusControl))
            .overlay(RoundedRectangle(cornerRadius: BN.radiusControl).stroke(isPlaying ? BN.violet.opacity(0.6) : BN.controlLine, lineWidth: 1))
            .shadow(color: isPlaying ? BN.violet.opacity(0.25) : .clear, radius: 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .animation(BN.ease, value: isPlaying)
    }
}

struct PillButton: View {
    let title: String
    var icon: String? = nil
    var prominent = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 12, weight: .medium)) }
                Text(title).font(BN.ui(12, .regular)).tracking(0.5)
            }
            .foregroundStyle(prominent ? .white : BN.ink(0.7))
            .padding(.horizontal, 14).frame(height: 34)
            .background(prominent ? BN.violet.opacity(0.18) : BN.controlFill, in: Capsule())
            .overlay(Capsule().stroke(prominent ? BN.violet.opacity(0.4) : BN.controlLine, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: Slider row

struct VolumeRow: View {
    let label: String
    @Binding var value: Double
    var body: some View {
        HStack(spacing: 12) {
            CapsLabel(label).frame(width: 60, alignment: .leading)
            Slider(value: $value, in: 0...1).tint(BN.violet)
            Text("\(Int((value * 100).rounded()))%")
                .font(BN.mono(11)).foregroundStyle(BN.ink(0.5))
                .frame(width: 40, alignment: .trailing)
        }
    }
}
