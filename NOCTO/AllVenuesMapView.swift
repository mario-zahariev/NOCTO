import SwiftUI
import NOCTOCore
import MapKit
import UIKit

extension VenueCore {
    var mapLabel: String {
        editorial?.pin == .area ? "\(name) · ориентир" : name
    }
}

private struct MapFocus {
    let id = UUID()
    let region: MKCoordinateRegion

    init(_ point: CLLocationCoordinate2D = .init(latitude: 42.694, longitude: 23.324), zoom: Double = 0.027) {
        region = MKCoordinateRegion(center: point, span: MKCoordinateSpan(latitudeDelta: zoom, longitudeDelta: zoom))
    }
}

struct AllVenuesMapView: View {
    let venues: [Venue]
    let nearby: HomeView.Nearby
    @EnvironmentObject private var session: NightSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var started = false
    @State private var cluster: [Venue] = []
    @State private var selection: Venue?
    @State private var focus = MapFocus()
    @State private var lastRegion: MKCoordinateRegion?
    @State private var collapsed = false
    @State private var showList = false
    private var lessMotion: Bool { reduceMotion || OneHorizon.lessMotion }

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { proxy in
                let compact = proxy.size.height < 375 || typeSize.isAccessibilitySize
                VStack(spacing: 0) {
                    VenueMap(venues: venues.filter(\.isMapVisible), focus: focus, initialRegion: lastRegion,
                             highlighted: OneHorizon.enabled ? selection?.id : nil,
                             lessMotion: lessMotion, save: { lastRegion = $0 }, select: select)
                    if let selection {
                        preview(selection, compact: compact)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 14)
                            .padding(.top, 12)
                            .padding(.bottom, 20)
                            .layoutPriority(1)
                            .transition(lessMotion ? .identity : .move(edge: .bottom).combined(with: .opacity))
                    }
                }
            }
        }
        .background { Atmosphere() }
        .animation(lessMotion ? nil : .easeInOut(duration: 0.22), value: collapsed)
        .onAppear {
            guard !started else { return }
            started = true
            guard session.mapTarget == nil, nearby.sample == nil else { return }
            let center = focus.region.center
            let central = venues.filter {
                $0.isMapVisible && abs($0.coordinate.latitude - center.latitude) < 0.008 &&
                    abs($0.coordinate.longitude - center.longitude) < 0.01
            }
            if let place = central.first(where: { session.status($0).isOpen }) ?? central.first {
                reveal(place)
            }
        }
        .onChange(of: session.mapTarget, initial: true) { _, target in
            guard let target, let place = venues.first(where: { $0.id == target && $0.isMapVisible }) else { return }
            reveal(place)
            session.mapTarget = nil
        }
        .onChange(of: nearby.sample) { _, sample in
            if let sample { focus = MapFocus(sample.coordinate) }
        }
        .sheet(isPresented: $showList) { list }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Карта").font(.title.bold())
                    Text(session.moment.time).font(.footnote.bold().monospacedDigit()).foregroundStyle(NoctoTheme.accent)
                        .accessibilityIdentifier("map-time")
                        .accessibilityValue(cameraDiagnostic)
                }
                Spacer()
                Button {
                    if let sample = nearby.sample { focus = MapFocus(sample.coordinate) } else { nearby.toggle() }
                } label: {
                    Image(systemName: "location").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Наблизо")
                Button {
                    cluster = []
                    showList = true
                } label: {
                    Image(systemName: "list.bullet").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Списък с места")
            }
            if let notice = nearby.notice {
                Text(notice).font(.caption)
            } else {
                Button("София · Център") {
                    focus = MapFocus()
                    selection = nil
                }
                .font(.subheadline.bold()).frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var cameraDiagnostic: String {
        guard OneHorizon.journey, let mapRegion = lastRegion else { return "" }
        return [
            mapRegion.center.latitude, mapRegion.center.longitude,
            mapRegion.span.latitudeDelta, mapRegion.span.longitudeDelta
        ]
            .map { String($0) }.joined(separator: "|")
    }

    private func preview(_ venue: Venue, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if OneHorizon.enabled { HorizonEdge(reach: 104) }
            HStack {
                Button { session.open(venue) } label: {
                    Text(venue.name)
                        .font(.headline)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .foregroundStyle(.white)
                .accessibilityIdentifier("map-preview-name")
                if !compact {
                    NightHeart(venue: venue)
                    Button { collapsed.toggle() } label: {
                        Image(systemName: collapsed ? "chevron.up" : "chevron.down").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(collapsed ? "Покажи" : "Свий")
                }
                if compact || collapsed {
                    Button { session.open(venue) } label: {
                        Image(systemName: "arrow.right").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Детайли")
                    .accessibilityIdentifier("map-preview-details")
                }
            }
            if !collapsed && !compact {
                NightStatus(status: session.status(venue))
                Text(venue.address).font(.footnote).foregroundStyle(NoctoTheme.textSecondary)
                Button("Детайли →") { session.open(venue) }
                    .accessibilityIdentifier("map-preview-details")
                    .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.large)
            }
        }
        .nightPanel(glass: !OneHorizon.enabled)
    }

    private var list: some View {
        NavigationStack {
            List(cluster.isEmpty ? venues : cluster) { place in
                Button {
                    showList = false
                    if place.isMapVisible { reveal(place) } else { session.open(place) }
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(place.mapLabel).font(.headline).foregroundStyle(.white)
                        Text(place.address).font(.footnote).foregroundStyle(NoctoTheme.textSecondary)
                        NightStatus(status: session.status(place))
                    }
                }
            }
            .navigationTitle(cluster.isEmpty ? "Всички места" : "Места в района")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Готово") { showList = false } }
        }
        .presentationDetents([.medium, .large])
    }

    private func select(_ members: [Venue]) {
        if members.count == 1, let first = members.first {
            reveal(first)
        } else {
            cluster = members
            showList = true
        }
    }

    private func reveal(_ place: Venue) {
        selection = place
        collapsed = false
        focus = MapFocus(place.coordinate, zoom: 0.009)
        lastRegion = focus.region
    }
}

private struct VenueMap: UIViewRepresentable {
    let venues: [Venue]
    let focus: MapFocus
    let initialRegion: MKCoordinateRegion?
    let highlighted: UUID?
    let lessMotion: Bool
    let save: (MKCoordinateRegion) -> Void
    let select: ([Venue]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(select: select, save: save) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        context.coordinator.highlighted = highlighted
        map.delegate = context.coordinator
        map.overrideUserInterfaceStyle = .dark
        map.preferredConfiguration = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
        map.pointOfInterestFilter = .excludingAll
        map.showsCompass = true
        map.setRegion(initialRegion ?? focus.region, animated: false)
        context.coordinator.focusID = focus.id
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.select = select
        if focus.id != coordinator.focusID {
            coordinator.focusID = focus.id
            map.setRegion(focus.region, animated: !(lessMotion || UIAccessibility.isReduceMotionEnabled))
        }
        if coordinator.highlighted != highlighted {
            coordinator.highlighted = highlighted
            for case let pin as Pin in map.annotations {
                if let marker = map.view(for: pin) as? MKMarkerAnnotationView {
                    coordinator.style(pin, marker)
                }
            }
        }
        guard coordinator.venues != venues else { return }
        map.removeAnnotations(map.annotations.compactMap { $0 as? Pin })
        coordinator.venues = venues
        map.addAnnotations(venues.map { Pin(venue: $0) })
    }

    final class Pin: MKPointAnnotation {
        let venue: Venue

        init(venue: Venue) {
            self.venue = venue
            super.init()
            coordinate = venue.coordinate
            title = venue.mapLabel
        }
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate {
        var venues: [Venue] = []
        var select: ([Venue]) -> Void

        var focusID: UUID?
        var highlighted: UUID?
        let save: (MKCoordinateRegion) -> Void

        init(select: @escaping ([Venue]) -> Void, save: @escaping (MKCoordinateRegion) -> Void) {
            self.select = select
            self.save = save
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            let region = mapView.region
            DispatchQueue.main.async { [weak self] in self?.save(region) }
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard annotation is Pin || annotation is MKClusterAnnotation else { return nil }
            let cluster = annotation as? MKClusterAnnotation
            let key = cluster == nil ? "venue" : "group"
            let reused = mapView.dequeueReusableAnnotationView(withIdentifier: key) as? MKMarkerAnnotationView
            let view = reused ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: key)
            view.annotation = annotation
            view.markerTintColor = UIColor(NoctoTheme.accent)
            view.clusteringIdentifier = cluster == nil ? "venues" : nil
            view.canShowCallout = false
            if let cluster {
                view.glyphText = String(cluster.memberAnnotations.count)
                view.accessibilityLabel = "Места в района, \(cluster.memberAnnotations.count)"
                view.titleVisibility = .hidden
            } else if let pin = annotation as? Pin {
                style(pin, view)
                view.accessibilityLabel = pin.venue.mapLabel
            }
            return view
        }

        func style(_ pin: Pin, _ marker: MKMarkerAnnotationView) {
            if OneHorizon.enabled {
                let active = pin.venue.id == highlighted
                marker.markerTintColor = active ? UIColor(NoctoTheme.accent) : .darkGray
                marker.glyphImage = UIImage(systemName: active ? "circle.dashed.inset.filled" : "moon.stars.fill")
                marker.displayPriority = active ? .required : .defaultHigh
            } else {
                marker.markerTintColor = UIColor(NoctoTheme.accent)
                marker.glyphImage = UIImage(systemName: "moon.stars.fill")
            }
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            if let pin = view.annotation as? Pin {
                mapView.deselectAnnotation(pin, animated: false)
                select([pin.venue])
                return
            }
            guard let cluster = view.annotation as? MKClusterAnnotation else { return }
            let members = cluster.memberAnnotations.compactMap { ($0 as? Pin)?.venue }
            mapView.deselectAnnotation(cluster, animated: false)
            select(members.sorted { $0.name < $1.name })
        }
    }
}
