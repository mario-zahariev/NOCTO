import SwiftUI
import CoreLocation
import NOCTOCore

struct NightHome: View {
    let venues: [Venue]
    let nearby: HomeView.Nearby
    @EnvironmentObject private var session: NightSession
    @State private var ranked: [Venue]?

    var body: some View {
        let places = ranked ?? venues
        let available = places.filter { session.status($0).isOpen }
        let featured = ranked == nil ? available.first : places.first
        NightPage {
            header
            if let notice = nearby.notice {
                Text(notice).font(.footnote).foregroundStyle(NoctoTheme.textSecondary)
            }
            LightAxis()
            if ranked != nil {
                Text("По разстояние до ориентирите").font(.headline)
            }
            if let featured {
                HStack {
                    Text("Във фокус").font(.headline)
                    Spacer()
                    Text("\(available.count) отворени по график")
                        .foregroundStyle(NoctoTheme.textSecondary).font(.caption)
                }
                if OneHorizon.enabled {
                    HorizonEdge()
                }
                NightRow(venue: featured, featured: true)
            } else {
                Text("Няма потвърдени отворени места за този час.")
                    .font(.subheadline).foregroundStyle(NoctoTheme.textSecondary)
            }
            HStack {
                Text("Тази вечер в София").font(.headline)
                Spacer()
                Button("Виж картата") {
                    let mapped = featured.flatMap { $0.isMapVisible ? $0 : nil }
                    session.showMap(OneHorizon.enabled || OneHorizon.journey ? mapped : nil)
                }
                .font(.footnote.weight(.semibold)).frame(minHeight: 44)
                .accessibilityIdentifier("home-show-map")
            }
            ForEach(places.filter { $0.id != featured?.id }) { place in
                NightRow(venue: place)
            }
            if ranked != nil {
                Text("Без потвърден ориентир").font(.headline)
                ForEach(venues.filter { !$0.isMapVisible }) { NightRow(venue: $0) }
            }
        }
        .onChange(of: nearby.sample, initial: true) { _, sample in
            ranked = sample.map { origin in
                ProximityRanker.rank(venues: venues.filter(\.isMapVisible), from: origin.coordinate).map(\.venue)
            }
        }
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                title.fixedSize()
                Spacer()
                locationButton.fixedSize()
            }
            VStack(alignment: .leading) {
                title
                locationButton
            }
        }
    }

    private var title: some View {
        HStack(spacing: 8) {
            if !OneHorizon.enabled && !OneHorizon.journey {
                NightMark().frame(width: 30, height: 30).accessibilityHidden(true)
            }
            Text("Начало").font(.title.bold()).accessibilityAddTraits(.isHeader)
        }
    }

    private var locationButton: some View {
        Button(action: nearby.toggle) {
            Label(nearby.wantsNearby ? "По подбор" : "Наблизо", systemImage: "location")
                .font(.footnote.weight(.semibold)).frame(minHeight: 44)
        }
        .accessibilityIdentifier("nearby-order")
    }
}

// Geometry of the owner's NOCTO master in its original 100-unit coordinate space.
struct NightMark: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 100, y: size.height / 100)
            let shape = Path(roundedRect: CGRect(x: 0, y: 0, width: 100, height: 100), cornerRadius: 22.5)
            context.fill(shape, with: .color(NoctoTheme.background))
            let mark = Path { path in
                path.move(to: CGPoint(x: 27, y: 82))
                path.addLine(to: CGPoint(x: 27, y: 18))
                path.addLine(to: CGPoint(x: 38, y: 35))
                path.addCurve(to: CGPoint(x: 50, y: 46), control1: CGPoint(x: 41, y: 23), control2: CGPoint(x: 47, y: 24))
                path.addLine(to: CGPoint(x: 73, y: 82))
                path.addLine(to: CGPoint(x: 73, y: 18))
            }
            for (width, alpha) in [(23.8, 0.03), (12.75, 0.055), (8.5, 1.0)] {
                context.stroke(mark, with: .color(Color(hex: "#EAE4DB").opacity(alpha)),
                               style: StrokeStyle(lineWidth: CGFloat(width), lineCap: .round, lineJoin: .round))
            }
            let amber = Color(hex: "#C8814A")
            context.fill(Path(ellipseIn: CGRect(x: 51.16, y: 52.62, width: 17, height: 17)), with: .color(amber.opacity(0.11)))
            context.fill(Path(ellipseIn: CGRect(x: 56.16, y: 57.62, width: 7, height: 7)), with: .color(amber))
            context.fill(Path(ellipseIn: CGRect(x: 57.61, y: 59.07, width: 2.1, height: 2.1)), with: .color(.white.opacity(0.46)))
        }
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.white.opacity(0.18)))
    }
}

