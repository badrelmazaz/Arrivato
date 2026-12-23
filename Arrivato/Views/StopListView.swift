// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import SwiftData
import SwiftUI

struct StopListView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(StopMonitor.self) private var monitor
    @Environment(RideTracker.self) private var rides
    @Query(sort: \Stop.name) private var stops: [Stop]
    /// The offer to try the alert is made once, after the first stop is saved.
    @AppStorage("hasOfferedAlertDemo") private var hasOfferedDemo = false
    @State private var editing: Stop?
    @State private var isAdding = false
    @State private var stopCountBeforeAdding = 0
    @State private var isOfferingDemo = false
    @State private var demo: DemoTarget?
    @State private var isRideOpen = false
    /// Nil until the settings have been read.
    @State private var readiness: AlertReadiness?
    @Namespace private var zoom

    var body: some View {
        NavigationStack {
            ZStack {
                if stops.isEmpty, ride == nil {
                    EmptyStopsView(onAdd: addStop, onTryAlert: tryAlert)
                        .transition(.opacity)
                } else {
                    list
                        .navigationTitle("Arrivato")
                        .toolbar { StopListToolbar(onAdd: addStop, onTryAlert: tryAlert, zoom: zoom) }
                        .transition(.opacity)
                }
            }
            .animation(.smooth, value: stops.isEmpty)
        }
        .sheet(isPresented: $isAdding, onDismiss: stopAdded) {
            AddStopView()
                .zooms(from: ZoomSource.add, in: zoom)
        }
        .sheet(item: $demo, onDismiss: refresh) { target in
            AlertDemoView(stopName: target.name, kind: target.kind)
        }
        .sheet(item: $editing, onDismiss: resync) { stop in
            NavigationStack {
                StopEditorView(stop: stop, onDone: { editing = nil })
            }
            .zooms(from: ZoomSource.stop(stop.id), in: zoom)
        }
        .fullScreenCover(isPresented: $isRideOpen) {
            RideScreen()
                .zooms(from: ZoomSource.ride, in: zoom)
        }
        .alert("Try the alert now?", isPresented: $isOfferingDemo) {
            Button("Try") {
                if let stop = stops.first { demo = DemoTarget(name: stop.name, kind: stop.kind) }
            }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("A short test shows what you will see and hear when your stop is near.")
        }
        // A ride opens by itself, and again when it is time to get off.
        .onChange(of: ride?.stopID, initial: true) { _, stopID in
            guard stopID != nil else { return }
            // The offer of a test must not hold back a real ride.
            isOfferingDemo = false
            if !isCovered { isRideOpen = true }
        }
        .onChange(of: rides.isCalling && !isCovered) { _, mustShow in
            guard mustShow else { return }
            isOfferingDemo = false
            isRideOpen = true
        }
        .onChange(of: scenePhase) { _, phase in
            // The permissions may have been changed in Settings meanwhile.
            guard phase == .active else { return }
            monitor.refreshAuthorization()
            refresh()
        }
        .onChange(of: monitor.authorization, refresh)
        .onChange(of: monitor.notificationsUndecided, refresh)
        .task { refresh() }
    }

    private var list: some View {
        List {
            if let ride {
                Section {
                    RideCard(ride: ride, onOpen: { isRideOpen = true })
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(
                            SceneBackground(mood: ride.phase == .urgent ? .urgent : .calm)
                                .zoomSource(id: ZoomSource.ride, in: zoom))
                }
            }

            if let permissionCard {
                Section {
                    PermissionCardRow(card: permissionCard, onContinue: requestPermissions)
                }
            } else if let readiness, !readiness.notificationsUndecided, !stops.isEmpty {
                Section {
                    // Read again every minute: the usual times of a stop begin and end.
                    TimelineView(.everyMinute) { context in
                        WatchStatusRow(
                            status: WatchStatus(
                                stops: stops, maxStops: StopMonitor.maxRegions, readiness: readiness, at: context.date),
                            onFix: { fix in if let url = fix.url { openURL(url) } })
                    }
                }
            }

            Section {
                ForEach(stops) { stop in
                    StopRow(stop: stop, onEdit: { editing = stop }, onSwitched: resync)
                        .zoomSource(id: ZoomSource.stop(stop.id), in: zoom)
                        .swipeActions(edge: .leading) {
                            Button("Test alert", systemImage: "bell.badge") { test(stop) }
                                .tint(.accentColor)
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
                            Button("Test alert", systemImage: "bell.badge") { test(stop) }
                            #if DEBUG
                                Button("Simulate arrival", systemImage: "location.viewfinder") {
                                    rides.start(for: stop)
                                }
                            #endif
                        }
                }
                .onDelete(perform: delete)
            } footer: {
                if stops.count(where: \.isEnabled) > StopMonitor.maxRegions {
                    Text(
                        "iOS can watch at most \(StopMonitor.maxRegions) stops at once. Only the first \(StopMonitor.maxRegions) enabled stops are active."
                    )
                }
            }
        }
        .animation(.smooth, value: stops.map(\.id))
        .animation(.smooth, value: permissionCard)
    }

    /// The real ride in progress. The alert test has its own screen.
    private var ride: RideTracker.Ride? {
        rides.ride.flatMap { $0.isTest ? nil : $0 }
    }

    /// A sheet is open. It shows the alert itself, see `alertsOnTop`.
    private var isCovered: Bool { isAdding || editing != nil || demo != nil }

    /// The permission still to ask for, if any: location first, then notifications.
    private var permissionCard: PermissionCard? {
        PermissionCard.needed(location: monitor.authorization, notificationsUndecided: monitor.notificationsUndecided)
    }

    private func addStop() {
        stopCountBeforeAdding = stops.count
        isAdding = true
    }

    private func tryAlert() {
        demo = DemoTarget()
    }

    private func test(_ stop: Stop) {
        demo = DemoTarget(name: stop.name, kind: stop.kind)
    }

    private func requestPermissions() {
        Task { await monitor.requestPermissions() }
    }

    private func refresh() {
        Task {
            let current = await AlertReadiness.current(monitor: monitor)
            // In place at once when the app opens; later changes are animated.
            withAnimation(readiness == nil ? nil : .smooth) { readiness = current }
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
        if !hasOfferedDemo, stopCountBeforeAdding == 0, !stops.isEmpty, ride == nil {
            hasOfferedDemo = true
            isOfferingDemo = true
        }
    }
}

