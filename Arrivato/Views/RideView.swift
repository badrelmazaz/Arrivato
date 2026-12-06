// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// The card shown while a ride is active: which stop, how far, and a large
/// "Got it" button. Pulses haptics while "get off now" is showing.
struct RideCard: View {
    let ride: RideTracker.Ride
    let onGotIt: () -> Void
    let onSnooze: () -> Void

    @State private var pulse = 0

    private var isAlerting: Bool { ride.phase == .urgent }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Label(headline, systemImage: ride.kind.symbolName)
                    .font(.headline)
                    .foregroundStyle(isAlerting ? Color(.urgent) : Color.accentColor)
                Text(ride.name)
                    .font(.title2.bold())
                Text(detail)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)

            Button(action: onGotIt) {
                Text("Got it")
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(isAlerting ? Color(.urgent) : .accentColor)

            if isAlerting {
                Button("Snooze 1 min", action: onSnooze)
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 8)
        .sensoryFeedback(.warning, trigger: pulse)
        .task(id: isAlerting) {
            guard isAlerting else { return }
            while !Task.isCancelled {
                pulse += 1
                try? await Task.sleep(for: .seconds(1.5))
            }
        }
    }

    private var headline: String {
        switch ride.phase {
        case .countdown: "Starting soon"
        case .comingUp: "Coming up"
        case .urgent: "Get off now"
        case .snoozed: "Snoozed"
        }
    }

    private var detail: String {
        if ride.isTest { return "This is a test of the alert." }
        guard let distance = ride.distance else { return "Looking for your position…" }
        return "About \(DistanceFormat.text(distance)) to go"
    }
}
