// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import Foundation
import Observation
import SwiftData

/// Watches saved stops with Core Location geofences and starts a ride alert
/// on arrival. No server, no network.
///
/// iOS limits an app to 20 monitored regions, so only the first 20 enabled
/// stops are registered.
@Observable
@MainActor
final class StopMonitor: NSObject, CLLocationManagerDelegate {
    static let maxRegions = 20

    private(set) var authorization: CLAuthorizationStatus
    /// The notification prompt has not been answered yet. Read when the app
    /// starts, when it comes back to the front, and after each prompt.
    private(set) var notificationsUndecided = false
    private let container: ModelContainer
    private let rides: RideTracker
    private let manager = CLLocationManager()
    private let makeWatcher: () async -> any RegionWatcher
    private var watcher: (any RegionWatcher)?
    private var session: AnyObject?  // CLServiceSession on iOS 18+
    @ObservationIgnored private var permissions = PermissionFlow()

    /// - Parameter makeWatcher: creates the geofence watcher on `start`.
    ///   Core Location by default; tests pass a stand-in.
    init(
        container: ModelContainer, rides: RideTracker,
        makeWatcher: @escaping () async -> any RegionWatcher = { await SystemRegionWatcher() }
    ) {
        self.container = container
        self.rides = rides
        self.makeWatcher = makeWatcher
        self.authorization = manager.authorizationStatus
        super.init()
        manager.delegate = self
    }

    func start() async {
        let watcher = await makeWatcher()
        self.watcher = watcher
        updateSession()
        await sync()
        Task { await listen(watcher) }
        // Not awaited: starting to watch the stops must not wait for this answer.
        Task { await refreshNotifications() }
    }

    /// Called by the "Continue" button. The first tap asks for "While Using"
    /// and, once that prompt is answered, for notifications. The next tap asks
    /// to upgrade to "Always", which iOS requires for geofences to fire while
    /// the app is closed. `PermissionFlow` decides; the user's answer arrives
    /// in `locationManagerDidChangeAuthorization`.
    func requestPermissions() async {
        await ask(permissions.continueTapped(location: manager.authorizationStatus))
        await refreshNotifications()
    }

    /// Asks for the location while the app is open and nothing else, so that
    /// search can list the stops nearby first. The rest is asked for later,
    /// by the card on the stop list.
    func requestLocationForSearch() {
        manager.requestWhenInUseAuthorization()
    }

    private func refreshNotifications() async {
        notificationsUndecided = await Notifier.isAuthorizationUndecided()
    }

    /// Shows the system prompts one after the other.
    private func ask(_ asks: [PermissionFlow.Ask]) async {
        for ask in asks {
            switch ask {
            case .locationWhenInUse: manager.requestWhenInUseAuthorization()
            case .locationAlways: manager.requestAlwaysAuthorization()
            // Returns once the user has answered, or at once if they already had.
            case .notifications: _ = await Notifier.requestAuthorization()
            }
        }
    }

    /// False where geofences are unsupported, e.g. in the iOS Simulator. Stops
    /// can be saved there, but arriving at one is never noticed.
    static var canWatchStops: Bool {
        #if DEBUG
            // Screenshots show the app as it is on an iPhone.
            if UITestMode.hasSamples { return true }
        #endif
        return CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self)
    }

    /// False when the user has limited the app to an approximate location.
    var isLocationPrecise: Bool { manager.accuracyAuthorization == .fullAccuracy }

    /// Where the phone last was, if iOS already knows. Used to rank search results.
    var lastKnownLocation: CLLocation? { manager.location }

    /// Re-reads the permission, e.g. after the user changed it in Settings.
    /// When the first location prompt was just answered with a yes, this is
    /// also where the notification prompt follows.
    func refreshAuthorization() {
        authorization = manager.authorizationStatus
        updateSession()
        let next = permissions.locationChanged(to: authorization)
        Task {
            await ask(next)
            // Also after a visit to Settings, where notifications may have changed.
            await refreshNotifications()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in refreshAuthorization() }
    }

    /// Holds a service session only once "Always" is granted. Creating one
    /// earlier makes iOS show the location prompt on its own, e.g. at launch.
    private func updateSession() {
        guard #available(iOS 18.0, *) else { return }
        if authorization == .authorizedAlways {
            if session == nil { session = CLServiceSession(authorization: .always) }
        } else {
            session = nil
        }
    }

    /// Makes the registered geofences match the saved, enabled stops.
    func sync() async {
        guard let watcher else { return }
        let context = container.mainContext
        let stops = (try? context.fetch(FetchDescriptor<Stop>(sortBy: [SortDescriptor(\.name)]))) ?? []
        let wanted = stops.filter(\.isEnabled).prefix(Self.maxRegions)
        let wantedIDs = Set(wanted.map { $0.id.uuidString })

        for id in await watcher.identifiers where !wantedIDs.contains(id) {
            await watcher.remove(id)
        }
        for stop in wanted {
            // Adding with an existing identifier replaces its circle.
            await watcher.add(center: stop.coordinate, radius: stop.radius, identifier: stop.id.uuidString)
        }
    }

    /// Acts on entries and exits until the watcher stops reporting.
    func listen(_ watcher: any RegionWatcher) async {
        for await event in watcher.events() {
            switch event.change {
            case .entered:
                handleArrival(identifier: event.identifier, at: event.date)
            case .exited:
                if let stopID = UUID(uuidString: event.identifier) { rides.exitedRegion(stopID: stopID) }
            }
        }
    }

    private func handleArrival(identifier: String, at date: Date) {
        guard let uuid = UUID(uuidString: identifier) else { return }
        let context = container.mainContext
        let descriptor = FetchDescriptor<Stop>(predicate: #Predicate { $0.id == uuid })
        guard let stop = try? context.fetch(descriptor).first else { return }
        guard stop.isActive(at: date) else { return }
        // Avoid repeat alerts when GPS jitters around the edge of the circle.
        if let last = stop.lastNotifiedAt, date.timeIntervalSince(last) < 10 * 60 { return }

        stop.lastNotifiedAt = date
        try? context.save()
        rides.start(for: stop)
    }
}
