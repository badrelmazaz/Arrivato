// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation

/// The one line at the top of the stop list: whether the user can doze off.
///
/// It only says so when nothing is known to be in the way of an alert. A
/// promise the phone cannot keep is worse than none.
enum WatchStatus: Equatable {
    /// Everything is in place and this many stops can alert at this time. The
    /// first of their usual times to end does so at `until`, if within a day.
    case ready(stops: Int, until: Date?)
    /// Every saved stop is switched off.
    case allOff
    /// Stops are switched on, but it is outside the usual times of all of them.
    case outsideTimes
    /// Something would stop or weaken the alert. The first problem found.
    case problem(AlertReadiness.Row)

    /// - Parameters:
    ///   - stops: every saved stop, in the order they are watched.
    ///   - maxStops: how many iOS watches at once.
    init(stops: [Stop], maxStops: Int, readiness: AlertReadiness, at date: Date) {
        let watched = stops.filter(\.isEnabled).prefix(maxStops)
        let active = watched.filter { $0.isActive(at: date) }
        if let problem = readiness.warnings.first {
            self = .problem(problem)
        } else if watched.isEmpty {
            self = .allOff
        } else if active.isEmpty {
            self = .outsideTimes
        } else {
            self = .ready(stops: active.count, until: active.compactMap { $0.activeUntil(from: date) }.min())
        }
    }
}
