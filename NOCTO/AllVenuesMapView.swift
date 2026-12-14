import SwiftUI
import NOCTOCore
import MapKit
import UIKit

extension VenueCore {
    var mapLabel: String {
        editorial?.pin == .area ? "\(name) · ориентир" : name
    }
}

struct AllVenuesMapView: View {
    let venues: [Venue]
    @State private var selection: [Venue] = []

    var body: some View {
        NavigationStack {
            VenueMap(venues: venues.filter(\.isMapVisible)) { members in
                selection = members
            }
            .navigationTitle("Карта")
            .sheet(isPresented: Binding(
                get: { !selection.isEmpty },
                set: { if !$0 { selection = [] } }
            )) {
                NavigationStack {
                    List(selection) { place in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(place.mapLabel).font(.headline)
                            Text(place.address).font(.subheadline)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .navigationTitle("Места в района")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        Button("Готово") { selection = [] }
                    }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }
}

private struct VenueMap: UIViewRepresentable {
    let venues: [Venue]
    let select: ([Venue]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(select: select) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.setRegion(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 42.6977, longitude: 23.3219),
            span: MKCoordinateSpan(latitudeDelta: 0.14, longitudeDelta: 0.14)
        ), animated: false)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.select = select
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

        init(select: @escaping ([Venue]) -> Void) {
            self.select = select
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
            view.canShowCallout = cluster == nil
            if let cluster {
                view.glyphText = String(cluster.memberAnnotations.count)
                view.accessibilityLabel = "Места в района, \(cluster.memberAnnotations.count)"
                view.titleVisibility = .hidden
            } else if let pin = annotation as? Pin {
                view.accessibilityLabel = pin.venue.mapLabel
            }
            return view
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let cluster = view.annotation as? MKClusterAnnotation else { return }
            let members = cluster.memberAnnotations.compactMap { ($0 as? Pin)?.venue }
            mapView.deselectAnnotation(cluster, animated: false)
            select(members.sorted { $0.name < $1.name })
        }
    }
}
