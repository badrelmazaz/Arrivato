// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import XCTest

@testable import Arrivato

final class ArrivalDeciderTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func time(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    private func decider(radius: Double = 1500, firstGuess: TimeInterval = 60) -> ArrivalDecider {
        ArrivalDecider(radius: radius, startedAt: start, firstGuess: firstGuess)
    }

    func testThresholdFollowsSpeedWithinLimits() {
        // Slow or unknown speed: the minimum.
        XCTAssertEqual(ArrivalDecider.threshold(radius: 1500, speed: 0), 150)
        XCTAssertEqual(ArrivalDecider.threshold(radius: 1500, speed: -1), 150)
        // 20 m/s for 35 s.
        XCTAssertEqual(ArrivalDecider.threshold(radius: 1500, speed: 20), 700)
        // Never beyond the stop's own radius.
        XCTAssertEqual(ArrivalDecider.threshold(radius: 300, speed: 20), 300)
        XCTAssertEqual(ArrivalDecider.threshold(radius: 100, speed: 0), 100)
    }

    func testAlertsWhenCloseEnoughForTheSpeed() {
        var decider = decider()
        XCTAssertEqual(decider.locationUpdate(distance: 1400, accuracy: 10, speed: 20, at: time(1)), .none)
        XCTAssertEqual(decider.phase, .approaching)
        XCTAssertEqual(decider.locationUpdate(distance: 900, accuracy: 10, speed: 20, at: time(26)), .none)
        XCTAssertEqual(decider.locationUpdate(distance: 690, accuracy: 10, speed: 20, at: time(36)), .alert)
        XCTAssertEqual(decider.phase, .urgent)
        XCTAssertEqual(decider.distance, 690)
    }

    func testDeadlineFollowsEstimatedArrival() {
        var decider = decider()
        // 1400 m away at 20 m/s: 700 m to the threshold, 35 s.
        _ = decider.locationUpdate(distance: 1400, accuracy: 10, speed: 20, at: time(1))
        XCTAssertEqual(decider.deadline, time(36))
        // Standing still far away: pushed out, but never more than two minutes.
        _ = decider.locationUpdate(distance: 1400, accuracy: 10, speed: 0, at: time(2))
        XCTAssertEqual(decider.deadline, time(122))
    }

    func testAlertsOnTimeWhenNoLocationArrives() {
        var decider = decider(firstGuess: 40)
        XCTAssertEqual(decider.timeUpdate(at: time(39)), .none)
        XCTAssertEqual(decider.timeUpdate(at: time(40)), .alert)
    }

    func testVagueLocationsAreIgnored() {
        var decider = decider(radius: 300, firstGuess: 40)
        // 500 m accuracy says nothing about a 300 m circle.
        XCTAssertEqual(decider.locationUpdate(distance: 50, accuracy: 500, speed: 5, at: time(5)), .none)
        XCTAssertNil(decider.distance)
        XCTAssertEqual(decider.locationUpdate(distance: 50, accuracy: 500, speed: 5, at: time(40)), .alert)
    }

    func testLastEstimateHoldsWhenLocationsStop() {
        var decider = decider()
        _ = decider.locationUpdate(distance: 1400, accuracy: 10, speed: 20, at: time(1))
        // Tunnel: nothing more arrives. The alert still comes at the estimate.
        XCTAssertEqual(decider.timeUpdate(at: time(35)), .none)
        XCTAssertEqual(decider.timeUpdate(at: time(36)), .alert)
    }

    func testUrgentTimesOutAfterAllRepeats() {
        var decider = decider(firstGuess: 10)
        XCTAssertEqual(decider.timeUpdate(at: time(10)), .alert)
        let cap = ArrivalDecider.repeatInterval * Double(ArrivalDecider.maxRepeats + 1)
        XCTAssertEqual(decider.timeUpdate(at: time(10 + cap - 1)), .none)
        XCTAssertEqual(decider.timeUpdate(at: time(10 + cap)), .end(.timedOut))
        XCTAssertEqual(decider.phase, .ended)
        XCTAssertEqual(decider.timeUpdate(at: time(10 + cap + 5)), .none)
    }

    func testFewerRepeatsTimeOutSooner() {
        var decider = ArrivalDecider(radius: 300, startedAt: start, firstGuess: 8, repeats: 3)
        XCTAssertEqual(decider.timeUpdate(at: time(8)), .alert)
        XCTAssertEqual(decider.timeUpdate(at: time(87)), .none)
        XCTAssertEqual(decider.timeUpdate(at: time(88)), .end(.timedOut))
    }

    func testSnoozePausesThenAlertsAgain() {
        var decider = decider(firstGuess: 10)
        _ = decider.timeUpdate(at: time(10))
        decider.snooze(at: time(15))
        XCTAssertEqual(decider.timeUpdate(at: time(60)), .none)
        XCTAssertEqual(decider.timeUpdate(at: time(15 + ArrivalDecider.snoozeTime)), .alert)
        // The time-out counts again from the new alert, not from the first.
        XCTAssertEqual(decider.timeUpdate(at: time(200)), .none)
    }

    func testEndsWhenTheStopIsPassed() {
        var decider = decider()
        _ = decider.locationUpdate(distance: 600, accuracy: 10, speed: 20, at: time(1))
        XCTAssertEqual(decider.phase, .urgent)
        XCTAssertEqual(decider.locationUpdate(distance: 40, accuracy: 10, speed: 20, at: time(30)), .none)
        // Moving away again, but not far yet.
        XCTAssertEqual(decider.locationUpdate(distance: 300, accuracy: 10, speed: 20, at: time(45)), .none)
        XCTAssertEqual(decider.locationUpdate(distance: 500, accuracy: 10, speed: 20, at: time(55)), .end(.passed))
    }

    func testRideThatNeverGetsCloseIsDropped() {
        var decider = decider()
        var action = ArrivalDecider.Action.none
        // Standing still inside the circle, far from the stop.
        for second in stride(from: 1.0, through: ArrivalDecider.maxApproachTime, by: 1) where action == .none {
            action = decider.locationUpdate(distance: 1200, accuracy: 10, speed: 0, at: time(second))
        }
        XCTAssertEqual(action, .end(.timedOut))
    }

    func testExitEventEndsTheRideUnlessAFreshPositionSaysInside() {
        var jitter = decider()
        XCTAssertEqual(jitter.exitedRegion(at: time(5)), .none, "too soon after entry")

        var inside = decider()
        _ = inside.locationUpdate(distance: 1000, accuracy: 10, speed: 5, at: time(50))
        XCTAssertEqual(inside.exitedRegion(at: time(60)), .none)

        var gone = decider()
        _ = gone.locationUpdate(distance: 1450, accuracy: 10, speed: 5, at: time(10))
        _ = gone.locationUpdate(distance: 1600, accuracy: 10, speed: 5, at: time(50))
        XCTAssertEqual(gone.exitedRegion(at: time(60)), .end(.passed))

        var blind = decider()
        XCTAssertEqual(blind.exitedRegion(at: time(45)), .end(.passed))
    }

    func testFirstGuessIsBounded() {
        XCTAssertEqual(ArrivalDecider.firstGuess(radius: 1500, typicalSpeed: 25), 60)
        XCTAssertEqual(ArrivalDecider.firstGuess(radius: 300, typicalSpeed: 8), 37.5)
        XCTAssertEqual(ArrivalDecider.firstGuess(radius: 100, typicalSpeed: 25), 15)
        XCTAssertEqual(ArrivalDecider.firstGuess(radius: 5000, typicalSpeed: 8), 120)
    }
}
