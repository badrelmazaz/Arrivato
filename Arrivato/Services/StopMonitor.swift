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
    /// The circles handed to the watcher since the app started.
    @ObservationIgnored private var registered: [String: Circle] = [:]
    @ObservationIgnored private var syncing: Task<Void, Never>?
    /// Search is waiting for the first position after the permission.
    @ObservationIgnored private var wantsLocationForSearch = false
    /// The position found for search. Kept in memory only.
    private var foundLocation: CLLocation?

    private struct Circle: Equatable {
        let latitude: Double
        let longitude: Double
        let radius: Double
    }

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
        wantsLocationForSearch = true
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
    var lastKnownLocation: CLLocation? {
        // Read first, so that a screen follows when a position is found.
        let found = foundLocation
        return manager.location ?? found
    }

    /// Re-reads the permission, e.g. after the user changed it in Settings.
    /// When the first location prompt was just answered with a yes, this is
    /// also where the notification prompt follows.
    func refreshAuthorization() {
        if authorization != manager.authorizationStatus {
            authorization = manager.authorizationStatus
            // Add every circle again: the ones there were added under another permission.
            registered = [:]
            if authorization == .authorizedAlways { Task { await sync() } }
        }
        updateSession()
        findLocationForSearch()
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

    /// Asks for one position once search is allowed to have it. Right after
    /// the permission is given iOS often has none yet.
    private func findLocationForSearch() {
        guard wantsLocationForSearch, [.authorizedWhenInUse, .authorizedAlways].contains(authorization) else { return }
        wantsLocationForSearch = false
        manager.requestLocation()
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in foundLocation = latest }
    }

    /// Search works without a position: its results are just not ranked.
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {}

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

    /// Makes the registered geofences match the saved, enabled stops, and ends
    /// the ride to a stop that was switched off or deleted.
    func sync() async {
        // One at a time: two switches flipped quickly must not leave a stop
        // that is switched on without its circle.
        let previous = syncing
        let current = Task {
            await previous?.value
            await matchCircles()
        }
        syncing = current
        await current.value
    }

    private func matchCircles() async {
        let descriptor = FetchDescriptor<Stop>(sortBy: [SortDescriptor(\.name)])
        // Without an answer everything stays as it is: better an alert too many.
        guard let stops = try? container.mainContext.fetch(descriptor) else { return }
        let enabled = stops.filter(\.isEnabled)
        if let ride = rides.ride, !ride.isTest, !enabled.contains(where: { $0.id == ride.stopID }) {
            rides.acknowledge()
            // Switched on again, e.g. after a slip of the finger, it must alert
            // again, and not count as a repeat of the ride that ended here.
            stops.first { $0.id == ride.stopID }?.lastNotifiedAt = nil
            try? container.mainContext.save()
        }

        guard let watcher else { return }
        let wanted = enabled.prefix(Self.maxRegions)
        let wantedIDs = Set(wanted.map { $0.id.uuidString })

        for id in await watcher.identifiers where !wantedIDs.contains(id) {
            registered[id] = nil
            await watcher.remove(id)
        }
        for stop in wanted {
            let id = stop.id.uuidString
            let circle = Circle(latitude: stop.latitude, longitude: stop.longitude, radius: stop.radius)
            // Only what is new or changed. Adding a circle again makes iOS
            // report an arrival when the phone is already inside it.
            guard registered[id] != circle else { continue }
            registered[id] = circle
            // Adding with an existing identifier replaces its circle.
            await watcher.add(center: stop.coordinate, radius: stop.radius, identifier: id)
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
        guard stop.alertsOnEntry(at: date) else { return }
        // Avoid repeat alerts when GPS jitters around the edge of the circle.
        if let last = stop.lastNotifiedAt, date.timeIntervalSince(last) < 10 * 60 { return }

        stop.lastNotifiedAt = date
        try? context.save()
        rides.start(for: stop)
    }
}
