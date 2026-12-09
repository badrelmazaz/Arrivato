// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// One saved stop in the list: its kind, name, and when it alerts.
struct StopRow: View {
    let stop: Stop

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Keeps the names in a column, and grows with the text.
    @ScaledMetric(relativeTo: .body) private var iconWidth = 30.0

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // The icon sits in the first line of the name, so the name keeps the full width.
            VStack(alignment: .leading) {
                Text("\(Text(Image(systemName: stop.kind.symbolName)).foregroundStyle(iconStyle)) \(stop.name)")
                    .accessibilityLabel("\(stop.kind.displayName), \(stop.name)")
                Text(summary)
                    .foregroundStyle(.secondary)
                if !stop.isEnabled {
                    Label("Alerts off", systemImage: "bell.slash")
                        .foregroundStyle(.secondary)
                }
            }
        } else {
            HStack {
                Image(systemName: stop.kind.symbolName)
                    .foregroundStyle(iconStyle)
                    .frame(width: iconWidth)
                    .accessibilityLabel(stop.kind.displayName)
                VStack(alignment: .leading) {
                    Text(stop.name)
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if !stop.isEnabled {
                    Spacer()
                    Image(systemName: "bell.slash")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Alerts off")
                }
            }
        }
    }

    private var iconStyle: AnyShapeStyle {
        stop.isEnabled ? AnyShapeStyle(stop.kind.tint) : AnyShapeStyle(.secondary)
    }

    private var summary: String {
        let distance = "\(DistanceFormat.text(stop.radius)) before"
        guard stop.usesSchedule else { return "\(distance) · any time" }
        return "\(distance) · \(ScheduleFormat.time(stop.startMinute)) to \(ScheduleFormat.time(stop.endMinute))"
    }
}
