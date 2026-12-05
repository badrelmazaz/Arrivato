import SwiftUI
import SwiftData

@main
struct ArrivatoApp: App {
    let container: ModelContainer
    @State private var monitor: StopMonitor

    init() {
        let container = try! ModelContainer(for: Stop.self)
        self.container = container
        let monitor = StopMonitor(container: container)
        _monitor = State(initialValue: monitor)
        // Start listening as early as possible: when iOS relaunches the app in
        // the background for a geofence event, this is the code that receives it.
        Task { await monitor.start() }
    }

    var body: some Scene {
        WindowGroup {
            StopListView()
                .environment(monitor)
        }
        .modelContainer(container)
    }
}
