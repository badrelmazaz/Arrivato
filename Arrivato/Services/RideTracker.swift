// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import Foundation
import Observation
import UIKit
import UserNotifications

/// Runs the alert for one stop from the moment its geofence is entered:
/// a heads-up, live distance while the stop gets closer, then a repeating
/// "get off now" alert until the user confirms, passes the stop, or it
/// times out.
///
/// Location is only tracked while a ride is active, to save battery.
/// `ArrivalDecider` makes the decisions; this class feeds it and acts.
///
/// "Try the alert" runs the same alert on a timer, without location.
@Observable
@MainActor
final class RideTracker: NSObject, UNUserNotificationCenterDelegate {
    struct Ride: Equatable {
        enum Phase: Equatable {
            /// Only in "Try the alert": waiting for the heads-up.
            case countdown(until: Date)
            case comingUp
            case urgent
            case snoozed
        }

        let stopID: UUID
        let name: String
        let kind: TransportKind
        /// "Try the alert", started by the user. It does not use location.
        let isTest: Bool
        var phase: Phase
        /// Metres left to the stop, when known.
        var distance: Double?
        /// Metres from the stop where the ride began: the stop's alert distance.
        var startDistance: Double?
    }

    /// The ride in progress, if any.
    private(set) var ride: Ride?

    private let notifier: Notifier
    private let location: any LocationFeed
    private let currentTime: () -> Date
    private let tickEvery: Duration?
    private let sweepAfter: Duration
    @ObservationIgnored private var decider: ArrivalDecider?
    @ObservationIgnored private var target: CLLocation?
    @ObservationIgnored private var previousFix: CLLocation?
    /// When the alerts scheduled with the system are due to start.
    @ObservationIgnored private var alertsDue: Date?
    @ObservationIgnored private var clock: Task<Void, Never>?
    /// The latest clean-up of delivered notifications. Tests wait for it.
    @ObservationIgnored private(set) var tidying: Task<Void, Never>?
    /// The last look for a late alert after "Got it".
    @ObservationIgnored private(set) var sweeping: Task<Void, Never>?
    @ObservationIgnored private var activationObserver: (any NSObjectProtocol)?
    @ObservationIgnored private let events: NotificationCenter

    /// Demo notifications are not tied to a saved stop.
    private static let demoID = UUID(uuidString: "00000000-0000-0000-0000-0000000000AD")!
    /// Alerts scheduled ahead while still approaching, in case iOS suspends the app.
    private static let safetyNetRepeats = 2

