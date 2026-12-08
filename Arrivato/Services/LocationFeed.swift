// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation

/// Where a ride gets the phone's position from. The app uses Core Location;
/// tests use a stand-in that sends positions by hand.
@MainActor
protocol LocationFeed: AnyObject {
    /// Called with each new position while started.
    var onFix: ((CLLocation) -> Void)? { get set }
    func start()
    func stop()
}

/// Continuous positions from Core Location, also while the app is in the
/// background. Only runs between `start` and `stop`, to save battery.
final class SystemLocationFeed: NSObject, LocationFeed, CLLocationManagerDelegate {
    var onFix: ((CLLocation) -> Void)?
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.pausesLocationUpdatesAutomatically = false
    }

    func start() {
        manager.allowsBackgroundLocationUpdates = true
        manager.startUpdatingLocation()
    }

    func stop() {
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let fix = locations.last else { return }
        Task { @MainActor in onFix?(fix) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // No position for now, e.g. underground. The ride falls back on time.
    }
}
