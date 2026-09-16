import SwiftUI

// MARK: Presets

struct PresetsSheet: View {
    @Environment(BinauralEngine.self) private var audio
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetScaffold(title: "Research-Backed Presets") {
            LazyVStack(spacing: 12) {
                ForEach(PRESETS) { p in
                    PresetCard(preset: p) {
                        audio.apply(p)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct PresetCard: View {
    let preset: Preset
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    CapsLabel(preset.band, size: 10, color: BN.violet)
                    Spacer()
                    Text(preset.evidence.rawValue.uppercased())
                        .font(BN.ui(9, .medium)).tracking(1.5)
                        .foregroundStyle(evidenceColor)
                        .padding(.horizontal, 8).frame(height: 20)
                        .background(evidenceColor.opacity(0.12), in: Capsule())
                }
                Text(preset.name).font(BN.ui(18, .regular)).foregroundStyle(BN.ink(0.95))
                Text(preset.effect).font(BN.ui(13)).foregroundStyle(BN.ink(0.6))
                HStack(spacing: 6) {
                    Text("\(FrequencyRules.format(preset.carrier)) Hz")
                    Text("·").foregroundStyle(BN.ink(0.3))
                    Text("\(FrequencyRules.format(preset.beat)) Hz beat")
                }
                .font(BN.mono(11)).foregroundStyle(BN.sky.opacity(0.85))
                Text(preset.note).font(BN.ui(12)).foregroundStyle(BN.ink(0.45)).lineSpacing(2)
                HStack(alignment: .bottom) {
                    Text(preset.citation).font(BN.ui(10)).foregroundStyle(BN.ink(0.3)).lineSpacing(2)
                    Spacer(minLength: 12)
                    Link(destination: preset.paperUrl) {
                        HStack(spacing: 4) {
                            Text("paper").font(BN.ui(10)).tracking(1)
                            Image(systemName: "arrow.up.right").font(.system(size: 8, weight: .medium))
                        }
                        .foregroundStyle(BN.sky.opacity(0.85))
                        .padding(.horizontal, 10).frame(height: 24)
                        .background(BN.sky.opacity(0.08), in: Capsule())
                    }
                }
                .padding(.top, 4)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BN.ink(0.03), in: RoundedRectangle(cornerRadius: BN.radiusCard))
            .overlay(RoundedRectangle(cornerRadius: BN.radiusCard).stroke(BN.ink(0.06), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private var evidenceColor: Color {
        switch preset.evidence {
        case .strong: return BN.green
        case .moderate: return BN.violet
        case .preliminary: return BN.amber
        }
    }
}

// MARK: FAQs

struct FAQSheet: View {
    @State private var expanded: String?

    var body: some View {
        SheetScaffold(title: "Frequently Asked Questions") {
            LazyVStack(spacing: 8) {
                ForEach(FAQS) { faq in
                    let open = expanded == faq.id
                    VStack(alignment: .leading, spacing: 10) {
                        Button {
                            withAnimation(BN.ease) { expanded = open ? nil : faq.id }
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(faq.q).font(BN.ui(14, .regular)).foregroundStyle(BN.ink(0.9)).multilineTextAlignment(.leading)
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.down").font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(BN.ink(0.4)).rotationEffect(.degrees(open ? 180 : 0))
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if open {
                            Text(styled(faq.a)).font(BN.ui(13)).foregroundStyle(BN.ink(0.6)).lineSpacing(3)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(open ? BN.ink(0.04) : BN.ink(0.02), in: RoundedRectangle(cornerRadius: BN.radiusControl))
                    .overlay(RoundedRectangle(cornerRadius: BN.radiusControl).stroke(open ? BN.violet.opacity(0.25) : BN.ink(0.05), lineWidth: 1))
                }
            }
        }
    }
}

// MARK: Explainer

struct ExplainerSheet: View {
    var body: some View {
        SheetScaffold(title: "What Are Binaural Beats?") {
            VStack(alignment: .leading, spacing: 22) {
                ForEach(WHAT_IS_BINAURAL) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        CapsLabel(section.heading, size: 11, color: BN.violet)
                        Text(styled(section.body)).font(BN.ui(14)).foregroundStyle(BN.ink(0.7)).lineSpacing(4)
                    }
                }
            }
        }
    }
}

// MARK: Scaffold

struct SheetScaffold<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundView()
                ScrollView {
                    content.padding(16).padding(.bottom, 24)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(BN.ink(0.7))
                    }
                    .accessibilityLabel("close")
                }
            }
            .toolbarBackground(BN.bg2, for: .navigationBar)
        }
    }
}
