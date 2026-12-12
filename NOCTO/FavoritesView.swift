import SwiftUI
import NOCTOCore

struct FavoritesView: View {
    let venues: [Venue]
    @ObservedObject var favorites: FavoritesManager

    private var favoriteVenues: [Venue] {
        venues.filter { favorites.isFavorite($0.id) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if favoriteVenues.isEmpty {
                    ContentUnavailableView(
                        "Няма запазени места",
                        systemImage: "heart.slash",
                        description: Text("Запазвай места от Начало или Карта и ги дръж тук за вечерта.")
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(favoriteVenues) { venue in
                                if venue.editorial != nil {
                                    VenueCard(
                                        venue: venue,
                                        isFavorite: true,
                                        badge: nil,
                                        onToggleFavorite: {
                                            favorites.toggle(venue.id)
                                            Haptics.tap()
                                        },
                                        detailFavorites: favorites
                                    )
                                    .padding(.horizontal, 16)
                                } else {
                                    NavigationLink {
                                        VenueDetailView(venue: venue, favorites: favorites)
                                    } label: {
                                        VenueCard(
                                            venue: venue,
                                            isFavorite: true,
                                            badge: VenueSignalResolver.badge(for: venue),
                                            onToggleFavorite: {
                                                withAnimation {
                                                    favorites.toggle(venue.id)
                                                }
                                                Haptics.tap()
                                            }
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.horizontal, 16)
                                }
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
