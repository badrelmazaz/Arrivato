// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import XCTest

@testable import Arrivato

final class AlertReadinessTests: XCTestCase {
    private var allGood: AlertReadiness {
        AlertReadiness(
            notificationsAllowed: true, notificationsUndecided: false, soundOn: true,
            timeSensitiveOn: true, showsOnLockScreen: true, showsBanners: true,
            locationAlways: true, locationPrecise: true, backgroundRefreshOn: true, canWatchStops: true)
    }

    private func row(_ id: String, in readiness: AlertReadiness) -> AlertReadiness.Row? {
        readiness.rows.first { $0.id == id }
    }

    func testEverythingOnHasNoWarnings() {
        XCTAssertTrue(allGood.warnings.isEmpty)
        XCTAssertEqual(
            allGood.rows.map(\.id),
            ["notifications", "sound", "timeSensitive", "delivery", "locationAlways", "locationPrecise", "backgroundRefresh", "watching"])
        XCTAssertTrue(allGood.rows.allSatisfy { $0.detail == nil && $0.fix == .none })
    }

    func testNotificationsOffHidesTheirDetailsAndPointsToSettings() {
        var readiness = allGood
        readiness.notificationsAllowed = false
        XCTAssertEqual(row("notifications", in: readiness)?.fix, .notificationSettings)
        XCTAssertNil(row("sound", in: readiness))
        XCTAssertNil(row("timeSensitive", in: readiness))
        XCTAssertNil(row("delivery", in: readiness))
    }

    func testNotAskedYetIsAWarningWithoutASettingsButton() {
        var readiness = allGood
        readiness.notificationsAllowed = false
        readiness.notificationsUndecided = true
        let row = row("notifications", in: readiness)
        XCTAssertEqual(row?.isOK, false)
        XCTAssertEqual(row?.fix, AlertReadiness.Fix.none)
    }

    func testEachNotificationSettingIsReportedOnItsOwn() {
        var silent = allGood
        silent.soundOn = false
        XCTAssertEqual(silent.warnings.map(\.id), ["sound"])

        var noTimeSensitive = allGood
        noTimeSensitive.timeSensitiveOn = false
        XCTAssertEqual(noTimeSensitive.warnings.map(\.id), ["timeSensitive"])

        var noBanner = allGood
        noBanner.showsBanners = false
        XCTAssertEqual(noBanner.warnings.map(\.id), ["delivery"])

        var noLockScreen = allGood
        noLockScreen.showsOnLockScreen = false
        XCTAssertEqual(noLockScreen.warnings.map(\.id), ["delivery"])
    }

    func testLocationWarningsOpenTheAppSettings() {
        var readiness = allGood
        readiness.locationAlways = false
        readiness.locationPrecise = false
        readiness.backgroundRefreshOn = false
        XCTAssertEqual(readiness.warnings.map(\.id), ["locationAlways", "locationPrecise", "backgroundRefresh"])
        XCTAssertTrue(readiness.warnings.allSatisfy { $0.fix == .appSettings })
    }

    func testDeviceThatCannotWatchStopsHasNoSettingsFix() {
        var readiness = allGood
        readiness.canWatchStops = false
        XCTAssertEqual(readiness.warnings.map(\.id), ["watching"])
        XCTAssertEqual(readiness.warnings.first?.fix, AlertReadiness.Fix.none)
    }
}
