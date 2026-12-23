// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// Shown while there are no saved stops: what the app does and how to begin.
struct EmptyStopsView: View {
    let onAdd: () -> Void
    let onTryAlert: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("No stops yet", systemImage: "tram.fill")
        } description: {
            Text("Add the stop where you get off and Arrivato will remind you when you get close.")
        } actions: {
            // Explicit styles keep the two buttons separate inside a list row.
            Button("Add stop", action: onAdd)
                .buttonStyle(.borderedProminent)
            Button("Try the alert", action: onTryAlert)
                .buttonStyle(.bordered)
        }
    }
}
