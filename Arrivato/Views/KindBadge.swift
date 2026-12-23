// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// The symbol of a kind of transport on a disc of its colour. Grey when the
/// stop is switched off.
struct KindBadge: View {
    let kind: TransportKind
    var isOn = true

    @ScaledMetric(relativeTo: .body) private var diameter = 42.0

    var body: some View {
        let diameter = min(diameter, 72)
        Image(systemName: kind.symbolName)
            // Sized by the disc, so that a wide symbol never touches its edge.
            .font(.system(size: diameter * 0.42, weight: .semibold))
            // White in light mode, dark in dark mode, where the colours are light.
            .foregroundStyle(isOn ? AnyShapeStyle(.background) : AnyShapeStyle(.secondary))
            .frame(width: diameter, height: diameter)
            .background(isOn ? AnyShapeStyle(kind.tint) : AnyShapeStyle(.fill.tertiary), in: .circle)
            .accessibilityLabel(kind.displayName)
    }
}
