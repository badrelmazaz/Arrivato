// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import Testing

@testable import Arrivato

struct PermissionCardTests {
    @Test(
        "Without \"Always\" the card asks for location, whatever the state of notifications",
        arguments: [CLAuthorizationStatus.notDetermined, .authorizedWhenInUse, .denied, .restricted], [true, false])
    func locationFirst(location: CLAuthorizationStatus, notificationsUndecided: Bool) {
        #expect(PermissionCard.needed(location: location, notificationsUndecided: notificationsUndecided) == .location)
    }

    @Test("With \"Always\" already given, the card asks for notifications if nobody asked yet")
    func notificationsNext() {
        #expect(PermissionCard.needed(location: .authorizedAlways, notificationsUndecided: true) == .notifications)
    }

    @Test("With \"Always\" given and notifications answered, there is no card")
    func nothingLeftToAsk() {
        #expect(PermissionCard.needed(location: .authorizedAlways, notificationsUndecided: false) == nil)
    }

    @Test("Continue on the notifications card asks for notifications")
    func continueAsksForNotifications() {
        var flow = PermissionFlow()
        // "Always" is already given, so asking for it again shows nothing.
        #expect(flow.continueTapped(location: .authorizedAlways) == [.notifications, .locationAlways])
    }
}
