// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation

/// The phone entered or left the circle around a stop.
struct RegionEvent: Equatable, Sendable {
    enum Change: Sendable { case entered, exited }

    /// The stop's id as text.
    let identifier: String
    let change: Change
    let date: Date
}

/// The geofence calls `StopMonitor` makes. The app uses Core Location's
/// CLMonitor; tests use a stand-in.
protocol RegionWatcher: Sendable {
    /// The circles being watched.
    var identifiers: [String] { get async }
    /// Watches a circle. One with the same identifier is replaced.
    func add(center: CLLocationCoordinate2D, radius: Double, identifier: String) async
    func remove(_ identifier: String) async
    /// Entries and exits, for as long as the watcher lives.
    func events() -> AsyncStream<RegionEvent>
}

/// Core Location geofences (CLMonitor, iOS 17+).
struct SystemRegionWatcher: RegionWatcher {
    private let monitor: CLMonitor

    init() async {
        // CLMonitor rejects names with punctuation ("Monitor name is not valid").
        monitor = await CLMonitor("ArrivatoStops")
    }

    var identifiers: [String] {
        get async { await monitor.identifiers }
    }

    func add(center: CLLocationCoordinate2D, radius: Double, identifier: String) async {
        let condition = CLMonitor.CircularGeographicCondition(center: center, radius: radius)
        await monitor.add(condition, identifier: identifier, assuming: .unsatisfied)
    }

    func remove(_ identifier: String) async {
        await monitor.remove(identifier)
    }

    func events() -> AsyncStream<RegionEvent> {
        AsyncStream { continuation in
            let task = Task {
                do {
                    for try await event in await monitor.events {
                        switch event.state {
                        case .satisfied:
                            continuation.yield(RegionEvent(identifier: event.identifier, change: .entered, date: event.date))
                        case .unsatisfied:
                            continuation.yield(RegionEvent(identifier: event.identifier, change: .exited, date: event.date))
                        default:
                            break
                        }
                    }
                } catch {
                    print("CLMonitor stopped: \(error)")
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
