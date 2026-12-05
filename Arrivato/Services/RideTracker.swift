import Foundation
import CoreLocation
import UserNotifications
import Observation

/// Runs the alert for one stop from the moment its geofence is entered:
/// a heads-up, live distance while the stop gets closer, then a repeating
/// "get off now" alert until the user confirms, passes the stop, or it
/// times out.
///
/// Location is only tracked while a ride is active, to save battery.
/// `ArrivalDecider` makes the decisions; this class feeds it and acts.
@Observable
@MainActor
final class RideTracker: NSObject, CLLocationManagerDelegate, UNUserNotificationCenterDelegate {
    struct Ride: Equatable {
        let stopID: UUID
        let name: String
        let kind: TransportKind
        /// A try-out started by the user. It does not use location.
        let isTest: Bool
        /// Metres left to the stop, when known.
        var distance: Double?
        var isUrgent = false
        var isSnoozed = false
    }

    /// The ride in progress, if any. Shown by the stop list.
    private(set) var ride: Ride?

    private let manager = CLLocationManager()
    @ObservationIgnored private var decider: ArrivalDecider?
    @ObservationIgnored private var target: CLLocation?
    @ObservationIgnored private var previousFix: CLLocation?
    /// When the alerts scheduled with the system are due to start.
    @ObservationIgnored private var alertsDue: Date?
    @ObservationIgnored private var clock: Task<Void, Never>?

