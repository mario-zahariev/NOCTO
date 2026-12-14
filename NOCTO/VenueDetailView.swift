import SwiftUI
import NOCTOCore
import MapKit
import UIKit

struct VenueDetailView: View {
    let venue: Venue
    @ObservedObject var favorites: FavoritesManager

    @State private var routeFailed = false
    @State private var cameraPosition: MapCameraPosition

    private var isFavorite: Bool {
        favorites.isFavorite(venue.id)
    }

    private var badge: NOCTOVenueBadge? {
        VenueSignalResolver.badge(for: venue)
    }

    init(venue: Venue, favorites: FavoritesManager) {
        self.venue = venue
        self.favorites = favorites
        _cameraPosition = State(
            initialValue: .region(
                MKCoordinateRegion(
                    center: venue.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                )
            )
        )
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                VenueDetailHero(
                    venue: venue,
                    badge: badge,
                    isFavorite: isFavorite,
                    onToggleFavorite: toggleFavorite
                )

                if let editorial = venue.editorial {
                    editorialSections(editorial)
                } else {
                    legacySections
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(NoctoTheme.background.ignoresSafeArea())
        .navigationTitle(venue.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var legacySections: some View {
        VenueDetailSection(title: "Локация") {
            VenueDetailRow(icon: "mappin.and.ellipse", title: "Адрес", value: venue.address, tint: NoctoTheme.accent)
            VenueDetailRow(
                icon: "clock",
                title: "Работно време",
                value: venue.workingHours.isEmpty ? "Не е потвърдено" : venue.workingHours,
                tint: NoctoTheme.ultraviolet
            )
        }
    }

    @ViewBuilder
    private func editorialSections(_ editorial: VenueEditorial) -> some View {
        VenueDetailSection(title: "Музика и график") {
            Text(editorial.music)
                .foregroundStyle(NoctoTheme.textPrimary)
            Text(editorial.schedule.status.label)
                .foregroundStyle(NoctoTheme.textSecondary)
            if editorial.schedule.status == .weekly {
                Text("Възможни са промени за отделни събития. Провери източника за избраната дата.")
                    .font(.footnote)
                    .foregroundStyle(NoctoTheme.textSecondary)
                ForEach(VenueSchedule.Day.allCases, id: \.self) { day in
                    let range = editorial.schedule.days.first(where: { $0.day == day })?.display
                    VenueDetailRow(
                        icon: "clock",
                        title: day.shortLabel,
                        value: range ?? "Не е потвърдено",
                        tint: NoctoTheme.ultraviolet
                    )
                }
            }
            if let source = editorial.source {
                Link("Източник за мястото", destination: source)
            }
            if let scheduleSource = editorial.scheduleSource, scheduleSource != editorial.source {
                Link("Източник за работното време", destination: scheduleSource)
            }
        }

        VenueDetailSection(title: "Локация") {
            if venue.isMapVisible {
                Map(position: $cameraPosition) {
                    Marker(venue.mapLabel, coordinate: venue.coordinate).tint(NoctoTheme.accent)
                }
                .frame(height: 230)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            VenueDetailRow(icon: "mappin.and.ellipse", title: editorial.area, value: venue.address, tint: NoctoTheme.accent)
            if editorial.pin != .venue {
                Text("Точният вход не е потвърден.")
                    .foregroundStyle(NoctoTheme.textSecondary)
            }
            if let hint = editorial.entranceHint {
                Text(hint).font(.footnote).foregroundStyle(NoctoTheme.textSecondary)
            }
            if editorial.pin == .venue {
                Button("Отвори маршрут") {
                    let item = MKMapItem(placemark: MKPlacemark(coordinate: venue.coordinate))
                    item.name = venue.name
                    routeFailed = !item.openInMaps(
                        launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking]
                    )
                }
                if routeFailed {
                    Text("Карти не се отвори. Провери адреса по-горе и опитай отново.")
                }
            } else if let url = addressSearchURL {
                Link("Потърси адреса в Карти", destination: url)
            }
        }
    }

    private var addressSearchURL: URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "maps.apple.com"
        components.queryItems = [URLQueryItem(name: "q", value: "\(venue.name), \(venue.address)")]
        return components.url
    }

    private func toggleFavorite() {
        favorites.toggle(venue.id)
        Haptics.tap()
    }
}

private struct VenueDetailHero: View {
    let venue: Venue
    let badge: NOCTOVenueBadge?
    let isFavorite: Bool
    let onToggleFavorite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 10) {
                VenueDetailPill(
                    icon: "tag",
                    text: venue.type.detailLabel,
                    tint: NoctoTheme.ultraviolet
                )

                if let badge {
                    VenueDetailPill(
                        icon: badge.systemImage,
                        text: badge.label,
                        tint: NoctoTheme.accent
                    )
                }

                Spacer(minLength: 8)

                Button(action: onToggleFavorite) {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(isFavorite ? NoctoTheme.accent : NoctoTheme.textSecondary)
                        .frame(width: 42, height: 42)
                        .background(NoctoTheme.cardBorder.opacity(0.36))
                        .clipShape(Circle())
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFavorite ? "Премахни от любими" : "Добави в любими")
                .accessibilityIdentifier("detail-favorite")
            }

            Text(venue.name)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(NoctoTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if let editorial = venue.editorial {
                VenueEditorialImage(venue: venue, editorial: editorial)
            }

            Text(venue.description)
                .font(.body)
                .foregroundStyle(NoctoTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if venue.editorial == nil {
                VenueDetailPill(
                    icon: "waveform.path.ecg",
                    text: venue.signalLabel,
                    tint: NoctoTheme.accent
                )
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NoctoTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(NoctoTheme.cardBorder, lineWidth: 1)
        )
    }
}

private struct VenueEditorialImage: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let venue: Venue
    let editorial: VenueEditorial

    var body: some View {
        Group {
            if editorial.photo == .licensed, let image = UIImage(named: venue.imageName) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel("Фотография на \(venue.name)")
            } else {
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(
                        colors: [NoctoTheme.background, NoctoTheme.ultraviolet.opacity(0.35), NoctoTheme.card],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    if !dynamicTypeSize.isAccessibilitySize {
                        Image(systemName: "moon.stars")
                            .foregroundStyle(NoctoTheme.accent.opacity(0.6))
                            .font(.largeTitle)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .accessibilityHidden(true)
                    }
                    Text("Графика на NOCTO · без потвърдена снимка")
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(NoctoTheme.textPrimary)
                        .padding(12)
                }
                .frame(minHeight: 140)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

private struct VenueDetailSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(NoctoTheme.textPrimary)

            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NoctoTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(NoctoTheme.cardBorder, lineWidth: 1)
        )
    }
}

private struct VenueDetailRow: View {
    @ScaledMetric(relativeTo: .footnote) private var iconColumn = 20.0
    let icon: String
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: iconColumn, height: iconColumn)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(NoctoTheme.textSecondary)

