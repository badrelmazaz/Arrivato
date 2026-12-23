// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import Testing

@testable import Arrivato

@Suite("How far along the last stretch a ride is")
struct RideProgressTests {
    private func ride(_ phase: RideTracker.Ride.Phase, distance: Double? = nil, start: Double? = 1000) -> RideTracker.Ride {
        RideTracker.Ride(
            stopID: UUID(), name: "Stop", kind: .train, isTest: false, phase: phase, distance: distance, startDistance: start)
    }

    @Test("Follows the distance", arguments: [(1000.0, 0.0), (750, 0.25), (250, 0.75), (0, 1)])
    func followsDistance(distance: Double, progress: Double) {
        #expect(ride(.comingUp, distance: distance).progress == progress)
    }

    @Test("Stays at the start when the first position is outside the circle")
    func outsideTheCircle() {
        #expect(ride(.comingUp, distance: 1300).progress == 0)
    }

    @Test("Is unknown without a position")
    func unknown() {
        #expect(ride(.comingUp).progress == nil)
        #expect(ride(.comingUp, distance: 200, start: nil).progress == nil)
        #expect(ride(.comingUp, distance: 200, start: 0).progress == nil)
    }

    @Test("Is complete at get off now, however far the stop still is")
    func complete() {
        #expect(ride(.urgent, distance: 500).progress == 1)
        #expect(ride(.snoozed).progress == 1)
        #expect(ride(.countdown(until: .now)).progress == 0)
    }
}
