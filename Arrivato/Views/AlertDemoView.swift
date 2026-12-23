// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI
import UIKit

/// "Try the alert": explains the two steps, then plays them on a timer with
/// the real notifications, tone and haptics. Also shows whether the phone is
/// set up so that the alert can get through on a real ride.
struct AlertDemoView: View {
    var stopName = AlertDemo.sampleStopName
    var kind = TransportKind.other

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(RideTracker.self) private var rides
    @Environment(StopMonitor.self) private var monitor

    @State private var readiness = AlertReadiness()
    /// A test was started from this screen.
    @State private var hasRun = false
    /// The test as last seen: it stays on screen while the dot lands.
    @State private var landing: RideTracker.Ride?

    private var demo: RideTracker.Ride? { rides.ride.flatMap { $0.isTest ? $0 : nil } }
    private var isRealRideActive: Bool { rides.ride?.isTest == false }

    var body: some View {
        ZStack {
            if let ride = demo ?? landing {
                RideScene(
                    ride: ride, hasArrived: demo == nil,
                    closeTitle: "Cancel", closeSymbol: "xmark",
                    onGotIt: { gotIt(ride) }, onSnooze: rides.snooze, onClose: { dismiss() }
                )
                .transition(.opacity)
            } else {
                NavigationStack {
                    List {
                        if hasRun { finished } else { intro }
                    }
                    .navigationTitle("Try the alert")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") { dismiss() }
                        }
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(.smooth, value: demo == nil && landing == nil)
        .alertsOnTop()
        .task { await refresh() }
        .task(id: landing) {
            guard landing != nil else { return }
            try? await Task.sleep(for: .seconds(2.4))
            if !Task.isCancelled { landing = nil }
        }
        .onChange(of: scenePhase) { _, phase in
            // The user may be coming back from Settings.
            if phase == .active { Task { await refresh() } }
        }
        .onChange(of: monitor.authorization) { Task { await refresh() } }
        .onChange(of: demo?.phase) { _, phase in announce(phase) }
        // Closing the screen cancels a running test and its notifications.
        .onDisappear { if demo != nil { rides.acknowledge() } }
    }

    // MARK: Before

    @ViewBuilder private var intro: some View {
        Section {
            Text("Near your stop you get two alerts:")
            Label("A heads-up when your stop is coming up.", systemImage: "bell")
            Label(
                "“Get off now”, a loud alert that repeats until you tap Got it.",
                systemImage: "bell.and.waves.left.and.right.fill")
        } footer: {
            Text(
                "The test waits \(Int(AlertDemo.countdown)) seconds, sends the heads-up, and \(Int(AlertDemo.urgentGap)) seconds later “Get off now”, which repeats \(AlertDemo.repeats) times."
            )
        }

        Section {
            Label(
                "Lock your phone or go to the Home Screen right after you start, to see it as you would on a ride.",
                systemImage: "lock.iphone"
            )
            .font(.headline)
            Button(action: start) {
                Text("Start the test")
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isRealRideActive)
        } footer: {
            if isRealRideActive { Text("A ride is in progress. Try again when it is over.") }
        }

        Section {
            ForEach(readiness.rows) { row in ReadinessRow(row: row, open: open) }
        } header: {
            Text("Is this phone ready?")
        } footer: {
            Text(
                "The silent switch mutes the alert sound. Vibration and Apple Watch still work. Arrivato cannot see how the switch is set.")
        }
    }

    // MARK: After

    @ViewBuilder private var finished: some View {
        Section {
            Label("That’s what you’ll get near your stop.", systemImage: "checkmark.circle.fill")
                .font(.headline)
            Button("Run again", systemImage: "arrow.clockwise", action: start)
                .disabled(isRealRideActive)
            Button("Done") { dismiss() }
                .bold()
        }
        if !readiness.warnings.isEmpty {
            Section("Worth fixing before your ride") {
                ForEach(readiness.warnings) { row in ReadinessRow(row: row, open: open) }
            }
        }
    }

    // MARK: Actions

    private func gotIt(_ ride: RideTracker.Ride) {
        // As on a ride: the landing is for "get off now", not for giving up early.
        if ride.phase == .urgent { landing = ride }
        rides.acknowledge()
    }

    private func start() {
        landing = nil
        Task {
            _ = await Notifier.requestAuthorization()
            await refresh()
            hasRun = true
            let name = stopName.trimmingCharacters(in: .whitespaces)
            rides.startDemo(name: name.isEmpty ? AlertDemo.sampleStopName : name, kind: kind)
        }
    }

    private func refresh() async {
        readiness = await AlertReadiness.current(monitor: monitor)
    }

    private func open(_ fix: AlertReadiness.Fix) {
        if let url = fix.url { openURL(url) }
    }

    /// Tells VoiceOver users when the test moves on.
    private func announce(_ phase: RideTracker.Ride.Phase?) {
        let text: String
        switch phase {
        case .countdown: return
        case .comingUp: text = "Heads-up sent"
        case .urgent: text = "Get off now"
        case .snoozed: text = "Snoozed for one minute"
        case nil:
            guard hasRun else { return }
            text = "Test finished"
        }
        AccessibilityNotification.Announcement(text).post()
    }
}

extension AlertReadiness.Fix {
    /// The page of the Settings app to open, if there is one.
    @MainActor var url: URL? {
        switch self {
        case .none: nil
        case .notificationSettings: URL(string: UIApplication.openNotificationSettingsURLString)
        case .appSettings: URL(string: UIApplication.openSettingsURLString)
        }
    }
}

private struct ReadinessRow: View {
    let row: AlertReadiness.Row
    let open: (AlertReadiness.Fix) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // The Settings button moves under the text when the text is very large.
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout =
            isStacked
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        layout {
            Image(systemName: row.isOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(row.isOK ? Color(.statusOK) : Color(.statusWarning))
                .accessibilityLabel(row.isOK ? "OK" : "Warning")
            VStack(alignment: .leading) {
                Text(row.title)
                if let detail = row.detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if row.fix != .none {
                Button("Settings") { open(row.fix) }
                    .buttonStyle(.bordered)
            }
        }
        // One stop for VoiceOver: the state, why it matters, and the way to fix it.
        .accessibilityElement(children: .combine)
    }
}
