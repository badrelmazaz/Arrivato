// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import SwiftData
import SwiftUI

struct StopListView: View {
    @Environment(\.modelContext) private var context
    @Environment(StopMonitor.self) private var monitor
    @Environment(RideTracker.self) private var rides
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Stop.name) private var stops: [Stop]
    /// The offer to try the alert is made once, after the first stop is saved.
    @AppStorage("hasOfferedAlertDemo") private var hasOfferedDemo = false
    @State private var editing: Stop?
    @State private var isAdding = false
    @State private var stopCountBeforeAdding = 0
    @State private var isOfferingDemo = false
    @State private var demo: DemoTarget?

    var body: some View {
        NavigationStack {
            List {
                if let ride = rides.ride, !ride.isTest {
                    Section {
                        RideCard(ride: ride, onGotIt: rides.acknowledge, onSnooze: rides.snooze)
                    }
                }

                if monitor.authorization != .authorizedAlways {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Allow location \"Always\"")
                                .font(.headline)
                            Text(
                                "Arrivato can only warn you with the app closed if location access is set to Always. Your location never leaves this phone."
                            )
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            Button("Continue") { Task { await monitor.requestPermissions() } }
                                .buttonStyle(.borderedProminent)
                        }
                        .padding(.vertical, 4)
                    }
                }

                if !StopMonitor.canWatchStops {
                    Section {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("This device cannot watch stops")
                                    .font(.headline)
                                Text(
                                    "The iOS Simulator cannot notice arriving at a stop. Real alerts need an iPhone. You can still try the alert."
                                )
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                }

                Section {
                    ForEach(stops) { stop in
                        Button {
                            editing = stop
                        } label: {
                            StopRow(stop: stop)
                        }
                        .tint(.primary)
                        .swipeActions(edge: .leading) {
                            Button("Test alert", systemImage: "bell.badge") {
                                demo = DemoTarget(name: stop.name, kind: stop.kind)
                            }
                            .tint(.orange)
                            #if DEBUG
                                // Starts a real, location-tracked ride as if the
                                // geofence had just been entered. The simulator
                                // does not report geofence entries itself.
                                Button("Simulate arrival", systemImage: "location.viewfinder") {
                                    rides.start(for: stop)
                                }
                                .tint(.gray)
                            #endif
                        }
                        .contextMenu {
                            Button("Test alert", systemImage: "bell.badge") {
                                demo = DemoTarget(name: stop.name, kind: stop.kind)
                            }
                            #if DEBUG
                                Button("Simulate arrival", systemImage: "location.viewfinder") {
                                    rides.start(for: stop)
                                }
                            #endif
                        }
                    }
                    .onDelete(perform: delete)
                } footer: {
                    if stops.filter(\.isEnabled).count > StopMonitor.maxRegions {
                        Text(
                            "iOS can watch at most \(StopMonitor.maxRegions) stops at once. Only the first \(StopMonitor.maxRegions) enabled stops are active."
                        )
                    }
                }

                if !stops.isEmpty {
                    Section {
                        Button("Try the alert", systemImage: "bell.badge") { demo = DemoTarget() }
                    } footer: {
                        Text("See and hear what Arrivato does when your stop is near. No travel needed.")
                    }
                }
            }
            .overlay {
                if stops.isEmpty {
                    ContentUnavailableView {
                        Label("No stops yet", systemImage: "tram.fill")
                    } description: {
                        Text("Add the stop where you get off and Arrivato will remind you when you get close.")
                    } actions: {
                        Button("Try the alert", systemImage: "bell.badge") { demo = DemoTarget() }
                    }
                }
            }
            .navigationTitle("Arrivato")
            .toolbar {
                Button("Add stop", systemImage: "plus") {
                    stopCountBeforeAdding = stops.count
                    isAdding = true
                }
            }
            .sheet(isPresented: $isAdding, onDismiss: stopAdded) {
                AddStopView()
            }
            .sheet(item: $demo) { target in
                AlertDemoView(stopName: target.name, kind: target.kind)
            }
            .alert("Try the alert now?", isPresented: $isOfferingDemo) {
                Button("Try") {
                    if let stop = stops.first { demo = DemoTarget(name: stop.name, kind: stop.kind) }
                }
                Button("Not now", role: .cancel) {}
            } message: {
                Text("A short test shows what you will see and hear when your stop is near.")
            }
            .sheet(item: $editing, onDismiss: resync) { stop in
                NavigationStack {
                    StopEditorView(stop: stop, onDone: { editing = nil })
                }
            }
            .onChange(of: scenePhase) { _, phase in
                // The permission may have been changed in Settings meanwhile.
                if phase == .active { monitor.refreshAuthorization() }
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets { context.delete(stops[index]) }
        resync()
    }

    private func resync() {
        try? context.save()
        Task { await monitor.sync() }
    }

    private func stopAdded() {
        resync()
        if !hasOfferedDemo, stopCountBeforeAdding == 0, !stops.isEmpty {
            hasOfferedDemo = true
            isOfferingDemo = true
        }
    }
}

/// What "Try the alert" should show: a saved stop, or a sample.
private struct DemoTarget: Identifiable {
    let id = UUID()
    var name = AlertDemo.sampleStopName
    var kind = TransportKind.other
}

private struct StopRow: View {
    let stop: Stop

    var body: some View {
        HStack {
            Image(systemName: stop.kind.symbolName)
                .foregroundStyle(stop.isEnabled ? Color.accentColor : .secondary)
                .frame(width: 30)
                .accessibilityLabel(stop.kind.displayName)
            VStack(alignment: .leading) {
                Text(stop.name).font(.body)
                Text(summary).font(.caption).foregroundStyle(.secondary)
            }
            if !stop.isEnabled {
                Spacer()
                Image(systemName: "bell.slash")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Alerts off")
            }
        }
    }

    private var summary: String {
        let distance = "\(DistanceFormat.text(stop.radius)) before"
        guard stop.usesSchedule else { return "\(distance) · any time" }
        return "\(distance) · \(ScheduleFormat.time(stop.startMinute)) to \(ScheduleFormat.time(stop.endMinute))"
    }
}

enum DistanceFormat {
    /// "400 m", "1.5 km", or feet and miles, following the user's region settings.
    static func text(_ meters: Double) -> String {
        Measurement(value: meters, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road))
    }
}

enum ScheduleFormat {
    static func time(_ minutes: Int) -> String {
        let date = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }
}
