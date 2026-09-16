import SwiftUI

struct RootView: View {
    @Environment(BinauralEngine.self) private var audio
    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable {
        case presets, faqs, explain
        var id: String { rawValue }
    }

    var body: some View {
        ZStack {
            BackgroundView()
            VisualizerView()
            ScrollView {
                VStack(spacing: 20) {
                    header
                    HeroView()
                    AmbientCard()
                    WaveformCard()
                    OtherAppsCard()
                    footer
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .onAppear {
            #if DEBUG
            DebugLaunch.apply(audio, sheet: $sheet)
            #endif
        }
        .sheet(item: $sheet) { which in
            Group {
                switch which {
                case .presets: PresetsSheet()
                case .faqs: FAQSheet()
                case .explain: ExplainerSheet()
                }
            }
            .environment(audio)
            .preferredColorScheme(.dark)
            .presentationBackground(BN.bg2)
            .presentationDragIndicator(.visible)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                HStack(spacing: 10) {
                    Circle().fill(BN.violet).frame(width: 8, height: 8).shadow(color: BN.violet.opacity(0.8), radius: 6)
                    Text("BINAURAL").font(BN.ui(15, .medium)).tracking(5).foregroundStyle(BN.ink(0.95))
                }
                Spacer()
                PillButton(title: "What are binaural beats?", icon: "info.circle") { sheet = .explain }
            }
            HStack(spacing: 8) {
                Circle().fill(BN.sky).frame(width: 5, height: 5)
                CapsLabel("headphones required", size: 10, tracking: 2.5, color: BN.ink(0.4))
            }
        }
        .padding(.top, 4)
    }

    private var footer: some View {
        Text("Binaural beats are an auditory illusion. Evidence is strongest for modest anxiety reduction in the alpha band; other effects vary by individual. Not a medical device.")
            .font(BN.ui(11)).foregroundStyle(BN.ink(0.3))
            .multilineTextAlignment(.center).lineSpacing(3)
            .padding(.horizontal, 12).padding(.top, 4)
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            barButton("Presets", icon: "list.star") { sheet = .presets }
            barButton("FAQs", icon: "questionmark.circle") { sheet = .faqs }
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 6)
        .background(BN.bg2)
        .overlay(alignment: .top) { Rectangle().fill(BN.ink(0.06)).frame(height: 1) }
    }

    private func barButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 13, weight: .medium))
                Text(title.uppercased()).font(BN.ui(11, .regular)).tracking(2).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(BN.ink(0.75))
            .frame(maxWidth: .infinity).frame(height: 42)
            .background(BN.controlFill, in: RoundedRectangle(cornerRadius: BN.radiusControl))
            .overlay(RoundedRectangle(cornerRadius: BN.radiusControl).stroke(BN.controlLine, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}
