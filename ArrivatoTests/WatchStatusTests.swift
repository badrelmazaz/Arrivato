// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Testing

@testable import Arrivato

@Suite("The status line on the stop list")
struct WatchStatusTests {
    private let allGood = AlertReadiness(
        notificationsAllowed: true, soundOn: true, timeSensitiveOn: true, showsOnLockScreen: true,
        showsBanners: true, locationAlways: true, locationPrecise: true, canWatchStops: true)

    @Test("Says how many stops are watched when nothing is in the way")
    func ready() {
        #expect(WatchStatus(enabledStops: 3, maxStops: 20, readiness: allGood) == .ready(stops: 3))
    }

    @Test("Does not count stops iOS cannot watch")
    func moreThanTheLimit() {
        #expect(WatchStatus(enabledStops: 24, maxStops: 20, readiness: allGood) == .ready(stops: 20))
    }

    @Test("Does not promise anything while every stop is off")
    func allOff() {
        #expect(WatchStatus(enabledStops: 0, maxStops: 20, readiness: allGood) == .allOff)
    }

    @Test("Any problem comes before the good news", arguments: 0..<8)
    func problems(index: Int) {
        let settings: [WritableKeyPath<AlertReadiness, Bool>] = [
            \.notificationsAllowed, \.soundOn, \.timeSensitiveOn, \.showsOnLockScreen,
            \.showsBanners, \.locationAlways, \.locationPrecise, \.canWatchStops
        ]
        var readiness = allGood
        readiness[keyPath: settings[index]] = false
        guard case .problem(let row) = WatchStatus(enabledStops: 3, maxStops: 20, readiness: readiness) else {
            Issue.record("No problem reported")
            return
        }
        #expect(!row.isOK)
    }
}
