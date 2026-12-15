import SwiftUI
import NOCTOCore

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var selection: NoctoTab = .home
    @StateObject private var favorites = FavoritesManager()
    @StateObject private var locationManager = LocationManager()
    @State private var venues: [Venue] = []
    @State private var loadError: String?
    @State private var isLoading = true
    @State private var loadLatencyMs = 0
    @State private var lastLoadSucceeded = false

    private let repository: VenueRepository

    init(repository: VenueRepository = VenueRepository()) {
        self.repository = repository
    }

    var body: some View {
        ZStack {
            NoctoTheme.background.ignoresSafeArea()

            if isLoading {
                ProgressView("Зареждане...")
                    .tint(NoctoTheme.accent)
            } else if let loadError {
                ContentUnavailableView(
                    "Неуспешно зареждане",
                    systemImage: "exclamationmark.triangle",
                    description: Text(loadError)
                )
                .padding()
            } else {
                TabView(selection: $selection) {
                    ForEach(NoctoTab.allCases, id: \.self) { tab in
                        page(for: tab)
                            .tag(tab)
                            .tabItem { Label(tab.title, systemImage: tab.symbol) }
                            .toolbar(useSystemBar ? .visible : .hidden, for: .tabBar)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !useSystemBar {
                        NoctoTabBar(selection: $selection)
                    }
                }
                .tint(NoctoTheme.accent)
            }
        }
        .task {
            let startedAt = Date()
            isLoading = true
            loadError = nil
            do {
                venues = try await repository.loadVenues()
                lastLoadSucceeded = true
                locationManager.requestAccess()
            } catch is CancellationError {
                isLoading = false
                return
            } catch {
                loadError = error.localizedDescription
                lastLoadSucceeded = false
            }
            loadLatencyMs = Int(Date().timeIntervalSince(startedAt) * 1000)
            isLoading = false

        }
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            guard newPhase == .active, !isLoading else { return }
            Task {
                if #available(iOS 16.1, *) {
                    await NoctoLiveActivityHandler.shared.sync(with: snapshot)
                }
            }
        }
        .onChange(of: isLoading, initial: false) { _, loading in
            guard loading == false, scenePhase == .active else { return }
            Task {
                if #available(iOS 16.1, *) {
                    await NoctoLiveActivityHandler.shared.sync(with: snapshot)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var useSystemBar: Bool {
        voiceOver || dynamicTypeSize.isAccessibilitySize
    }

    @ViewBuilder
    private func page(for tab: NoctoTab) -> some View {
        switch tab {
        case .home:
            HomeView(venues: displayedVenues, favorites: favorites)
        case .map:
            AllVenuesMapView(venues: venues)
        case .favorites:
            FavoritesView(venues: venues, favorites: favorites)
        case .pulse:
            NightPulseView(snapshot: snapshot)
        case .profile:
            ProfileView(
                favoritesCount: favorites.favoriteIDs.count,
                snapshot: snapshot,
                venues: venues,
                favorites: favorites
            )
        }
    }

    private var displayedVenues: [Venue] {
        guard let location = locationManager.lastKnownLocation else {
            return venues
        }

        return ProximityRanker.rank(venues: venues, from: location).map(\.venue)
    }

    private var snapshot: OperationalSnapshot {
        OperationalSnapshot(
            loadLatencyMs: loadLatencyMs,
            didLoadSucceed: lastLoadSucceeded,
            lastErrorMessage: loadError,
            venues: venues
        )
    }
}

private enum NoctoTab: CaseIterable, Hashable {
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

private struct NoctoTabBar: View {
    @Binding var selection: NoctoTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var indicator
    private let height: CGFloat = 66

    var body: some View {
        HStack(spacing: 0) {
            ForEach(NoctoTab.allCases, id: \.self) { tab in
                button(for: tab)
                    .frame(width: tab == .profile ? height : nil)
            }
        }
        .frame(maxWidth: 520)
        .frame(height: height)
        .background {
            ProfileDock()
                .fill(NoctoTheme.card)
                .overlay { ProfileDock().stroke(NoctoTheme.cardBorder, lineWidth: 1) }
                .shadow(color: NoctoTheme.background.opacity(0.45), radius: 8, y: 3)
                .allowsHitTesting(false)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: selection)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
    }

    private func button(for tab: NoctoTab) -> some View {
        let selected = selection == tab
        return Button {
            selection = tab
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 20, weight: .medium))
                    .frame(height: 23)
                Text(tab.title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 3)
            }
            .foregroundStyle(selected ? NoctoTheme.accent : NoctoTheme.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .top) {
                if selected {
                    Capsule()
                        .fill(NoctoTheme.accent)
                        .frame(width: 20, height: 3)
                        .matchedGeometryEffect(id: tab == .profile ? "profile" : "tabs", in: indicator)
                        .padding(.top, 6)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(tab.title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ProfileDock: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = rect.height / 2
        let left = rect.minX + radius
        let profile = rect.maxX - radius
        let neck = profile - radius
        let shoulder = neck - radius
        var path = Path()
        path.move(to: CGPoint(x: left, y: rect.minY))
        path.addLine(to: CGPoint(x: shoulder, y: rect.minY))
        path.addCurve(
            to: CGPoint(x: neck, y: rect.midY - radius * 0.22),
            control1: CGPoint(x: shoulder + radius * 0.68, y: rect.minY),
            control2: CGPoint(x: neck - radius * 0.4, y: rect.midY - radius * 0.22)
        )
        path.addCurve(
            to: CGPoint(x: profile, y: rect.minY),
            control1: CGPoint(x: neck + radius * 0.4, y: rect.midY - radius * 0.22),
            control2: CGPoint(x: profile - radius * 0.68, y: rect.minY)
        )
        path.addArc(
            center: CGPoint(x: profile, y: rect.midY), radius: radius,
            startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false
        )
        path.addCurve(
            to: CGPoint(x: neck, y: rect.midY + radius * 0.22),
            control1: CGPoint(x: profile - radius * 0.68, y: rect.maxY),
            control2: CGPoint(x: neck + radius * 0.4, y: rect.midY + radius * 0.22)
        )
        path.addCurve(
            to: CGPoint(x: shoulder, y: rect.maxY),
            control1: CGPoint(x: neck - radius * 0.4, y: rect.midY + radius * 0.22),
            control2: CGPoint(x: shoulder + radius * 0.68, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: left, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: left, y: rect.midY), radius: radius,
            startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

#Preview("NOCTO Tab Bar") {
    struct PreviewBar: View {
        @State private var selection: NoctoTab = .home

        var body: some View {
            NoctoTheme.background
                .ignoresSafeArea()
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    NoctoTabBar(selection: $selection)
                }
        }
    }

    return PreviewBar()
}
