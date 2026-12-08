// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

#if DEBUG
    import CoreLocation
    import Foundation

    /// Switched on by the UI tests with a launch argument, so they start from
    /// an empty app and never need the network. Debug builds only: none of
    /// this is in the app people install.
    enum UITestMode {
        static let argument = "-uiTesting"
        static let isOn = ProcessInfo.processInfo.arguments.contains(argument)

        /// What search finds in this mode, instead of asking Apple Maps.
        static let places = [
            StopCandidate(
                name: "Test Central Station", subtitle: "1 Station Square",
                latitude: 52.2288, longitude: 21.0032, kind: .train),
            StopCandidate(
                name: "Test Market Square", subtitle: "Tram stop",
                latitude: 52.2297, longitude: 21.0122, kind: .tram)
        ]

        static func places(matching query: String) -> [StopCandidate] {
            places.filter { $0.name.localizedCaseInsensitiveContains(query) }
        }
    }

    /// Watches nothing, so a UI test run never touches the geofences of the
    /// stops really saved on the device.
    struct NoRegionWatcher: RegionWatcher {
        var identifiers: [String] { [] }
        func add(center: CLLocationCoordinate2D, radius: Double, identifier: String) async {}
        func remove(_ identifier: String) async {}
        func events() -> AsyncStream<RegionEvent> { AsyncStream { $0.finish() } }
    }
#endif
