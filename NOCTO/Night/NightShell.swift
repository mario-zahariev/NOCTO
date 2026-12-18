import SwiftUI
import Combine
import NOCTOCore

final class NightSession: ObservableObject {
    enum Mode: String, CaseIterable {
        case now = "Сега"
        case chosen = "Избран час"
        case plan = "Планиране"
    }

    @Published var tab = NoctoTab.home
    @Published var paths: [NoctoTab: [UUID]] = [:]
    @Published var mapTarget: UUID?
    @Published private(set) var mode = Mode.now
    @Published private(set) var moment = SofiaNight(now: Date())

    init() {
        if moment.isDaytime { choose(.plan) }
    }

    func refresh() {
        guard mode == .now else { return }
        moment = SofiaNight(now: Date())
    }

    func choose(_ next: Mode) {
        mode = next
        switch next {
        case .now: moment = SofiaNight(now: Date())
        case .chosen: moment = moment.selecting(moment.step)
        case .plan:
            let now = SofiaNight(now: Date())
            let today = SofiaNight.calendar.startOfDay(for: Date())
            let noon = SofiaNight.calendar.date(byAdding: .hour, value: 12, to: today) ?? Date()
            let tonight = now.minute >= 1440 ? SofiaNight(now: noon) : now
            moment = tonight.selecting(15)
        }
    }

    func move(to step: Int) {
        if mode == .now { mode = moment.isDaytime ? .plan : .chosen }
        moment = moment.selecting(step)
    }

    func status(_ venue: Venue) -> SofiaNight.Status {
        moment.status(venue.editorial?.schedule)
    }

    func open(_ venue: Venue) {
        paths[tab] = [venue.id]
    }

    func showMap(_ venue: Venue? = nil) {
        paths[.map] = []
        if let venue { mapTarget = venue.id }
        tab = .map
    }

    func activate(_ next: NoctoTab) {
        if tab == next { paths[next] = [] }
        tab = next
    }
}

struct NightShell: View {
    let venues: [Venue]
    let snapshot: OperationalSnapshot
    let nearby: HomeView.Nearby
    @StateObject private var session = NightSession()
    @EnvironmentObject private var favorites: FavoritesManager
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceTransparency) private var systemOpaque
    @AppStorage("night.opaque") private var opaque = false
    @AppStorage("night.haptics") private var haptics = true

    private var systemTabs: Bool { voiceOver || typeSize >= .accessibility3 }

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $session.tab) {
                ForEach(NoctoTab.allCases, id: \.self) { tab in
                    stack(tab)
                        .tag(tab)
                        .tabItem { Label(tab.title, systemImage: tab.symbol) }
                        .toolbar(systemTabs ? .visible : .hidden, for: .tabBar)
                }
            }
            // Reserve real layout height outside TabView; its map can extend through a safe-area inset.
            if !systemTabs {
                HorizonTabBar(selection: session.tab, activate: session.activate)
            }
        }
        .environmentObject(session)
        .environment(\.nightOpaque, systemOpaque || opaque)
        .tint(NoctoTheme.accent)
        .sensoryFeedback(.selection, trigger: session.tab) { _, _ in haptics }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                session.refresh()
                let delay = 60 - Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            }
        }
    }

    private func stack(_ tab: NoctoTab) -> some View {
        NavigationStack(path: Binding(
            get: { session.paths[tab] ?? [] },
            set: { session.paths[tab] = $0 }
        )) {
            page(tab)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: UUID.self) { identifier in
                    if let venue = venues.first(where: { $0.id == identifier }) {
                        VenueDetailView(venue: venue, favorites: favorites)
                            .toolbar(.visible, for: .navigationBar)
                    }
                }
        }
    }

    @ViewBuilder
    private func page(_ tab: NoctoTab) -> some View {
        switch tab {
        case .home: NightHome(venues: venues, nearby: nearby)
        case .map: AllVenuesMapView(venues: venues, nearby: nearby)
        case .favorites: FavoritesView(venues: venues, favorites: favorites)
        case .pulse: NightPulse(venues: venues)
        case .profile: NightProfile(venues: venues, snapshot: snapshot)
        }
    }
}
