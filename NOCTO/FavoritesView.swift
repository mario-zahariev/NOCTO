import SwiftUI
import NOCTOCore

struct FavoritesView: View {
    let venues: [Venue]
    @ObservedObject var favorites: FavoritesManager
    @EnvironmentObject private var session: NightSession
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var onlyOpen = false
    @State private var recent: Venue?

    var body: some View {
        let saved = favorites.favoriteVenues(in: venues)
        let filtered = saved.filter { !onlyOpen || session.status($0).isOpen }
        NightPage {
            let header = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout())
            header {
                Text("Любими").font(.title.bold())
                if !typeSize.isAccessibilitySize { Spacer() }
                Text("\(saved.count) запазени").font(.caption).foregroundStyle(NoctoTheme.textSecondary)
            }
            if saved.isEmpty {
                empty
            } else {
                Toggle("Отворени в \(session.moment.time)", isOn: $onlyOpen)
                    .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                if filtered.isEmpty {
                    Text("Няма потвърдени отворени места сред любимите ти за този час.").nightPanel()
                    Button("Покажи всички") { onlyOpen = false }
                }
                ForEach(filtered) { place in
                    NightRow(venue: place, saved: true) { recent = $0 }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let place = recent, !favorites.isFavorite(place.id) {
                HStack {
                    Text("Премахна \(place.name)").font(.subheadline)
                    Spacer()
                    Button("Отмени") {
                        if !favorites.isFavorite(place.id) { favorites.toggle(place.id) }
                        recent = nil
                    }
                    .frame(minHeight: 44)
                }
                .nightPanel().padding(.horizontal)
                .task(id: place.id) {
                    do { try await Task.sleep(for: .seconds(7)) } catch { return }
                    if recent?.id == place.id { recent = nil }
                }
            }
        }
        .onDisappear { recent = nil }
    }

    private var empty: some View {
        VStack(spacing: 16) {
            Image(systemName: "heart").font(.title2).foregroundStyle(NoctoTheme.accent)
                .padding().background(NoctoTheme.accent.opacity(0.08), in: Circle())
            Text("Няма запазени места").font(.title3.bold())
            Text("Докосни сърцето до заведение, за да го намериш тук.")
                .font(.subheadline).foregroundStyle(NoctoTheme.textSecondary)
            Button("Открий места за вечерта") {
                session.paths[.home] = []
                session.tab = .home
            }
            .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.large)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .nightPanel(glass: true)
        .padding(.top, typeSize.isAccessibilitySize ? 12 : 70)
    }
}