/// What a screen presented by the stop list grows out of.
private enum ZoomSource: Hashable {
    case add, ride
    case stop(UUID)
}

/// The two things to do from the list, at the bottom, in reach of the thumb of
/// a hand that is also holding on.
private struct StopListToolbar: ToolbarContent {
    let onAdd: () -> Void
    let onTryAlert: () -> Void
    let zoom: Namespace.ID

    var body: some ToolbarContent {
        if #available(iOS 26, *) {
            ToolbarItem(placement: .bottomBar) { Button("Try the alert", action: onTryAlert) }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) {
                Button("Add stop", systemImage: "plus", action: onAdd)
                    .buttonStyle(.glassProminent)
            }
            .matchedTransitionSource(id: ZoomSource.add, in: zoom)
        } else {
            ToolbarItemGroup(placement: .bottomBar) {
                Button("Try the alert", action: onTryAlert)
                Spacer()
                Button("Add stop", systemImage: "plus", action: onAdd)
            }
        }
    }
}

/// Asks for the permission an alert cannot do without.
private struct PermissionCardRow: View {
    let card: PermissionCard
    let onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading) {
            switch card {
            case .location:
                NoticeRow(
                    title: "Allow location \"Always\"",
                    message:
                        "Arrivato can only warn you with the app closed if location access is set to Always. Your location never leaves this phone.",
                    systemImage: "location.fill"
                )
            case .notifications:
                NoticeRow(
                    title: "Allow notifications",
                    message:
                        "The alert reaches you as a notification. Without it Arrivato has no way to tell you that your stop is near.",
                    systemImage: "bell.badge.fill"
                )
            }
            Button("Continue", action: onContinue)
                .buttonStyle(.borderedProminent)
        }
    }
}

/// What "Try the alert" should show: a saved stop, or a sample.
private struct DemoTarget: Identifiable {
    let id = UUID()
    var name = AlertDemo.sampleStopName
    var kind = TransportKind.other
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
