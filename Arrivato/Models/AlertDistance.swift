// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation

/// The alert distance as a slider sees it. The scale is stretched at the short
/// end, where 50 m matters, and squeezed at the long end, where it does not.
enum AlertDistance {
    static let range = 150.0...5000.0

    /// Where a distance sits on the slider, from 0 to 1.
    static func position(of meters: Double) -> Double {
        let meters = min(max(meters, range.lowerBound), range.upperBound)
        return log(meters / range.lowerBound) / log(range.upperBound / range.lowerBound)
    }

    /// The distance at a position on the slider, rounded to a value worth reading.
    static func meters(at position: Double) -> Double {
        let position = min(max(position, 0), 1)
        let exact = range.lowerBound * pow(range.upperBound / range.lowerBound, position)
        let step: Double =
            switch exact {
            case ..<1000: 50
            case ..<2000: 100
            default: 250
            }
        return min(max((exact / step).rounded() * step, range.lowerBound), range.upperBound)
    }

    /// Whole minutes a ride needs for the distance at a typical speed. Nil for
    /// less than one.
    static func minutes(for meters: Double, by kind: TransportKind) -> Int? {
        let minutes = Int((meters / kind.typicalSpeed / 60).rounded())
        return minutes < 1 ? nil : minutes
    }
}
