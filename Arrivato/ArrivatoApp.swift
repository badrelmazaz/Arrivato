// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftData
import SwiftUI
import UserNotifications

@main
struct ArrivatoApp: App {
    let container: ModelContainer
    @State private var monitor: StopMonitor
    @State private var rides: RideTracker

    init() {
        let container = Self.makeContainer()
        self.container = container
        // The delegate must be in place before launch finishes, so that a tap
        // on "Got it" in a notification reaches the app even when iOS starts
        // it in the background.
        let rides = RideTracker()
        UNUserNotificationCenter.current().delegate = rides
        Notifier.registerCategory()
        _rides = State(initialValue: rides)
        let monitor = Self.makeMonitor(container: container, rides: rides)
        _monitor = State(initialValue: monitor)
        // Start listening as early as possible: when iOS relaunches the app in
        // the background for a geofence event, this is the code that receives it.
        Task { await monitor.start() }
    }

    private static func makeContainer() -> ModelContainer {
        #if DEBUG
            // UI tests start empty and leave the saved stops alone.
            if UITestMode.isOn {
                let container = try! ModelContainer(for: Stop.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
                if UITestMode.hasSamples { UITestMode.addSamples(to: container) }
                return container
            }
        #endif
        return try! ModelContainer(for: Stop.self)
    }

    private static func makeMonitor(container: ModelContainer, rides: RideTracker) -> StopMonitor {
        #if DEBUG
            if UITestMode.isOn {
                return StopMonitor(container: container, rides: rides, makeWatcher: { NoRegionWatcher() })
            }
        #endif
        return StopMonitor(container: container, rides: rides)
    }

    var body: some Scene {
        WindowGroup {
            StopListView()
                .environment(monitor)
                .environment(rides)
        }
        .modelContainer(container)
    }
}
