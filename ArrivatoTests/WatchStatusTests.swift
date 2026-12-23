// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import Testing

@testable import Arrivato

@Suite("The status line on the stop list")
@MainActor
struct WatchStatusTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let allGood = AlertReadiness(
        notificationsAllowed: true, soundOn: true, timeSensitiveOn: true, showsOnLockScreen: true,
        showsBanners: true, locationAlways: true, locationPrecise: true, backgroundRefreshOn: true, canWatchStops: true)

    private func status(_ stops: [Stop], _ readiness: AlertReadiness? = nil) -> WatchStatus {
        WatchStatus(stops: stops, maxStops: 20, readiness: readiness ?? allGood, at: now)
    }

    private func stops(_ count: Int) -> [Stop] { (0..<count).map { TestStops.tram("Stop \($0)") } }

    /// A stop that alerts on every day but today, all day.
    private func notToday() -> Stop {
        let stop = TestStops.tram("Not today")
        let today = Calendar.current.component(.weekday, from: now)
        stop.usesSchedule = true
        stop.weekdays = (1...7).filter { $0 != today }
        stop.startMinute = 0
        stop.endMinute = 24 * 60 - 1
        return stop
    }

    @Test("Says how many stops are watched when nothing is in the way")
    func ready() {
        #expect(status(stops(3)) == .ready(stops: 3, until: nil))
    }

    @Test("Does not count stops iOS cannot watch")
    func moreThanTheLimit() {
        #expect(status(stops(24)) == .ready(stops: 20, until: nil))
        // The one stop that could alert now comes after the first 20.
        #expect(status((0..<20).map { _ in notToday() } + stops(1)) == .outsideTimes)
    }

    @Test("Does not promise anything while every stop is off")
    func allOff() {
        let off = TestStops.tram()
        off.isEnabled = false
        #expect(status([off]) == .allOff)
    }

    @Test("Does not promise an alert outside the usual times of every stop")
    func outsideTimes() {
        #expect(status([notToday()]) == .outsideTimes)
        #expect(status([notToday()] + stops(2)) == .ready(stops: 2, until: nil))
    }

    @Test("Says until when, if the usual times of a stop end today")
    func endsSoon() throws {
        let stop = TestStops.tram("Commute")
        let end = try #require(Calendar.current.dateInterval(of: .minute, for: now.addingTimeInterval(5 * 60))?.start)
        let parts = Calendar.current.dateComponents([.hour, .minute], from: end)
        stop.usesSchedule = true
        stop.weekdays = Array(1...7)
        stop.endMinute = try #require(parts.hour) * 60 + #require(parts.minute)
        stop.startMinute = (stop.endMinute + 24 * 60 - 120) % (24 * 60)
        #expect(status([stop] + stops(2)) == .ready(stops: 3, until: end))
    }

    @Test("Any problem comes before the good news", arguments: 0..<9)
    func problems(index: Int) {
        let settings: [WritableKeyPath<AlertReadiness, Bool>] = [
            \.notificationsAllowed, \.soundOn, \.timeSensitiveOn, \.showsOnLockScreen,
            \.showsBanners, \.locationAlways, \.locationPrecise, \.backgroundRefreshOn, \.canWatchStops
        ]
        var readiness = allGood
        readiness[keyPath: settings[index]] = false
        guard case .problem(let row) = status(stops(3), readiness) else {
            Issue.record("No problem reported")
            return
        }
        #expect(!row.isOK)
    }
}