    /// - Parameters:
    ///   - notifier: where notifications go. The system when nil.
    ///   - location: where positions come from. Core Location when nil.
    ///   - now: the current time. Tests pass their own to move time by hand.
    ///   - tickEvery: how often a ride is re-checked. Nil leaves that to the
    ///     caller, as tests do by calling `tick` themselves.
    ///   - sweepAfter: how long after "Got it" to look for a late alert.
    ///   - events: where "the app came to the front" is announced. Tests
    ///     pass their own, so one test's tracker does not hear another's.
    init(
        notifier: Notifier? = nil, location: (any LocationFeed)? = nil,
        now: @escaping () -> Date = { .now }, tickEvery: Duration? = .seconds(1),
        sweepAfter: Duration = .seconds(3),
        events: NotificationCenter = .default
    ) {
        self.notifier = notifier ?? .system
        self.location = location ?? SystemLocationFeed()
        self.currentTime = now
        self.tickEvery = tickEvery
        self.sweepAfter = sweepAfter
        self.events = events
        super.init()
        self.location.onFix = { [weak self] fix in self?.received(fix) }
        // Opening the app is the moment to clear alerts nobody needs any more.
        activationObserver = events.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.tidying = Task { await self.tidyDelivered() }
            }
        }
    }

    deinit {
        if let activationObserver { events.removeObserver(activationObserver) }
    }

    // MARK: Starting and ending

    /// Starts the alert for a stop whose geofence was just entered.
    func start(for stop: Stop) {
        guard ride?.stopID != stop.id else { return }
        if ride != nil { finish() }  // A newer stop takes over.

        let now = currentTime()
        let guess = ArrivalDecider.firstGuess(radius: stop.radius, typicalSpeed: stop.kind.typicalSpeed)
        decider = ArrivalDecider(radius: stop.radius, startedAt: now, firstGuess: guess)
        target = CLLocation(latitude: stop.latitude, longitude: stop.longitude)
        ride = Ride(
            stopID: stop.id, name: stop.name, kind: stop.kind, isTest: false, phase: .comingUp,
            startDistance: stop.radius)

        notifier.postHeadsUp(stopID: stop.id, name: stop.name, distance: DistanceFormat.text(stop.radius))
        scheduleSafetyNet(now: now)
        location.start()
        startClock()
    }

    /// "Try the alert": a countdown, the heads-up, then "get off now" with a
    /// few repeats. All notifications are handed to the system right away, so
    /// the demo carries on while the phone is locked or the app is suspended.
    /// Does nothing while a real ride is in progress.
    func startDemo(name: String, kind: TransportKind) {
        if let ride {
            guard ride.isTest else { return }
            acknowledge()
        }
        let now = currentTime()
        let schedule = AlertDemo.schedule(from: now)
        ride = Ride(stopID: Self.demoID, name: name, kind: kind, isTest: true, phase: .countdown(until: schedule.headsUp))

        notifier.postHeadsUp(stopID: Self.demoID, name: name, distance: nil, isTest: true, at: schedule.headsUp, now: now)
        notifier.scheduleAlerts(
            stopID: Self.demoID, name: name, firstAt: schedule.alerts[0],
            repeats: AlertDemo.repeats, isTest: true, now: now)
        alertsDue = schedule.alerts[0]
        startClock()
    }

    /// "Got it": the user is getting off. Also cancels a demo.
    func acknowledge() {
        guard let ride else { return }
        let stopID = ride.stopID
        notifier.clear(stopID: stopID)
        finish()
        // An alert the system was still delivering can show up a moment
        // later. Sweep once more so nothing is left behind.
        sweeping = Task {
            try? await Task.sleep(for: sweepAfter)
            // The stop may have a new ride by now, whose heads-up must stay.
            guard self.ride?.stopID != stopID else { return }
            notifier.removeDelivered(stopID: stopID)
        }
    }

    /// Pauses the urgent alert for a minute.
    func snooze() {
        guard let current = ride, current.phase == .urgent else { return }
        let now = currentTime()
        decider?.snooze(at: now)
        notifier.clear(stopID: current.stopID)
        let resume = now.addingTimeInterval(ArrivalDecider.snoozeTime)
        notifier.scheduleAlerts(
            stopID: current.stopID, name: current.name, firstAt: resume,
            repeats: repeats, isTest: current.isTest, now: now)
        alertsDue = resume
        ride?.phase = .snoozed
    }

    /// The geofence reported leaving the stop's circle.
    func exitedRegion(stopID: UUID) {
        guard ride?.stopID == stopID, ride?.isTest == false, var decider else { return }
        let action = decider.exitedRegion(at: currentTime())
        self.decider = decider
        handle(action)
    }

    private func startClock() {
        clock?.cancel()
        guard let tickEvery else { return }
        clock = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: tickEvery)
                await self?.tick()
            }
        }
    }

    private func finish() {
        location.stop()
        clock?.cancel()
        clock = nil
        if let ride { notifier.cancelPendingAlerts(stopID: ride.stopID) }
        ride = nil
        decider = nil
        target = nil
        previousFix = nil
        alertsDue = nil
    }

    // MARK: Decisions

    /// Re-checks the ride against the time. Runs once a second during a ride.
    func tick() async {
        guard let current = ride else { return }
        let now = currentTime()
        if case .countdown(let until) = current.phase {
            guard now >= until else { return }
            // The system has just delivered the heads-up of the demo.
            decider = ArrivalDecider(radius: 0, startedAt: until, firstGuess: AlertDemo.urgentGap, repeats: AlertDemo.repeats)
            ride?.phase = .comingUp
        }
        guard var decider else { return }
        // After iOS suspended the app past the alert time, the system has
        // already alerted on schedule. Follow that schedule, not the wake-up.
        let overdue = decider.phase == .approaching && now > decider.deadline
        var action = decider.timeUpdate(at: overdue ? decider.deadline : now)
        self.decider = decider
        handle(action)
        if overdue, var later = self.decider {
            action = later.timeUpdate(at: now)
            self.decider = later
            handle(action)
        }
        // Each repeat replaces the one before it on screen.
        if let ride, ride.phase == .urgent {
            await notifier.keepOnlyLatest(stopID: ride.stopID)
        }
    }

    private func received(_ fix: CLLocation) {
        guard var decider, let target else { return }
        // Ignore a position iOS had cached from before the ride.
        guard fix.timestamp >= decider.startedAt.addingTimeInterval(-10) else { return }
        var speed = fix.speed
        if speed < 0, let previousFix {
            let seconds = fix.timestamp.timeIntervalSince(previousFix.timestamp)
            if seconds > 0 { speed = fix.distance(from: previousFix) / seconds }
        }
        previousFix = fix
        let action = decider.locationUpdate(
            distance: fix.distance(from: target),
            accuracy: fix.horizontalAccuracy,
            speed: speed,
            at: currentTime())
        self.decider = decider
        handle(action)
    }

    private func handle(_ action: ArrivalDecider.Action) {
        switch action {
        case .none:
            // While approaching, keep the scheduled alerts on the latest estimate.
            if let decider, decider.phase == .approaching, let alertsDue,
                abs(decider.deadline.timeIntervalSince(alertsDue)) > 5
            {
                scheduleSafetyNet(now: currentTime())
            }
        case .alert:
            startUrgentAlerts()
        case .end:
            guard let ended = ride else { break }
            finish()
            let notifier = notifier
            tidying = Task {
                if ended.isTest || ended.phase == .comingUp {
                    // Nothing to miss after a test, and a heads-up for a
                    // stop that was never reached is only confusing.
                    notifier.removeDelivered(stopID: ended.stopID)
                } else {
                    // Leave the last alert on screen, the user may have
                    // missed it, but not the pile of repeats under it.
                    await notifier.keepOnlyLatest(stopID: ended.stopID)
                }
            }
        }
        if ride != nil { ride?.distance = decider?.distance }
    }

    private func scheduleSafetyNet(now: Date) {
        guard let ride, let decider else { return }
        notifier.scheduleAlerts(
            stopID: ride.stopID, name: ride.name, firstAt: decider.deadline,
            repeats: min(Self.safetyNetRepeats, repeats), isTest: ride.isTest, now: now)
        alertsDue = decider.deadline
    }

    private func startUrgentAlerts() {
        guard let current = ride else { return }
        let now = currentTime()
        // If the scheduled alert is due about now, or already went out while
        // the app was suspended, build on it instead of sounding a second one.
        let systemHasIt = alertsDue.map { $0 <= now.addingTimeInterval(3) } ?? false
        let first = systemHasIt ? (alertsDue ?? now) : now
        notifier.scheduleAlerts(
            stopID: current.stopID, name: current.name, firstAt: first,
            repeats: repeats, isTest: current.isTest, keepFirst: systemHasIt, now: now)
        alertsDue = first
        ride?.phase = .urgent
    }

    private var repeats: Int { decider?.repeats ?? ArrivalDecider.maxRepeats }

    /// Clears ride notifications that are out of date: everything but the
    /// current ride's newest, and nothing of a ride that still has alerts
    /// scheduled. Runs when the app comes to the front.
    func tidyDelivered() async {
        if let stopID = ride?.stopID {
            await notifier.keepOnlyLatest(stopID: stopID)
        }
        // Read again: a ride may have started or ended while waiting.
        await notifier.removeDeliveredRides(except: ride?.stopID)
    }

    // MARK: UNUserNotificationCenterDelegate

    /// Show ride notifications while the app is open too.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let info = response.notification.request.content.userInfo
        guard let text = info[Notifier.stopIDKey] as? String, let stopID = UUID(uuidString: text) else { return }
        let name = info[Notifier.stopNameKey] as? String ?? ""
        let isTest = info[Notifier.isTestKey] as? Bool ?? false
        await respond(to: response.actionIdentifier, stopID: stopID, name: name, isTest: isTest)
    }

    /// Acts on a button of a ride notification.
    func respond(to action: String, stopID: UUID, name: String, isTest: Bool) {
        // After iOS has restarted the app there is no ride in memory, but the
        // scheduled alerts still need to be stopped or moved.
        let isCurrent = ride?.stopID == stopID
        switch action {
        case Notifier.gotItAction:
            if isCurrent { acknowledge() } else { notifier.clear(stopID: stopID) }
        case Notifier.snoozeAction:
            if isCurrent {
                snooze()  // Does nothing before the urgent alert has started.
            } else {
                let now = currentTime()
                notifier.clear(stopID: stopID)
                notifier.scheduleAlerts(
                    stopID: stopID, name: name,
                    firstAt: now.addingTimeInterval(ArrivalDecider.snoozeTime),
                    repeats: isTest ? AlertDemo.repeats : ArrivalDecider.maxRepeats,
                    isTest: isTest, now: now)
            }
        default:
            break  // A tap opens the app, which shows the ride.
        }
    }
}
