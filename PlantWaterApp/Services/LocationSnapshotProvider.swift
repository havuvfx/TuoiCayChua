import Foundation
import CoreLocation
import MapKit
import UIKit

/// Lấy ảnh vệ tinh khu vực người dùng đang đứng, dùng MapKit (MKMapSnapshotter) của Apple —
/// không cần API key của Google, không cần server riêng, vẫn chạy được hoàn toàn trên máy.
@MainActor
final class LocationSnapshotProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let locationManager = CLLocationManager()
    private var completion: ((UIImage?) -> Void)?

    override init() {
        super.init()
        locationManager.delegate = self
    }

    func captureSatelliteSnapshot(spanMeters: Double = 60, completion: @escaping (UIImage?) -> Void) {
        self.completion = completion
        let status = locationManager.authorizationStatus
        switch status {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.requestLocation()
        default:
            completion(nil)
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
                manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            self.snapshot(at: location.coordinate)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.completion?(nil)
            self.completion = nil
        }
    }

    private func snapshot(at coordinate: CLLocationCoordinate2D, spanMeters: Double = 60) {
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(
            center: coordinate,
            latitudinalMeters: spanMeters,
            longitudinalMeters: spanMeters
        )
        options.size = CGSize(width: 1024, height: 1024)
        options.mapType = .hybrid

        let snapshotter = MKMapSnapshotter(options: options)
        snapshotter.start { snapshot, error in
            Task { @MainActor [weak self] in
                self?.completion?(snapshot?.image)
                self?.completion = nil
            }
        }
    }
}
