// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation

/// The one line at the top of the stop list: whether the user can doze off.
///
/// It only says so when nothing is known to be in the way of an alert. A
/// promise the phone cannot keep is worse than none.
enum WatchStatus: Equatable {
    /// Everything is in place and this many stops are watched.
    case ready(stops: Int)
    /// Every saved stop is switched off.
    case allOff
    /// Something would stop or weaken the alert. The first problem found.
    case problem(AlertReadiness.Row)

    /// - Parameters:
    ///   - enabledStops: how many saved stops are switched on.
    ///   - maxStops: how many iOS watches at once.
    init(enabledStops: Int, maxStops: Int, readiness: AlertReadiness) {
        if let problem = readiness.warnings.first {
            self = .problem(problem)
        } else if enabledStops == 0 {
            self = .allOff
        } else {
            self = .ready(stops: min(enabledStops, maxStops))
        }
    }
}
