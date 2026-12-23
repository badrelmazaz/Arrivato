// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// How early to be warned: the distance in large type, what it means in time,
/// and a slider that is fine-grained where it matters.
struct DistanceControl: View {
    @Binding var radius: Double
    let kind: TransportKind

    var body: some View {
        VStack(alignment: .leading) {
            VStack(alignment: .leading) {
                Text(DistanceFormat.text(radius))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: radius))
                    .animation(.snappy(duration: 0.25), value: radius)
                Text(explanation)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .accessibilityHidden(true)
            Slider(value: position) { Text("Alert distance") }
                .sensoryFeedback(.selection, trigger: radius)
                // VoiceOver steps through the distance itself, 50 m at a time.
                .accessibilityRepresentation {
                    Slider(value: $radius, in: AlertDistance.range, step: 50) { Text("Alert distance") }
                        .accessibilityValue("\(DistanceFormat.text(radius)) \(String(localized: explanation))")
                }
        }
    }

    /// Only a drag writes to the distance, so opening a stop never rounds it.
    private var position: Binding<Double> {
        Binding(
            get: { AlertDistance.position(of: radius) },
            set: { radius = AlertDistance.meters(at: $0) })
    }

    private var explanation: LocalizedStringResource {
        guard let minutes = AlertDistance.minutes(for: radius, by: kind) else {
            return "before the stop, less than a minute away"
        }
        return "before the stop, about \(minutes) min away"
    }
}
