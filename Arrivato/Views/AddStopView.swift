// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import MapKit
import SwiftUI

/// The "add a stop" sheet: search for the place first, then set its details.
struct AddStopView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(StopMonitor.self) private var monitor
    @State private var picked: StopCandidate?

    var body: some View {
        NavigationStack {
            StopSearchView(
                nearby: nearby,
                onAllowLocation: allowLocation,
                onPick: { picked = $0 },
                onChooseOnMap: { picked = StopCandidate() }
            )
            .navigationTitle("New stop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .navigationDestination(item: $picked) { place in
                StopEditorView(stop: nil, place: place, onDone: { dismiss() })
            }
        }
        // The editor, once open, does this itself.
        .alertsOnTop(isCovered: picked != nil)
    }

    /// Only while the location was never asked for: iOS asks once.
    private var allowLocation: (() -> Void)? {
        guard monitor.authorization == .notDetermined else { return nil }
        return { monitor.requestLocationForSearch() }
    }

    /// About 50 km around the phone, when iOS already knows where it is.
    private var nearby: MKCoordinateRegion? {
        // Read so that the region follows when the permission is given.
        guard monitor.authorization != .notDetermined else { return nil }
        return monitor.lastKnownLocation.map {
            MKCoordinateRegion(center: $0.coordinate, latitudinalMeters: 50_000, longitudinalMeters: 50_000)
        }
    }
}
