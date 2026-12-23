// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// One saved stop in the list, like an alarm in Clock: tap it to change it,
/// use the switch to turn its alert on or off.
struct StopRow: View {
    @Bindable var stop: Stop
    let onEdit: () -> Void
    let onSwitched: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            Button(action: onEdit) {
                layout {
                    KindBadge(kind: stop.kind, isOn: stop.isEnabled)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stop.name)
                            .font(.headline)
                            .foregroundStyle(stop.isEnabled ? .primary : .secondary)
                        Text(summary)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edits the stop")

            // At the largest text sizes the switch has a line of its own, with its label.
            if isStacked {
                Toggle("Alert", isOn: $stop.isEnabled)
                    .accessibilityLabel("Alert for \(stop.name)")
            } else {
                Toggle("Alert for \(stop.name)", isOn: $stop.isEnabled)
                    .labelsHidden()
            }
        }
        .padding(.vertical, 4)
        .animation(.smooth(duration: 0.25), value: stop.isEnabled)
        .sensoryFeedback(.selection, trigger: stop.isEnabled)
        .onChange(of: stop.isEnabled, onSwitched)
    }

    private var summary: String {
        let distance = "\(DistanceFormat.text(stop.radius)) before"
        guard stop.usesSchedule else { return "\(distance) · any time" }
        return "\(distance) · \(ScheduleFormat.time(stop.startMinute)) to \(ScheduleFormat.time(stop.endMinute))"
    }
}