    private static let testRepeats = 3
    /// Alerts scheduled ahead while still approaching, in case iOS suspends the app.
    private static let safetyNetRepeats = 2

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.pausesLocationUpdatesAutomatically = false
    }

    // MARK: Starting and ending

    /// Starts the alert for a stop whose geofence was just entered.
    func start(for stop: Stop, isTest: Bool = false) {
        guard ride?.stopID != stop.id else { return }
        if ride != nil { finish() } // A newer stop takes over.

        let now = Date.now
        let guess = isTest ? 8 : ArrivalDecider.firstGuess(radius: stop.radius, typicalSpeed: stop.kind.typicalSpeed)
        decider = ArrivalDecider(radius: stop.radius, startedAt: now, firstGuess: guess,
                                 repeats: isTest ? Self.testRepeats : ArrivalDecider.maxRepeats)
        target = CLLocation(latitude: stop.latitude, longitude: stop.longitude)
        ride = Ride(stopID: stop.id, name: stop.name, kind: stop.kind, isTest: isTest)

        Notifier.postHeadsUp(stopID: stop.id, name: stop.name,
                             distance: isTest ? nil : DistanceFormat.text(stop.radius))
        scheduleSafetyNet(now: now)
        if !isTest {
            manager.allowsBackgroundLocationUpdates = true
            manager.startUpdatingLocation()
        }
        clock = Task { [weak self] in
            var ticks = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                ticks += 1
                await self?.tick(tidy: ticks.isMultiple(of: 5))
            }
        }
    }

    /// Lets the user see and hear the alert without travelling.
    func startTest(for stop: Stop) async {
        _ = await Notifier.requestAuthorization()
        start(for: stop, isTest: true)
    }

    /// "Got it": the user is getting off.
    func acknowledge() {
        guard let ride else { return }
        Notifier.clear(stopID: ride.stopID)
        finish()
    }

    /// Pauses the urgent alert for a minute.
    func snooze() {
        guard let current = ride, current.isUrgent else { return }
        let now = Date.now
        decider?.snooze(at: now)
        Notifier.clear(stopID: current.stopID)
        let resume = now.addingTimeInterval(ArrivalDecider.snoozeTime)
        Notifier.scheduleAlerts(stopID: current.stopID, name: current.name, firstAt: resume, repeats: repeats, now: now)
        alertsDue = resume
        ride?.isSnoozed = true
    }

    /// The geofence reported leaving the stop's circle.
    func exitedRegion(stopID: UUID) {
        guard ride?.stopID == stopID, ride?.isTest == false, var decider else { return }
        let action = decider.exitedRegion(at: .now)
        self.decider = decider
        handle(action)
    }

    private func finish() {
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        clock?.cancel()
        clock = nil
        if let ride { Notifier.cancelPendingAlerts(stopID: ride.stopID) }
        ride = nil
        decider = nil
        target = nil
        previousFix = nil
        alertsDue = nil
    }

    // MARK: Decisions

    private func tick(tidy: Bool) async {
        guard var decider else { return }
        let action = decider.timeUpdate(at: .now)
        self.decider = decider
        handle(action)
        if tidy, let ride, ride.isUrgent {
            await Notifier.keepOnlyLatest(stopID: ride.stopID)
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
        let action = decider.locationUpdate(distance: fix.distance(from: target),
                                            accuracy: fix.horizontalAccuracy,
                                            speed: speed,
                                            at: .now)
        self.decider = decider
        handle(action)
    }

    private func handle(_ action: ArrivalDecider.Action) {
        switch action {
        case .none:
            // While approaching, keep the scheduled alerts on the latest estimate.
            if let decider, decider.phase == .approaching, let alertsDue,
               abs(decider.deadline.timeIntervalSince(alertsDue)) > 5 {
                scheduleSafetyNet(now: .now)
            }
        case .alert:
            startUrgentAlerts()
        case .end:
            // Leave the last delivered alert on screen: the user may have missed it.
            finish()
        }
        if ride != nil { ride?.distance = decider?.distance }
    }

    private func scheduleSafetyNet(now: Date) {
        guard let ride, let decider else { return }
        Notifier.scheduleAlerts(stopID: ride.stopID, name: ride.name, firstAt: decider.deadline,
                                repeats: min(Self.safetyNetRepeats, repeats), now: now)
        alertsDue = decider.deadline
    }

    private func startUrgentAlerts() {
        guard let current = ride else { return }
        let now = Date.now
        // If the system is delivering the scheduled alert right now, build on
        // it instead of sounding a second one.
        let systemIsAlerting = alertsDue.map { abs($0.timeIntervalSince(now)) <= 3 } ?? false
        let first = systemIsAlerting ? (alertsDue ?? now) : now
        Notifier.scheduleAlerts(stopID: current.stopID, name: current.name, firstAt: first,
                                repeats: repeats, keepFirst: systemIsAlerting, now: now)
        alertsDue = first
        ride?.isUrgent = true
        ride?.isSnoozed = false
    }

    private var repeats: Int { decider?.repeats ?? ArrivalDecider.maxRepeats }

    // MARK: CLLocationManagerDelegate

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let fix = locations.last else { return }
        Task { @MainActor in received(fix) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // No position for now, e.g. underground. The decider falls back on time.
    }

    // MARK: UNUserNotificationCenterDelegate

    /// Show ride notifications while the app is open too.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        guard let text = info[Notifier.stopIDKey] as? String, let stopID = UUID(uuidString: text) else { return }
        let name = info[Notifier.stopNameKey] as? String ?? ""
        await respond(to: response.actionIdentifier, stopID: stopID, name: name)
    }

    private func respond(to action: String, stopID: UUID, name: String) {
        // After iOS has restarted the app there is no ride in memory, but the
        // scheduled alerts still need to be stopped or moved.
        let isCurrent = ride?.stopID == stopID
        switch action {
        case Notifier.gotItAction:
            if isCurrent { acknowledge() } else { Notifier.clear(stopID: stopID) }
        case Notifier.snoozeAction:
            if isCurrent {
                snooze() // Does nothing before the urgent alert has started.
            } else {
                let now = Date.now
                Notifier.clear(stopID: stopID)
                Notifier.scheduleAlerts(stopID: stopID, name: name,
                                        firstAt: now.addingTimeInterval(ArrivalDecider.snoozeTime),
                                        repeats: ArrivalDecider.maxRepeats, now: now)
            }
        default:
            break // A tap opens the app, which shows the ride.
        }
    }
}
