// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import Testing

@testable import Arrivato

struct PermissionFlowTests {
    @Test("The first tap asks for location only")
    func firstTap() {
        var flow = PermissionFlow()
        #expect(flow.continueTapped(location: .notDetermined) == [.locationWhenInUse])
        #expect(flow.notificationsWaiting)
    }

    @Test(
        "Notifications are asked for once location is allowed",
        arguments: [CLAuthorizationStatus.authorizedWhenInUse, .authorizedAlways])
    func afterTheLocationAnswer(answer: CLAuthorizationStatus) {
        var flow = PermissionFlow()
        _ = flow.continueTapped(location: .notDetermined)
        #expect(flow.locationChanged(to: answer) == [.notifications])
        #expect(!flow.notificationsWaiting)
    }

    @Test("After a refusal nothing more is asked until the next tap", arguments: [CLAuthorizationStatus.denied, .restricted])
    func afterARefusal(answer: CLAuthorizationStatus) {
        var flow = PermissionFlow()
        _ = flow.continueTapped(location: .notDetermined)
        #expect(flow.locationChanged(to: answer).isEmpty)
        #expect(!flow.notificationsWaiting)
        #expect(flow.continueTapped(location: answer) == [.notifications, .locationAlways])
    }

    @Test("While the location prompt is still up, nothing else is asked")
    func whileThePromptIsUp() {
        var flow = PermissionFlow()
        _ = flow.continueTapped(location: .notDetermined)
        #expect(flow.locationChanged(to: .notDetermined).isEmpty)
        #expect(flow.notificationsWaiting)
    }

    @Test("Notifications are asked for once, not on every later change")
    func askedOnce() {
        var flow = PermissionFlow()
        _ = flow.continueTapped(location: .notDetermined)
        _ = flow.locationChanged(to: .authorizedWhenInUse)
        #expect(flow.locationChanged(to: .authorizedAlways).isEmpty)
        #expect(flow.locationChanged(to: .denied).isEmpty)
    }

    @Test("A change nobody asked for, as at launch or from Settings, asks nothing")
    func unrelatedChange() {
        var flow = PermissionFlow()
        #expect(flow.locationChanged(to: .authorizedWhenInUse).isEmpty)
        #expect(flow.locationChanged(to: .denied).isEmpty)
    }

    @Test(
        "The second tap asks for notifications if still open, then for Always",
        arguments: [
            CLAuthorizationStatus.authorizedWhenInUse, .denied
        ])
    func secondTap(location: CLAuthorizationStatus) {
        var flow = PermissionFlow()
        #expect(flow.continueTapped(location: location) == [.notifications, .locationAlways])
        #expect(!flow.notificationsWaiting)
    }
}
