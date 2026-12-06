// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import XCTest
@testable import Arrivato

final class AlertDemoTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func time(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    func testScheduleIsCountdownThenGapThenRepeats() {
        let schedule = AlertDemo.schedule(from: start)
        XCTAssertEqual(schedule.headsUp, time(AlertDemo.countdown))
        XCTAssertEqual(schedule.alerts.count, AlertDemo.repeats + 1)
        let first = AlertDemo.countdown + AlertDemo.urgentGap
        for (index, date) in schedule.alerts.enumerated() {
            XCTAssertEqual(date, time(first + Double(index) * ArrivalDecider.repeatInterval))
        }
    }

    func testDefaultsAreShortEnoughToWatch() {
        XCTAssertEqual(AlertDemo.countdown, 10)
        XCTAssertEqual(AlertDemo.urgentGap, 10)
        XCTAssertEqual(AlertDemo.repeats, 2)
        // From tapping Start to the last repeat: one minute.
        let schedule = AlertDemo.schedule(from: start)
        XCTAssertEqual(schedule.alerts.last, time(60))
    }

    /// The on-screen phases must follow the notifications handed to the system.
    func testDeciderFollowsTheScheduledNotifications() {
        let schedule = AlertDemo.schedule(from: start)
        var decider = ArrivalDecider(radius: 0, startedAt: schedule.headsUp,
                                     firstGuess: AlertDemo.urgentGap, repeats: AlertDemo.repeats)
        XCTAssertEqual(decider.deadline, schedule.alerts[0])
        XCTAssertEqual(decider.timeUpdate(at: schedule.alerts[0].addingTimeInterval(-1)), .none)
        XCTAssertEqual(decider.timeUpdate(at: schedule.alerts[0]), .alert)
        // Still showing through the last repeat, then done one interval later.
        let last = schedule.alerts[AlertDemo.repeats]
        XCTAssertEqual(decider.timeUpdate(at: last.addingTimeInterval(ArrivalDecider.repeatInterval - 1)), .none)
        XCTAssertEqual(decider.timeUpdate(at: last.addingTimeInterval(ArrivalDecider.repeatInterval)), .end(.timedOut))
    }
}
