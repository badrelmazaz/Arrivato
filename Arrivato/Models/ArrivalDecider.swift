// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation

/// Decides when an active ride should say "get off now" and when it is over.
///
/// It only sees numbers (distance, accuracy, speed) and times, so it can be
/// tested without Core Location. `RideTracker` feeds it and acts on the result.
///
/// A ride starts when the stop's geofence is entered. It is "approaching"
/// until the stop is close, then "urgent" until it ends.
struct ArrivalDecider {
    enum Phase: Equatable { case approaching, urgent, ended }
    enum EndReason: Equatable { case passed, timedOut }
    enum Action: Equatable {
        case none
        /// Start (or restart after a snooze) the "get off now" alerts.
        case alert
        case end(EndReason)
    }

    /// "Get off now" is never held back to less than this distance, in metres.
    static let minimumThreshold = 150.0
    /// Seconds of travel "get off now" should leave before the stop.
    static let travelTime = 35.0
    /// Seconds between repeats of the urgent alert, and the most repeats.
    static let repeatInterval: TimeInterval = 20
    static let maxRepeats = 8
    static let snoozeTime: TimeInterval = 60
    /// A ride that never gets close is dropped after this long.
    static let maxApproachTime: TimeInterval = 15 * 60
    /// Exit events this soon after the start are treated as GPS jitter.
    static let exitGraceTime: TimeInterval = 30

    let radius: Double
    let startedAt: Date
    /// How often the urgent alert repeats before the ride gives up.
    let repeats: Int
    private(set) var phase = Phase.approaching
    /// Latest trustworthy distance to the stop, in metres.
    private(set) var distance: Double?
    /// When to alert even if no trustworthy location arrives, e.g. underground.
    /// Starts as a guess and follows the estimated arrival while locations come in.
    private(set) var deadline: Date

    private var closest: Double?
    private var lastFixAt: Date?
    private var urgentUntil: Date?
    private var snoozedUntil: Date?

    /// - Parameter firstGuess: seconds until the alert if no location ever arrives.
    init(radius: Double, startedAt: Date, firstGuess: TimeInterval, repeats: Int = ArrivalDecider.maxRepeats) {
        self.radius = radius
        self.startedAt = startedAt
        self.repeats = min(max(repeats, 0), Self.maxRepeats)
        self.deadline = startedAt.addingTimeInterval(firstGuess)
    }

    /// Distance at which "get off now" fires: about `travelTime` seconds of
    /// travel at the current speed, at least `minimumThreshold`, at most the radius.
    static func threshold(radius: Double, speed: Double) -> Double {
        min(radius, max(minimumThreshold, max(speed, 0) * travelTime))
    }

    /// A first guess for `init`: time to cover the radius at a typical speed.
    static func firstGuess(radius: Double, typicalSpeed: Double) -> TimeInterval {
        min(max(radius / max(typicalSpeed, 1), 15), 120)
    }

    /// Call for every location. `speed` is in m/s and negative when unknown.
    mutating func locationUpdate(distance newDistance: Double, accuracy: Double, speed: Double, at now: Date) -> Action {
        guard phase != .ended else { return .none }
        // Too vague to judge the distance (typical underground): rely on time.
        guard accuracy >= 0, accuracy <= max(100, radius / 4) else { return timeUpdate(at: now) }

        distance = newDistance
        lastFixAt = now
        let nearest = min(closest ?? newDistance, newDistance)
        closest = nearest
        if newDistance > nearest + max(200, radius / 4) {
            return finish(.passed)
        }
        if phase == .approaching {
            let threshold = Self.threshold(radius: radius, speed: speed)
            if newDistance <= threshold { return startUrgent(at: now) }
            let remaining = (newDistance - threshold) / max(speed, 2)
            deadline = now.addingTimeInterval(min(max(remaining, 15), 120))
        }
        return timeUpdate(at: now)
    }

    /// Call regularly, also when no location arrives.
    mutating func timeUpdate(at now: Date) -> Action {
        switch phase {
        case .approaching:
            if now.timeIntervalSince(startedAt) >= Self.maxApproachTime { return finish(.timedOut) }
            if now >= deadline { return startUrgent(at: now) }
        case .urgent:
            if let snoozedUntil {
                guard now >= snoozedUntil else { return .none }
                self.snoozedUntil = nil
                return startUrgent(at: now)
            }
            if let urgentUntil, now >= urgentUntil { return finish(.timedOut) }
        case .ended:
            break
        }
        return .none
    }

    /// The user asked for the alerts to pause for `snoozeTime`.
    mutating func snooze(at now: Date) {
        guard phase == .urgent else { return }
        snoozedUntil = now.addingTimeInterval(Self.snoozeTime)
    }

    /// The geofence reported leaving the stop's circle.
    mutating func exitedRegion(at now: Date) -> Action {
        guard phase != .ended, now.timeIntervalSince(startedAt) >= Self.exitGraceTime else { return .none }
        // Trust a fresh distance that still says "inside" over the geofence.
        if let distance, let lastFixAt, distance <= radius, now.timeIntervalSince(lastFixAt) <= 30 {
            return .none
        }
        return finish(.passed)
    }

    private mutating func startUrgent(at now: Date) -> Action {
        phase = .urgent
        // The first alert, the repeats, and one more interval to react to the last.
        urgentUntil = now.addingTimeInterval(Self.repeatInterval * Double(repeats + 1))
        return .alert
    }

    private mutating func finish(_ reason: EndReason) -> Action {
        phase = .ended
        return .end(reason)
    }
}
