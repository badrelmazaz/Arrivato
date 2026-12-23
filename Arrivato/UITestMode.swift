// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

#if DEBUG
    import CoreLocation
    import Foundation
    import SwiftData

    /// Switched on by the UI tests with a launch argument, so they start from
    /// an empty app and never need the network. Debug builds only: none of
    /// this is in the app people install.
    enum UITestMode {
        static let argument = "-uiTesting"
        static let isOn = ProcessInfo.processInfo.arguments.contains(argument)

        /// Starts with a few made-up stops, for screenshots, and lets the
        /// simulator pass for a phone that can watch them.
        static let hasSamples = isOn && ProcessInfo.processInfo.arguments.contains("-sampleStops")

        @MainActor static func addSamples(to container: ModelContainer) {
            let samples: [(String, TransportKind, Double, Double)] = [
                ("Central Station", .train, 52.2288, 21.0032),
                ("City Hall", .metro, 52.2351, 21.0085),
                ("Harbour", .tram, 52.2442, 21.0301),
                ("Market Square", .bus, 52.2497, 21.0122),
                ("University", .metro, 52.2402, 21.0170)
            ]
            for (name, kind, latitude, longitude) in samples {
                let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
                container.mainContext.insert(Stop(name: name, coordinate: coordinate, radius: kind.defaultRadius, kind: kind))
            }
        }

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
