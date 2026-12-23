// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

extension TransportKind {
    /// The colour of this kind's icon. It helps to tell stops apart at a
    /// glance but is never the only sign: every kind has its own symbol and
    /// name. Each colour has at least 4.5:1 contrast on the list background,
    /// in light and in dark mode.
    var tint: Color {
        switch self {
        case .tram: Color(.kindTram)
        case .metro: Color(.kindMetro)
        case .train: Color(.kindTrain)
        case .bus: Color(.kindBus)
        case .other: Color(.kindOther)
        }
    }
}
