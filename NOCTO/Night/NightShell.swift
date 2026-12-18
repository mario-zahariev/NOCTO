import SwiftUI
import Combine
import NOCTOCore

enum OneHorizon {
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.arguments.contains("--one-horizon")
    static let journey = ProcessInfo.processInfo.arguments.contains("--horizon-journey")
    static let monochrome = ProcessInfo.processInfo.arguments.contains("--horizon-mono")
    static let lessMotion = ProcessInfo.processInfo.arguments.contains("--horizon-reduce-motion")
    #else
    static let enabled = false
    static let journey = false
    static let monochrome = false
    static let lessMotion = false
    #endif

    static var time: Date {
        if journey {
            // Friday noon in Sofia; fixture only. Standard operation uses the real clock.
            return Date(timeIntervalSince1970: 1_797_588_000)
        }
        return Date()
    }
}

// One open contour replaces a glow. It stays legible without colour or animation.
struct HorizonNotch: Shape {
    func path(in rect: CGRect) -> Path {
        let start = min(rect.width * 0.30, 34)
        let end = min(start + 18, rect.width)
        return Path { path in
            path.move(to: CGPoint(x: 0, y: rect.maxY - 1))
            path.addLine(to: CGPoint(x: start, y: rect.maxY - 1))
            path.addQuadCurve(to: CGPoint(x: end, y: 1), control: CGPoint(x: start + 7, y: 1))
            path.addLine(to: CGPoint(x: rect.maxX, y: 1))
        }
    }
}

struct HorizonEdge: View {
    var reach: CGFloat = 88
    @Environment(\.accessibilityReduceMotion) private var systemLessMotion
    @State private var entered = false

    var body: some View {
        HorizonNotch()
            .trim(from: 0, to: entered || systemLessMotion || OneHorizon.lessMotion ? 1 : 0.38)
            .stroke(NoctoTheme.accent, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            .frame(width: reach, height: 7)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .onAppear {
                if systemLessMotion || OneHorizon.lessMotion {
                    entered = true
                } else {
                    withAnimation(.easeOut(duration: 0.24)) { entered = true }
                }
            }
    }
}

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
    @Published private(set) var moment = SofiaNight(now: OneHorizon.time)

    init() {
        if moment.isDaytime { choose(.plan) }
    }

    func refresh() {
        guard mode == .now else { return }
        moment = SofiaNight(now: OneHorizon.time)
    }

    func choose(_ next: Mode) {
        mode = next
        switch next {
        case .now: moment = SofiaNight(now: OneHorizon.time)
        case .chosen: moment = moment.selecting(moment.step)
        case .plan:
            let now = SofiaNight(now: OneHorizon.time)
            let today = SofiaNight.calendar.startOfDay(for: OneHorizon.time)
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
    @Environment(\.accessibilityReduceMotion) private var systemLessMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceTransparency) private var systemOpaque
    @AppStorage("night.opaque") private var opaque = false
    @AppStorage("night.haptics") private var haptics = true

    private var isJourneyTab: Bool { [.home, .map].contains(session.tab) }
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
                    .padding(.horizontal, OneHorizon.enabled && isJourneyTab ? 10 : 0)
            }
        }
        .saturation(OneHorizon.monochrome ? 0 : 1)
        .transaction { transaction in
            if OneHorizon.lessMotion || (OneHorizon.enabled && systemLessMotion) {
                transaction.animation = nil
                transaction.disablesAnimations = true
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
