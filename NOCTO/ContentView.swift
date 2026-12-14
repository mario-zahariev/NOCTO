import SwiftUI
import NOCTOCore

struct ContentView: View {
    private enum Phase {
        case loading
        case failed(String)
        case ready([Venue], OperationalSnapshot)
    }

    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var favorites = FavoritesManager()
    @StateObject private var locationManager = LocationManager()
    @State private var phase = Phase.loading
    @State private var generation = UUID()
    private let repository: VenueRepository

    init(repository: VenueRepository = VenueRepository()) {
        self.repository = repository
    }

    var body: some View {
        ZStack {
            NoctoTheme.background.ignoresSafeArea()
            switch phase {
            case .loading:
                ProgressView("Зареждане...").tint(NoctoTheme.accent)
            case .failed(let reason):
                ContentUnavailableView {
                    Label("Неуспешно зареждане", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(reason)
                } actions: {
                    Button("Опитай отново") { generation = UUID() }
                }
            case .ready(let venues, let snapshot):
                tabs(venues, snapshot: snapshot)
            }
        }
        .task(id: generation) { await load(generation) }
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            if newPhase == .background { locationManager.enterBackground() }
            if newPhase == .active { locationManager.enterForeground() }
        }
        .task(id: scenePhase) {
            if scenePhase == .active {
                await NoctoLiveActivityHandler.shared.endLegacyActivities()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func load(_ token: UUID) async {
        let startedAt = Date()
        phase = .loading
        do {
            let venues = try await repository.loadVenues()
            try Task.checkCancellation()
            guard token == generation else { return }
            guard !venues.isEmpty, venues.allSatisfy({ $0.editorial != nil }) else {
                throw VenueDataSourceError.local(.invalidData)
            }
            let snapshot = OperationalSnapshot(
                loadLatencyMs: Int(Date().timeIntervalSince(startedAt) * 1000),
                didLoadSucceed: true, lastErrorMessage: nil, venues: venues
            )
            phase = .ready(venues, snapshot)
        } catch {
            guard token == generation, !Task.isCancelled else { return }
            phase = .failed(error.localizedDescription)
        }
    }

    private var nearby: HomeView.Nearby {
        HomeView.Nearby(
            sample: locationManager.lastKnownLocation == nil ? nil : locationManager.sample,
            wantsNearby: locationManager.wantsNearby,
            notice: locationManager.notice,
            toggle: {
                if locationManager.wantsNearby {
                    locationManager.useEditorialOrder()
                } else {
                    locationManager.requestAccess()
                }
            }
        )
    }

    private func tabs(_ venues: [Venue], snapshot: OperationalSnapshot) -> some View {
        TabView {
            HomeView(venues: venues, favorites: favorites, location: nearby)
                .tabItem { Label("Начало", systemImage: "house") }
            AllVenuesMapView(venues: venues)
                .tabItem { Label("Карта", systemImage: "map") }
            FavoritesView(venues: venues, favorites: favorites)
                .tabItem { Label("Любими", systemImage: "heart") }
            ProfileView(
                favoritesCount: favorites.favoriteVenues(in: venues).count,
                snapshot: snapshot, venues: venues, favorites: favorites
            )
            .tabItem { Label("Профил", systemImage: "person.crop.circle") }
        }
        .tint(NoctoTheme.accent)
    }
}
