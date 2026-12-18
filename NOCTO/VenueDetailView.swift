import SwiftUI
import MapKit
import NOCTOCore

struct VenueDetailView: View {
    let venue: Venue
    @ObservedObject var favorites: FavoritesManager
    @EnvironmentObject private var session: NightSession
    @Environment(\.openURL) private var openURL
    @State private var searchFailed = false
    @State private var expanded = false

    var body: some View {
        NightPage {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(venue.type.cardLabel).font(.caption.bold()).foregroundStyle(NoctoTheme.accent)
                    Text(venue.name).font(.title.bold()).accessibilityAddTraits(.isHeader)
                    NightStatus(status: session.status(venue))
                }
                Spacer()
                NightHeart(venue: venue, detail: true)
            }
            if OneHorizon.enabled && [.home, .map].contains(session.tab) {
                HorizonEdge(reach: 120)
            }
            LightAxis(compact: true)
            Text("За мястото").font(.headline)
            Text(venue.description).font(.subheadline)
            if let info = venue.editorial {
                program(info)
                location(info)
                sources(info)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: "\(venue.name) · \(venue.address)\n\(venue.editorial?.source?.absoluteString ?? "")") {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Сподели мястото")
            }
        }
    }

    private func program(_ info: VenueEditorial) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("План за вечерта").font(.headline)
            Text(info.music).font(.subheadline)
            if info.schedule.status == .weekly {
                let day = session.moment.weekday
                let hours = info.schedule.days.first(where: { $0.day == day })
                Text("\(day.shortLabel) · \(hours?.display ?? "Няма график за този ден")")
                    .font(.subheadline.bold()).monospacedDigit().foregroundStyle(NoctoTheme.accent)
                DisclosureGroup("Седмичен график", isExpanded: $expanded) {
                    ForEach(VenueSchedule.Day.allCases, id: \.self) { weekday in
                        let range = info.schedule.days.first(where: { $0.day == weekday })?.display
                        HStack(alignment: .top) {
                            Text(weekday.shortLabel)
                            Spacer()
                            Text(range ?? "Не е потвърдено").multilineTextAlignment(.trailing)
                        }
                        .font(.footnote.monospacedDigit()).padding(.top, 6)
                    }
                }
                Text("Възможни са промени за отделни събития. Провери източника за избраната дата.")
                    .font(.footnote).foregroundStyle(NoctoTheme.textSecondary)
            } else {
                Text(info.schedule.status.label).font(.subheadline.bold())
            }
        }
        .nightPanel(glass: !(OneHorizon.enabled && [.home, .map].contains(session.tab)))
    }

    @ViewBuilder private func location(_ info: VenueEditorial) -> some View {
        HStack {
            Text("Локация").font(.headline)
            Spacer()
            if venue.isMapVisible {
                Button("Виж на картата") { session.showMap(venue) }.font(.footnote.bold()).frame(minHeight: 44)
            }
        }
        if venue.isMapVisible {
            Map(initialPosition: .region(MKCoordinateRegion(
                center: venue.coordinate, span: MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008)
            )), interactionModes: []) {
                Annotation(venue.mapLabel, coordinate: venue.coordinate) { SignalDot() }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .frame(height: 154).clipShape(RoundedRectangle(cornerRadius: 14))
        }
        Text(venue.address).font(.subheadline.bold())
        Text("Точният вход не е потвърден.").font(.footnote).foregroundStyle(NoctoTheme.textSecondary)
        if let hint = info.entranceHint { Text(hint).font(.footnote) }
        if let url = addressSearchURL {
            Button("Потърси адреса в Карти") {
                openURL(url) { accepted in searchFailed = !accepted }
            }
            .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.large)
            if searchFailed { Text("Карти не се отвори. Провери адреса по-горе и опитай отново.") }
        }
    }

    private func sources(_ info: VenueEditorial) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let source = info.source {
                Link("Източник за мястото", destination: source).frame(minHeight: 44)
            }
            if let source = info.scheduleSource, source != info.source {
                Link("Източник за работното време", destination: source).frame(minHeight: 44)
            }
            Text("Няма потвърдена снимка на заведението")
                .font(.caption).foregroundStyle(NoctoTheme.textSecondary)
        }
    }

    private var addressSearchURL: URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "maps.apple.com"
        components.queryItems = [URLQueryItem(name: "q", value: "\(venue.name), \(venue.address)")]
        return components.url
    }
}
