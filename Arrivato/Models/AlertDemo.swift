// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation

/// Timing of "Try the alert": a short countdown, the heads-up, then "get off
/// now" with a couple of repeats. Everything else is the real ride alert.
enum AlertDemo {
    /// Seconds before the heads-up: time to lock the phone or go to the Home Screen.
    static let countdown: TimeInterval = 10
    /// Seconds from the heads-up to "get off now". Long enough to tell the two
    /// apart, short enough to keep watching.
    static let urgentGap: TimeInterval = 10
    /// Repeats of "get off now", at the real spacing, if nobody taps "Got it".
    static let repeats = 2
    /// Shown when the demo is not started from a saved stop.
    static let sampleStopName = "Sample Stop"

    /// When the heads-up and each "get off now" alert are due for a demo
    /// started at `start`.
    static func schedule(from start: Date) -> (headsUp: Date, alerts: [Date]) {
        let headsUp = start.addingTimeInterval(countdown)
        let first = headsUp.addingTimeInterval(urgentGap)
        let alerts = (0...repeats).map { first.addingTimeInterval(Double($0) * ArrivalDecider.repeatInterval) }
        return (headsUp, alerts)
    }
}
