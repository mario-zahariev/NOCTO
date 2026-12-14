import SwiftUI
import NOCTOCore

struct FavoritesView: View {
    let venues: [Venue]
    @ObservedObject var favorites: FavoritesManager

    private var favoriteVenues: [Venue] {
        favorites.favoriteVenues(in: venues)
    }

    var body: some View {
        NavigationStack {
            Group {
                if favoriteVenues.isEmpty {
                    ContentUnavailableView(
                        "Няма запазени места",
                        systemImage: "heart.slash",
                        description: Text("Запазвай места от „Начало“ и ги дръж тук за вечерта.")
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(favoriteVenues) { venue in
                                VenueCard(
                                    venue: venue,
                                    favorites: favorites,
                                    rowIdentifier: "favorite-row-\(venue.id.uuidString)",
                                    isFavorite: true,
                                    badge: VenueSignalResolver.badge(for: venue),
                                    onToggleFavorite: {
                                        withAnimation {
                                            favorites.toggle(venue.id)
                                        }
                                        Haptics.tap()
                                    }
                                )
                                .padding(.horizontal, 16)
                            }
                        }
                        .padding(.vertical, 10)
                    }
                }
            }
            .background(NoctoTheme.background.ignoresSafeArea())
            .navigationTitle("Любими")
        }
    }
}
