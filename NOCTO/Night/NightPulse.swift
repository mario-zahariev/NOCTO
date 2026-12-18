import SwiftUI
import NOCTOCore

struct NightPulse: View {
    enum Filter: CaseIterable {
        case open, late, morning, cocktail

        func title(_ moment: SofiaNight) -> String {
            switch self {
            case .open: "Отворени в \(moment.time)"
            case .late: "След 02:00"
            case .morning: "До сутринта"
            case .cocktail: "Коктейл и разговор"
            }
        }
    }

    let venues: [Venue]
    @EnvironmentObject private var session: NightSession
    @State private var filter = Filter.open

    private var moment: SofiaNight { session.moment }

    private func matches(_ venue: Venue) -> Bool {
        let schedule = venue.editorial?.schedule
        switch filter {
        case .open: return moment.status(schedule).isOpen
        case .late: return moment.selecting(29).status(schedule).isOpen
        case .morning: return moment.selecting(43).status(schedule).isOpen
        case .cocktail:
            let description = venue.name + " " + venue.description
            return venue.type == .bar && (description.localizedCaseInsensitiveContains("коктейл") ||
                description.localizedCaseInsensitiveContains("cocktail"))
        }
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let results = venues.filter(matches)
        let active = venues.map { session.status($0) }.filter(\.isOpen)
        NightPage {
            HStack {
                Text("Пулс").font(.title.bold())
                Spacer()
                Text(moment.time).monospacedDigit().foregroundStyle(NoctoTheme.accent)
            }
            VStack(alignment: .leading, spacing: 12) {
                Label("По публикуван график", systemImage: "waveform.path.ecg")
                    .font(.subheadline.bold()).foregroundStyle(NoctoTheme.accent)
                Text(active.isEmpty ? "Няма потвърдени отворени места" : "Отворени в \(moment.time)")
                    .font(.title3.bold())
                let metrics = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                    : AnyLayout(HStackLayout(alignment: .top))
                metrics {
                    metric(active.count, "Отворени")
                    metric(active.filter { status in
                        if case let .open(_, left) = status { return left <= 45 }
                        return false
                    }.count, "До 45 мин")
                    metric(venues.filter { $0.editorial?.schedule.status == .events }.count, "По програма")
                }
                Text("Часовете са ориентир. Нямаме данни за посещаемостта.")
                    .font(.footnote).foregroundStyle(NoctoTheme.textSecondary)
            }
            .nightPanel(glass: true)
            LightAxis(compact: true)
            Text("Избери посока").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 135))], alignment: .leading, spacing: 0) {
                ForEach(Filter.allCases, id: \.self) { item in
                    NightChip(title: item.title(moment), selected: filter == item) { filter = item }
                }
            }
            Text("\(filter.title(moment)) · \(results.count)").font(.headline)
            if filter != .open {
                Text(explanation).font(.footnote).foregroundStyle(NoctoTheme.textSecondary)
            }
            if results.isEmpty {
                Text("Няма резултати за този избор. Пробвай друг час или филтър.").nightPanel()
            }
            ForEach(results) { NightRow(venue: $0) }
        }
    }

    private var explanation: String {
        switch filter {
        case .late: "По график в 02:15. На картите виждаш статуса в \(moment.time)."
        case .morning: "По график в 05:45. На картите виждаш статуса в \(moment.time)."
        default: "Подбор по описание. Провери работното време за вечерта."
        }
    }

    private func metric(_ value: Int, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(value)").font(.title2.bold().monospacedDigit())
            Text(title).font(.caption).foregroundStyle(NoctoTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