                Text(value)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(NoctoTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
    }
}

private struct VenueDetailPill: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))

            Text(text)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .foregroundStyle(NoctoTheme.textPrimary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(tint.opacity(0.14))
        .clipShape(Capsule())
    }
}

private extension VenueCore.VenueType {
    var detailLabel: String {
        switch self {
        case .club: return "Клуб"
        case .bar: return "Бар"
        case .lounge: return "Лаундж"
        case .event: return "Събитие"
        case .other: return "Друго"
        }
    }

    var vibeLabel: String {
        switch self {
        case .club: return "Висока енергия"
        case .bar: return "Вечерен ритъм"
        case .lounge: return "Спокоен премиум ритъм"
        case .event: return "Фокусирана вечер"
        case .other: return "Нощен сигнал"
        }
    }

    var rhythmFallback: String {
        switch self {
        case .club: return "Късна вълна"
        case .bar: return "Вечерен ритъм"
        case .lounge: return "Спокоен ритъм"
        case .event: return "Събитийна вечер"
        case .other: return "Нощен ритъм"
        }
    }

    var whyNowFallback: String {
        switch self {
        case .club:
            return "Клубен избор за вечер с повече енергия. Използвай го, когато търсиш ясен нощен пик."
        case .bar:
            return "Бар избор за по-гъвкаво начало на вечерта. " +
                "Подходящо е за среща, загряване или по-лек ритъм."
        case .lounge:
            return "Лаундж избор за по-спокойна вечер. Подходящо е, когато атмосферата е по-важна от шума."
        case .event:
            return "Събитие с конкретен фокус. Провери часа и реши дали пасва на плана за вечерта."
        case .other:
            return "Локален нощен сигнал. Полезно е, ако търсиш алтернатива извън стандартните категории."
        }
    }
}
