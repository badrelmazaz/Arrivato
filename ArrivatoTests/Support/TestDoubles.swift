// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import Foundation
import SwiftData
import UserNotifications

@testable import Arrivato

/// A clock the test moves by hand.
@MainActor
final class TestClock {
    private(set) var now: Date

    init(_ start: Date = Date(timeIntervalSinceReferenceDate: 800_000_000)) {
        now = start
    }

    func advance(by seconds: TimeInterval) {
        now.addTimeInterval(seconds)
    }

    /// The time `seconds` after now, without moving the clock.
    func after(_ seconds: TimeInterval) -> Date {
        now.addingTimeInterval(seconds)
    }
}

/// Stands in for the system's notification centre. Like the system, it holds
/// scheduled requests until they are due and then lists them as delivered.
@MainActor
final class FakeNotifications: NotificationClient {
    struct Pending {
        let request: UNNotificationRequest
        let due: Date
    }

    private let clock: TestClock
    private(set) var pending: [String: Pending] = [:]
    private(set) var deliveredNow: [DeliveredNotification] = []
    /// The content of every request, by identifier, as last added.
    private(set) var contents: [String: UNNotificationContent] = [:]

    init(clock: TestClock) {
        self.clock = clock
    }

    func add(_ request: UNNotificationRequest) {
        contents[request.identifier] = request.content
        let delay = (request.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval ?? 0
        pending[request.identifier] = Pending(request: request, due: clock.after(delay))
        deliverDue()
    }

    func removePending(_ identifiers: [String]) {
        for identifier in identifiers { pending[identifier] = nil }
    }

    func removeDelivered(_ identifiers: [String]) {
        deliveredNow.removeAll { identifiers.contains($0.identifier) }
    }

    func delivered() async -> [DeliveredNotification] {
        deliveredNow
    }

    func pendingThreads() async -> Set<String> {
        Set(pending.values.map(\.request.content.threadIdentifier))
    }

    /// Delivers what has come due. Call after moving the clock.
    func deliverDue() {
        for (identifier, item) in pending.sorted(by: { $0.value.due < $1.value.due }) where item.due <= clock.now {
            pending[identifier] = nil
            // A delivered notification is replaced by a newer one with its identifier.
            deliveredNow.removeAll { $0.identifier == identifier }
            deliveredNow.append(
                DeliveredNotification(
                    identifier: identifier,
                    thread: item.request.content.threadIdentifier,
                    category: item.request.content.categoryIdentifier,
                    date: item.due))
        }
    }

    /// Seconds from now until each pending request, by identifier.
    var pendingDelays: [String: TimeInterval] {
        pending.mapValues { $0.due.timeIntervalSince(clock.now) }
    }

    var deliveredIDs: [String] { deliveredNow.map(\.identifier) }
}

/// Stands in for Core Location: the test sends positions by hand.
@MainActor
final class FakeLocationFeed: LocationFeed {
    var onFix: ((CLLocation) -> Void)?
    private(set) var isRunning = false

    func start() { isRunning = true }
    func stop() { isRunning = false }

    func send(_ fix: CLLocation) {
        onFix?(fix)
    }
}

/// Stands in for CLMonitor: records the watched circles and reports the
/// events the test hands it.
actor FakeRegionWatcher: RegionWatcher {
    struct Circle: Equatable {
        let latitude: Double
        let longitude: Double
        let radius: Double
    }

    private(set) var circles: [String: Circle] = [:]
    private(set) var removed: [String] = []
    /// Every circle handed over, also one that replaced another.
    private(set) var added: [String] = []
    private let stream: AsyncStream<RegionEvent>
    private let continuation: AsyncStream<RegionEvent>.Continuation

    init(watching identifiers: [String] = []) {
        (stream, continuation) = AsyncStream.makeStream(of: RegionEvent.self)
        for identifier in identifiers { circles[identifier] = Circle(latitude: 0, longitude: 0, radius: 0) }
    }

    var identifiers: [String] { Array(circles.keys) }

    func add(center: CLLocationCoordinate2D, radius: Double, identifier: String) {
        added.append(identifier)
        circles[identifier] = Circle(latitude: center.latitude, longitude: center.longitude, radius: radius)
    }

    func remove(_ identifier: String) {
        circles[identifier] = nil
        removed.append(identifier)
    }

    nonisolated func events() -> AsyncStream<RegionEvent> { stream }

    nonisolated func report(_ event: RegionEvent) {
        continuation.yield(event)
    }

    /// Ends the stream, as when monitoring stops.
    nonisolated func finish() {
        continuation.finish()
    }
}

/// A ride tracker wired to stand-ins, with the pieces a test inspects.
@MainActor
struct RideWorld {
    let clock = TestClock()
    let notifications: FakeNotifications
    let location = FakeLocationFeed()
    /// This world's own, so trackers of other tests do not hear it.
    let events = NotificationCenter()
    let rides: RideTracker

    init() {
        let clock = clock
        notifications = FakeNotifications(clock: clock)
        rides = RideTracker(
            notifier: Notifier(center: notifications), location: location,
            now: { clock.now }, tickEvery: nil, sweepAfter: .zero, events: events)
    }

    /// Moves time on, lets due notifications arrive, and re-checks the ride.
    func advance(by seconds: TimeInterval) async {
        clock.advance(by: seconds)
        notifications.deliverDue()
        await rides.tick()
    }

    /// Sends a position `distance` metres north of `stop`, timed now.
    func sendFix(_ distance: Double, from stop: Stop, accuracy: Double = 10, speed: Double = -1) {
        // One degree of latitude is about 111.2 km everywhere.
        let latitude = stop.latitude + distance / 111_195
        location.send(
            CLLocation(
                coordinate: .init(latitude: latitude, longitude: stop.longitude), altitude: 0,
                horizontalAccuracy: accuracy, verticalAccuracy: 10, course: 180, speed: speed, timestamp: clock.now))
    }
}

enum TestStops {
    /// A tram stop in Warsaw with the default tram distance.
    static func tram(_ name: String = "Krucza") -> Stop {
        Stop(name: name, coordinate: .init(latitude: 52.2297, longitude: 21.0122), radius: 300, kind: .tram)
    }

    /// A store that lives only in memory, so tests never touch saved stops.
    @MainActor
    static func container() throws -> ModelContainer {
        try ModelContainer(for: Stop.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }
}