struct NightRow: View {
    let venue: Venue
    var featured = false
    var saved = false
    var removed: ((Venue) -> Void)?
    @EnvironmentObject private var session: NightSession

    var body: some View {
        let status = session.status(venue)
        let prefix = saved ? "favorite-row-" : (featured ? "featured-row-" : "venue-row-")
        HStack(alignment: .top, spacing: 6) {
            Button { session.open(venue) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(venue.type.cardLabel)
                        .font(.caption2.bold()).tracking(1)
                        .foregroundStyle(featured ? NoctoTheme.accent : NoctoTheme.textSecondary)
                    Text(venue.name).font(featured ? .title2.bold() : .title3.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(venue.address).font(.footnote).foregroundStyle(NoctoTheme.textSecondary)
                    NightStatus(status: status)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(CardPressStyle())
            .accessibilityIdentifier(prefix + venue.id.uuidString)
            .accessibilityLabel(venue.name)
            .accessibilityValue("\(venue.address), \(status.label)")
            VStack(spacing: 10) {
                NightHeart(venue: venue, removed: removed)
                if featured && !OneHorizon.enabled { SignalDot() }
            }
        }
        .background(alignment: .trailing) {
            if featured && !OneHorizon.enabled {
                StreetPattern()
                    .frame(width: 125)
                    .mask(LinearGradient(colors: [.clear, .white], startPoint: .leading, endPoint: .trailing))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .modifier(HomeRowSurface(experiment: OneHorizon.enabled && !saved, featured: featured))
    }
}

private struct StreetPattern: View {
    var body: some View {
        Canvas { context, size in
            let grid = Path { path in
                for index in 0...3 {
                    let offset = CGFloat(index) * 41
                    path.move(to: CGPoint(x: offset, y: 0))
                    path.addLine(to: CGPoint(x: offset - 6, y: size.height))
                    path.move(to: CGPoint(x: 0, y: offset))
                    path.addLine(to: CGPoint(x: size.width, y: offset - 7))
                }
            }
            context.stroke(grid, with: .color(.white.opacity(0.13)), lineWidth: 0.8)
        }
    }
}

struct SignalDot: View {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || OneHorizon.lessMotion }
    @State private var radiating = false

    var body: some View {
        ZStack {
            Circle().stroke(NoctoTheme.accent.opacity(0.4))
                .scaleEffect(radiating && !reduceMotion ? 1.2 : 0.5)
                .opacity(radiating && !reduceMotion ? 0 : 1)
            Circle().fill(NoctoTheme.accent).frame(width: 10, height: 10).shadow(color: NoctoTheme.accent, radius: 6)
        }
        .frame(width: 44, height: 44)
        .accessibilityHidden(true)
        .onAppear {
            if !reduceMotion {
                withAnimation(.easeOut(duration: 2.8).repeatForever(autoreverses: false)) { radiating = true }
            }
        }
    }
}

struct NightHeart: View {
    let venue: Venue
    var detail = false
    var removed: ((Venue) -> Void)?
    @EnvironmentObject private var favorites: FavoritesManager
    @AppStorage("night.haptics") private var haptics = true
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || OneHorizon.lessMotion }

    var body: some View {
        let saved = favorites.isFavorite(venue.id)
        Button {
            favorites.toggle(venue.id)
            if saved { removed?(venue) }
            if haptics { Haptics.tap() }
        } label: {
            Image(systemName: saved ? "heart.fill" : "heart")
                .font(.title3.weight(.medium))
                .foregroundStyle(saved ? NoctoTheme.accent : NoctoTheme.textSecondary)
                .symbolEffect(.bounce, value: !reduceMotion && saved)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(detail ? "detail-favorite" : "favorite-toggle-\(venue.id.uuidString)")
        .accessibilityLabel(saved ? "Премахни от любими" : "Добави в любими")
        .accessibilityValue(venue.name)
    }
}

private struct HomeRowSurface: ViewModifier {
    let experiment: Bool
    let featured: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if experiment {
            content
                .padding(.vertical, featured ? 12 : 8)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(.white.opacity(0.13)).frame(height: 1).allowsHitTesting(false)
                }
        } else {
            content.nightPanel(glass: featured)
        }
    }
}
