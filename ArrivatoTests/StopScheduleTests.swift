// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import XCTest

@testable import Arrivato

final class StopScheduleTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        return calendar
    }()

    /// 2026-12-07 is a Monday (weekday 2).
    private func date(day: Int, _ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func stop(weekdays: [Int], from start: Int, to end: Int) -> Stop {
        let stop = Stop(name: "Test", coordinate: CLLocationCoordinate2D(latitude: 52.2288, longitude: 21.0032))
        stop.usesSchedule = true
        stop.weekdays = weekdays
        stop.startMinute = start
        stop.endMinute = end
        return stop
    }

    func testWithoutScheduleAlwaysActive() {
        let stop = stop(weekdays: [], from: 0, to: 0)
        stop.usesSchedule = false
        XCTAssertTrue(stop.isActive(at: date(day: 7, 3, 0), calendar: calendar))
    }

    func testDisabledStopIsNeverActive() {
        let stop = stop(weekdays: [2], from: 7 * 60, to: 9 * 60)
        stop.isEnabled = false
        XCTAssertFalse(stop.isActive(at: date(day: 7, 8, 0), calendar: calendar))
    }

    func testDaytimeWindowIncludesBothEnds() {
        let stop = stop(weekdays: [2, 3, 4, 5, 6], from: 7 * 60, to: 9 * 60)
        XCTAssertFalse(stop.isActive(at: date(day: 7, 6, 59), calendar: calendar))
        XCTAssertTrue(stop.isActive(at: date(day: 7, 7, 0), calendar: calendar))
        XCTAssertTrue(stop.isActive(at: date(day: 7, 9, 0), calendar: calendar))
        XCTAssertFalse(stop.isActive(at: date(day: 7, 9, 1), calendar: calendar))
    }

    func testOtherWeekdaysAreInactive() {
        let stop = stop(weekdays: [2, 3, 4, 5, 6], from: 7 * 60, to: 9 * 60)
        // Sunday 6 December and Saturday 12 December 2026.
        XCTAssertFalse(stop.isActive(at: date(day: 6, 8, 0), calendar: calendar))
        XCTAssertFalse(stop.isActive(at: date(day: 12, 8, 0), calendar: calendar))
    }

    func testWindowAcrossMidnightBelongsToTheDayItStarts() {
        // Mondays 22:00 to 01:00.
        let stop = stop(weekdays: [2], from: 22 * 60, to: 60)
        XCTAssertFalse(stop.isActive(at: date(day: 7, 21, 59), calendar: calendar))
        XCTAssertTrue(stop.isActive(at: date(day: 7, 22, 0), calendar: calendar))
        XCTAssertTrue(stop.isActive(at: date(day: 7, 23, 59), calendar: calendar))
        // Tuesday just after midnight still counts as Monday's window.
        XCTAssertTrue(stop.isActive(at: date(day: 8, 0, 30), calendar: calendar))
        XCTAssertTrue(stop.isActive(at: date(day: 8, 1, 0), calendar: calendar))
        XCTAssertFalse(stop.isActive(at: date(day: 8, 1, 1), calendar: calendar))
        // Monday just after midnight belongs to Sunday, which is not chosen.
        XCTAssertFalse(stop.isActive(at: date(day: 7, 0, 30), calendar: calendar))
        // Tuesday evening is not chosen either.
        XCTAssertFalse(stop.isActive(at: date(day: 8, 22, 30), calendar: calendar))
    }

    func testWindowAcrossMidnightFromSaturdayIntoSunday() {
        // Saturdays (7) 23:00 to 02:00; the tail falls on Sunday (1).
        let stop = stop(weekdays: [7], from: 23 * 60, to: 2 * 60)
        XCTAssertTrue(stop.isActive(at: date(day: 12, 23, 30), calendar: calendar))
        XCTAssertTrue(stop.isActive(at: date(day: 13, 1, 30), calendar: calendar))
        XCTAssertFalse(stop.isActive(at: date(day: 13, 23, 30), calendar: calendar))
    }

    func testComingNearShortlyBeforeTheWindowAlerts() {
        let stop = stop(weekdays: [2, 3, 4, 5, 6], from: 7 * 60, to: 9 * 60)
        XCTAssertFalse(stop.alertsOnEntry(at: date(day: 7, 6, 49), calendar: calendar))
        XCTAssertTrue(stop.alertsOnEntry(at: date(day: 7, 6, 50), calendar: calendar))
        XCTAssertTrue(stop.alertsOnEntry(at: date(day: 7, 6, 59), calendar: calendar))
        XCTAssertTrue(stop.alertsOnEntry(at: date(day: 7, 9, 0), calendar: calendar))
        // The end is not stretched, and neither is a day that is not chosen.
        XCTAssertFalse(stop.alertsOnEntry(at: date(day: 7, 9, 1), calendar: calendar))
        XCTAssertFalse(stop.alertsOnEntry(at: date(day: 6, 6, 55), calendar: calendar))

        stop.isEnabled = false
        XCTAssertFalse(stop.alertsOnEntry(at: date(day: 7, 6, 55), calendar: calendar))
    }

    func testComingNearShortlyBeforeUnusualWindowsAlerts() {
        // Mondays from midnight: the lead falls on Sunday.
        let midnight = stop(weekdays: [2], from: 0, to: 60)
        XCTAssertTrue(midnight.alertsOnEntry(at: date(day: 6, 23, 55), calendar: calendar))
        XCTAssertFalse(midnight.alertsOnEntry(at: date(day: 7, 23, 55), calendar: calendar))

        // Shorter than the lead itself: over again ten minutes from 6:58.
        let short = stop(weekdays: [2], from: 7 * 60, to: 7 * 60 + 5)
        XCTAssertTrue(short.alertsOnEntry(at: date(day: 7, 6, 58), calendar: calendar))
    }

    func testActiveUntilTheLastMinuteOfTheWindow() {
        let day = stop(weekdays: [2], from: 7 * 60, to: 9 * 60)
        XCTAssertEqual(day.activeUntil(from: date(day: 7, 8, 55), calendar: calendar), date(day: 7, 9, 0))
        XCTAssertEqual(day.activeUntil(from: date(day: 7, 9, 0), calendar: calendar), date(day: 7, 9, 0))
        XCTAssertNil(day.activeUntil(from: date(day: 7, 9, 1), calendar: calendar))

        let night = stop(weekdays: [2], from: 22 * 60, to: 60)
        XCTAssertEqual(night.activeUntil(from: date(day: 7, 23, 0), calendar: calendar), date(day: 8, 1, 0))
        XCTAssertEqual(night.activeUntil(from: date(day: 8, 0, 30), calendar: calendar), date(day: 8, 1, 0))
    }

    func testActiveUntilLooksPastWindowsThatTouch() {
        // Monday to Wednesday, all day: on Monday noon the end is not within a day.
        let stop = stop(weekdays: [2, 3, 4], from: 0, to: 24 * 60 - 1)
        XCTAssertNil(stop.activeUntil(from: date(day: 7, 12, 0), calendar: calendar))
        XCTAssertEqual(stop.activeUntil(from: date(day: 9, 12, 0), calendar: calendar), date(day: 9, 23, 59))
    }

    func testNoEndWithoutASchedule() {
        let stop = stop(weekdays: [], from: 0, to: 0)
        stop.usesSchedule = false
        XCTAssertNil(stop.activeUntil(from: date(day: 7, 8, 0), calendar: calendar))
    }
}
