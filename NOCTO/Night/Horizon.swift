import SwiftUI

enum NoctoTab: CaseIterable, Hashable {
    case home, map, favorites, pulse, profile

    var title: LocalizedStringKey {
        switch self {
        case .home: "Начало"
        case .map: "Карта"
        case .favorites: "Любими"
        case .pulse: "Пулс"
        case .profile: "Профил"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house"
        case .map: "map"
        case .favorites: "heart"
        case .pulse: "waveform.path.ecg"
        case .profile: "person.crop.circle"
        }
    }
}

struct HorizonTabBar: View {
    let selection: NoctoTab
    @State private var trackSize = CGSize.zero
    @GestureState private var preview = Optional<NoctoTab>.none
    let activate: (NoctoTab) -> Void
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || OneHorizon.lessMotion }
    @Environment(\.nightOpaque) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @ScaledMetric(relativeTo: .caption) private var columnWidth: CGFloat = 56

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(NoctoTab.allCases, compact: false)
                .frame(minWidth: max(columnWidth, 48) * CGFloat(NoctoTab.allCases.count))
                .onGeometryChange(for: CGSize.self) { $0.size } action: { trackSize = $0 }
                .highPriorityGesture(scrub)
                .background {
                    HorizonTrack(position: selectedPosition, highContrast: contrast == .increased)
                        .animation(
                            reduceMotion ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.27),
                            value: preview ?? selection
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            VStack(spacing: 4) {
                row([.home, .map, .favorites], compact: true)
                row([.pulse, .profile], compact: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background {
            if OneHorizon.enabled && [.home, .map].contains(selection) {
                dockMaterial
            } else {
                legacyDockBackground
            }
        }
    }

    @ViewBuilder private var dockMaterial: some View {
        let shell = RoundedRectangle(cornerRadius: 28)
        if #available(iOS 26, *), !opaque {
            Color.clear.glassEffect(.regular, in: shell)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        } else {
            shell.fill(NoctoTheme.background)
                .overlay { shell.strokeBorder(.white.opacity(0.26)) }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var legacyDockBackground: some View {
        NoctoTheme.background
            .overlay(alignment: .top) {
                if !opaque {
                    LinearGradient(
                        colors: [NoctoTheme.background.opacity(0), NoctoTheme.background],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 18)
                    .offset(y: -18)
                }
            }
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
    }

    private func tab(at point: CGPoint) -> NoctoTab? {
        guard trackSize.width > 0, CGRect(origin: .zero, size: trackSize).contains(point) else { return nil }
        let tabs = NoctoTab.allCases
        let index = Int(point.x / trackSize.width * CGFloat(tabs.count))
        return tabs.indices.contains(index) ? tabs[index] : nil
    }

    private var scrub: some Gesture {
        DragGesture(minimumDistance: 9)
            .updating($preview) { value, state, _ in state = tab(at: value.location) }
            .onEnded { value in
                if let target = tab(at: value.location) { activate(target) }
            }
    }

    private var selectedPosition: CGFloat {
        let tabs = NoctoTab.allCases
        let index = tabs.firstIndex(of: preview ?? selection) ?? 0
        return (CGFloat(index) + 0.5) / CGFloat(tabs.count)
    }

    private func row(_ tabs: [NoctoTab], compact: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.self) { tab in
                let active = tab == selection
                let secondary = contrast == .increased ? NoctoTheme.textPrimary : NoctoTheme.textSecondary
                Button {
                    activate(tab)
                } label: {
                    VStack(spacing: compact ? 4 : 17) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 20, weight: .medium))
                            .frame(width: 24, height: 24)
                            .foregroundStyle(active ? NoctoTheme.accent : secondary)
                            .overlay(alignment: .top) {
                                if preview == tab && !reduceMotion {
                                    ContactLight().stroke(.white, lineWidth: 1.4)
                                        .frame(width: 18, height: 7).offset(y: -5)
                                }
                            }
                            .offset(y: active && !compact ? -4 : 0)
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.21), value: active)
                        Text(tab.title)
                            .font(.caption.weight(active ? .semibold : .medium))
                            .foregroundStyle(active ? NoctoTheme.textPrimary : secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, minHeight: compact ? 52 : 67, alignment: .top)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(tab.title))
                .accessibilityIdentifier("night-tab-\(tab)")
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
    }
}

// Interpolate the horizontal parameter, then evaluate the same quadratic at every frame.
private struct HorizonTrack: View, Animatable {
    var position: CGFloat
    let highContrast: Bool

    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let markerX = width * position
            let markerY = 41 - 24 * position * (1 - position)
            let line = Color(red: 183 / 255, green: 176 / 255, blue: 206 / 255)
                .opacity(highContrast ? 0.88 : 0.36)

            Path { path in
                path.move(to: CGPoint(x: 0, y: 41))
                path.addQuadCurve(to: CGPoint(x: width, y: 41), control: CGPoint(x: width / 2, y: 29))
                for index in 1..<5 {
                    let fraction = CGFloat(index) / 5
                    let level = 41 - 24 * fraction * (1 - fraction)
                    path.move(to: CGPoint(x: width * fraction, y: level))
                    path.addLine(to: CGPoint(x: width * fraction, y: level + 3))
                }
            }
            .stroke(
                LinearGradient(
                    stops: [
                        .init(color: line.opacity(0), location: 0),
                        .init(color: line, location: 0.10),
                        .init(color: line, location: 0.90),
                        .init(color: line.opacity(0), location: 1)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                lineWidth: 1
            )

            LinearGradient(
                colors: [NoctoTheme.accent.opacity(0), NoctoTheme.accent.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(width: 1, height: 11)
            .position(x: markerX, y: markerY - 6)

            Ellipse()
                .fill(
                    EllipticalGradient(
                        colors: [.white, NoctoTheme.accent, NoctoTheme.accent.opacity(0)],
                        center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
                    )
                )
                .frame(width: width * 0.152, height: 6)
                .shadow(color: NoctoTheme.accent.opacity(0.45), radius: 4)
                .position(x: markerX, y: markerY)
        }
    }
}

private struct ContactLight: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            for index in -1...1 {
                let side = CGFloat(index)
                path.move(to: CGPoint(x: rect.midX + side * 4, y: rect.maxY))
                path.addLine(to: CGPoint(x: rect.midX + side * 7, y: 1 + abs(side) * 2))
            }
        }
    }
}
