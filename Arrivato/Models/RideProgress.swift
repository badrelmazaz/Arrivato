// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation

extension RideTracker.Ride {
    /// How much of the last stretch is behind the rider, from 0 where the
    /// alert distance begins to 1 at "get off now". Nil while the position is
    /// not known.
    var progress: Double? {
        switch phase {
        case .countdown: return 0
        case .urgent, .snoozed: return 1
        case .comingUp:
            guard let distance, let startDistance, startDistance > 0 else { return nil }
            return min(max(1 - distance / startDistance, 0), 1)
        }
    }
}
