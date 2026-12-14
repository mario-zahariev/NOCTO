import SwiftUI
import NOCTOCore
import CoreLocation
#if DEBUG
import QuartzCore
import os
#endif

struct HomeView: View {
    let venues: [Venue]
    @ObservedObject var favorites: FavoritesManager
    struct Nearby {
        let sample: CLLocation?
        let wantsNearby: Bool
        let notice: String?
        let toggle: () -> Void
    }

    var location: Nearby?
    @State private var ranked: [Venue]?
    @GestureState private var isScrollInteracting = false
    #if DEBUG
    @State private var scrollHitchMonitor = DebugScrollHitchMonitor(tag: "HomeView.Scroll")
    #endif

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 14) {
                    HeroParallaxCard(title: "NOCTO", subtitle: "Интелигентен гид за нощна София")
                        .padding(.horizontal, 16)

                    catalogueRows
                }
                .padding(.vertical, 10)
            }
            .scrollInteractionActive(isScrollInteracting)
            .simultaneousGesture(
                DragGesture(minimumDistance: 2)
                    .updating($isScrollInteracting) { _, state, _ in
                        state = true
                    }
            )
            .transaction { transaction in
                if isScrollInteracting {
                    transaction.disablesAnimations = true
                }
            }
            .onChange(of: isScrollInteracting, initial: false) { _, isInteracting in
                handleScrollInteractionChange(isInteracting)
            }
            .onDisappear {
                stopScrollPerformanceTracking()
            }
            .background(NoctoTheme.background.ignoresSafeArea())
            .navigationTitle("Начало")
            .toolbar {
                if let location {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(location.wantsNearby ? "По подбор" : "Наблизо", action: location.toggle)
                            .accessibilityIdentifier("nearby-order")
                    }
                }
            }
            .onChange(of: location?.sample, initial: true) { _, _ in
                ranked = (location?.sample).map { origin in
                    ProximityRanker.rank(venues: venues.filter(\.isMapVisible), from: origin.coordinate).map(\.venue)
                }
            }
        }
    }
}

private extension HomeView {
    @ViewBuilder
    var catalogueRows: some View {
        if let ranked, location?.sample != nil {
            section("По разстояние до ориентирите")
            rows(ranked)
            let hidden = venues.filter { !$0.isMapVisible }
            if !hidden.isEmpty {
                section("Без потвърден ориентир")
                rows(hidden)
            }
        } else {
            if let notice = location?.notice { section(notice) }
            rows(venues)
        }
    }

    func section(_ title: String) -> some View {
        Text(title)
            .font(.subheadline)
            .foregroundStyle(NoctoTheme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
    }

    func rows(_ items: [Venue]) -> some View {
        ForEach(items) { venue in
            VenueCard(
                venue: venue,
                favorites: favorites,
                rowIdentifier: "venue-row-\(venue.id.uuidString)",
                isFavorite: favorites.isFavorite(venue.id),
                badge: VenueSignalResolver.badge(for: venue),
                onToggleFavorite: {
                    favorites.toggle(venue.id)
                    Haptics.tap()
                }
            )
            .padding(.horizontal, 16)
        }
    }

    func handleScrollInteractionChange(_ isInteracting: Bool) {
        #if DEBUG
        if isInteracting {
            scrollHitchMonitor.beginTracking()
        } else {
            scrollHitchMonitor.endTracking()
        }
        #endif
    }

    func stopScrollPerformanceTracking() {
        #if DEBUG
        scrollHitchMonitor.endTracking()
        #endif
    }
}

#if DEBUG
@MainActor
private final class DebugScrollHitchMonitor: NSObject {
    private let tag: String
    private let logger = Logger(subsystem: "com.mario.NOCTO", category: "Performance")
    private var displayLink: CADisplayLink?
    private var previousTimestamp: CFTimeInterval = 0
    private var lastLoggedTimestamp: CFTimeInterval = 0

    init(tag: String) {
        self.tag = tag
    }

    func beginTracking() {
        guard displayLink == nil else { return }
        previousTimestamp = 0
        lastLoggedTimestamp = 0

        let displayLink = CADisplayLink(target: self, selector: #selector(handleFrame))
        displayLink.add(to: .main, forMode: .common)
        self.displayLink = displayLink
        logger.debug("[\(self.tag, privacy: .public)] started")
    }

    func endTracking() {
        guard let displayLink else { return }
        displayLink.invalidate()
        self.displayLink = nil
        previousTimestamp = 0
        logger.debug("[\(self.tag, privacy: .public)] stopped")
    }

    @objc private func handleFrame(_ displayLink: CADisplayLink) {
        guard previousTimestamp > 0 else {
            previousTimestamp = displayLink.timestamp
            return
        }

        let frameDelta = displayLink.timestamp - previousTimestamp
        previousTimestamp = displayLink.timestamp

        let expected = displayLink.targetTimestamp - displayLink.timestamp
        guard expected > 0 else { return }
        let hitchThreshold = expected * 1.5
        guard frameDelta >= hitchThreshold else { return }

        let throttlingWindow: CFTimeInterval = 0.5
        guard displayLink.timestamp - lastLoggedTimestamp >= throttlingWindow else { return }
        lastLoggedTimestamp = displayLink.timestamp

        let milliseconds = Int((frameDelta * 1000).rounded())
        logger.debug("[\(self.tag, privacy: .public)] hitch \(milliseconds, privacy: .public)ms")
    }
}
#endif
