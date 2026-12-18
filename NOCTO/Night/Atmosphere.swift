import SwiftUI
import NOCTOCore

private struct NightOpacityKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var nightOpaque: Bool {
        get { self[NightOpacityKey.self] }
        set { self[NightOpacityKey.self] = newValue }
    }
}

struct Atmosphere: View {
    @EnvironmentObject private var session: NightSession
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || OneHorizon.lessMotion }
    @Environment(\.nightOpaque) private var opaque

    private var levels: [Double] {
        switch session.moment.step {
        case 0...7: [0.12, 0.06, 0.09]
        case 8...19: [0.16, 0.11, 0.03]
        case 20...27: [0.15, 0.15, 0]
        case 28...35: [0.10, 0.17, 0]
        case 36...41: [0.07, 0.12, 0]
        default: [0.05, 0.08, 0.04]
        }
    }

    var body: some View {
        ZStack {
            NoctoTheme.background
            if !opaque {
                beam(NoctoTheme.accent, end: 0.02, spread: 0.27).opacity(levels[0])
                beam(NoctoTheme.ultraviolet, end: 0.65, spread: 0.22).opacity(levels[1])
                beam(Color(hex: "#D87A32"), end: 0.36, spread: 0.25).opacity(levels[2])
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.42), value: levels)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func beam(_ color: Color, end: CGFloat, spread: CGFloat) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            Path { path in
                path.move(to: CGPoint(x: size.width * 0.9, y: -20))
                path.addLine(to: CGPoint(x: size.width * 1.06, y: -20))
                path.addLine(to: CGPoint(x: size.width * (end + spread), y: size.height))
                path.addLine(to: CGPoint(x: size.width * (end - spread), y: size.height))
                path.closeSubpath()
            }
            .fill(LinearGradient(colors: [color, color.opacity(0)], startPoint: .top, endPoint: .bottom))
            .blur(radius: end < 0.1 ? 6 : 16)
        }
    }
}

private struct NightPanel: ViewModifier {
    let glass: Bool
    @Environment(\.nightOpaque) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: glass ? 20 : 16, style: .continuous)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background {
                shape.fill(NoctoTheme.card.opacity(glass && !opaque ? 0.74 : 1))
                if glass && !opaque {
                    shape.fill(LinearGradient(
                        colors: [NoctoTheme.accent.opacity(0.13), Color.clear, NoctoTheme.ultraviolet.opacity(0.18)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                    .background(.ultraThinMaterial, in: shape)
                }
            }
            .overlay {
                shape.strokeBorder(LinearGradient(
                    colors: [.white.opacity(contrast == .increased ? 0.5 : (glass ? 0.26 : 0.12)), NoctoTheme.cardBorder],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ), lineWidth: 1)
                .allowsHitTesting(false)
            }
    }
}

extension View {
    func nightPanel(glass: Bool = false) -> some View { modifier(NightPanel(glass: glass)) }
}

struct NightPage<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                content()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background { Atmosphere() }
        .foregroundStyle(Color(hex: "#F5F5F7"))
    }
}

struct NightChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(selected ? NoctoTheme.background : NoctoTheme.textPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(selected ? NoctoTheme.accent : Color(hex: "#1C202C"), in: Capsule())
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(CardPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct NightStatus: View {
    let status: SofiaNight.Status

    private var tint: Color {
        switch status {
        case let .open(_, left) where left <= 45: Color(hex: "#EE964F")
        case .open: NoctoTheme.accent
        default: NoctoTheme.textSecondary
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(tint).frame(width: 7, height: 7)
                .shadow(color: tint.opacity(status.isOpen ? 0.8 : 0), radius: 5)
            Text(status.label).font(.caption.weight(.semibold)).monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(tint)
    }
}
