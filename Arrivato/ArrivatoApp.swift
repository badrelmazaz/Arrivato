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
        let container = try! ModelContainer(for: Stop.self)
        self.container = container
        // The delegate must be in place before launch finishes, so that a tap
        // on "Got it" in a notification reaches the app even when iOS starts
        // it in the background.
        let rides = RideTracker()
        UNUserNotificationCenter.current().delegate = rides
        Notifier.registerCategory()
        _rides = State(initialValue: rides)
        let monitor = StopMonitor(container: container, rides: rides)
        _monitor = State(initialValue: monitor)
        // Start listening as early as possible: when iOS relaunches the app in
        // the background for a geofence event, this is the code that receives it.
        Task { await monitor.start() }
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
