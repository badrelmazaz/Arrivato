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

    private var demo: RideTracker.Ride? { rides.ride.flatMap { $0.isTest ? $0 : nil } }
    private var isRealRideActive: Bool { rides.ride?.isTest == false }

    var body: some View {
        NavigationStack {
            List {
                if let demo {
                    running(demo)
                } else if hasRun {
                    finished
                } else {
                    intro
                }
            }
            .navigationTitle("Try the alert")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(demo == nil ? "Close" : "Cancel") { dismiss() }
                }
            }
            .task { await refresh() }
            .onChange(of: scenePhase) { _, phase in
                // The user may be coming back from Settings.
                if phase == .active { Task { await refresh() } }
            }
            .onChange(of: monitor.authorization) { Task { await refresh() } }
            .onChange(of: demo?.phase) { _, phase in announce(phase) }
            // Closing the screen cancels a running test and its notifications.
            .onDisappear { if demo != nil { rides.acknowledge() } }
        }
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

    // MARK: During

    @ViewBuilder private func running(_ demo: RideTracker.Ride) -> some View {
        Section {
            StepsView(current: step(for: demo.phase))
        }
        Section {
            if case .countdown(let until) = demo.phase {
                CountdownRing(until: until, total: AlertDemo.countdown)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                Label("Lock your phone or go to the Home Screen now.", systemImage: "lock.iphone")
                    .font(.headline)
            } else {
                RideCard(ride: demo, onGotIt: rides.acknowledge, onSnooze: rides.snooze)
            }
        } footer: {
            if demo.phase == .comingUp {
                Text("That was the heads-up. “Get off now” follows in about \(Int(AlertDemo.urgentGap)) seconds.")
            }
        }
    }

    // MARK: After

    @ViewBuilder private var finished: some View {
        Section {
            StepsView(current: 3)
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

    private func start() {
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
        let address: String
        switch fix {
        case .none: return
        case .notificationSettings: address = UIApplication.openNotificationSettingsURLString
        case .appSettings: address = UIApplication.openSettingsURLString
        }
        if let url = URL(string: address) { openURL(url) }
    }

    private func step(for phase: RideTracker.Ride.Phase) -> Int {
        switch phase {
        case .countdown: 0
        case .comingUp: 1
        case .urgent, .snoozed: 2
        }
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

/// Heads-up, Get off now, Done: which steps of the test have happened.
private struct StepsView: View {
    /// 0 before the heads-up, 1 after it, 2 during "get off now", 3 when done.
    let current: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let titles: [LocalizedStringResource] = ["Heads-up", "Get off now", "Done"]

    var body: some View {
        // Side by side, or one under the other when the text is very large.
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(alignment: .top))
        layout {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                let reached = current > index
                let step = isStacked ? AnyLayout(HStackLayout(alignment: .firstTextBaseline)) : AnyLayout(VStackLayout())
                step {
                    Image(systemName: reached ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(reached ? Color(.statusOK) : Color.secondary)
                    Text(title)
                        .font(isStacked ? .body : .footnote)
                        .multilineTextAlignment(isStacked ? .leading : .center)
                        .foregroundStyle(reached ? .primary : .secondary)
                }
                .frame(maxWidth: .infinity, alignment: isStacked ? .leading : .center)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(title))
                .accessibilityValue(reached ? "Done" : "Not yet")
            }
        }
    }
}

private struct CountdownRing: View {
    let until: Date
    let total: TimeInterval

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Grows with the number inside it.
    @ScaledMetric(relativeTo: .largeTitle) private var diameter = 150.0

    var body: some View {
        // At the largest text sizes the caption no longer fits inside the ring.
        let captionIsOutside = dynamicTypeSize.isAccessibilitySize
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            let left = max(0, until.timeIntervalSince(context.date))
            let seconds = Int(left.rounded(.up))
            VStack {
                if captionIsOutside {
                    Text("Heads-up in")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                ZStack {
                    Circle().stroke(.fill.secondary, lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: left / total)
                        .stroke(.tint, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        if !captionIsOutside {
                            Text("Heads-up in")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Text("\(seconds)")
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            .monospacedDigit()
                    }
                }
                .frame(width: diameter, height: diameter)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Heads-up in")
            .accessibilityValue("\(seconds) seconds")
            .accessibilityAddTraits(.updatesFrequently)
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
