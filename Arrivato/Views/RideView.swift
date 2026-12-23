// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// A ride over the whole screen: the stop coming down the track, how far it
/// still is, and one large button. Used for real rides and for the test.
struct RideScene: View {
    let ride: RideTracker.Ride
    /// "Got it" was tapped: the dot has landed and the ride is over.
    let hasArrived: Bool
    let closeTitle: LocalizedStringResource
    let closeSymbol: String
    let onGotIt: () -> Void
    let onSnooze: () -> Void
    let onClose: () -> Void
    /// Ends a ride before "get off now".
    var onEnd: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress = 0.0
    @State private var pulse = 0
    @State private var isConfirmingEnd = false

    private var isAlerting: Bool { ride.phase == .urgent && !hasArrived }

    private var mood: SceneMood {
        hasArrived ? .calm : ride.mood
    }

    private var isMoving: Bool {
        switch ride.phase {
        case .countdown, .comingUp: !hasArrived
        case .urgent, .snoozed: false
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            closeButton
            // The picture gives way first; the words scroll only when even a
            // small picture leaves too little room for them.
            ViewThatFits(in: .vertical) {
                content(markHeight: 340)
                content(markHeight: 240)
                content(markHeight: 130)
                ScrollView { content(markHeight: 130) }
            }
            // Outside the scrolling part: "Got it" is always on screen.
            answers
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
        .background { SceneBackground(mood: mood) }
        .animation(.smooth(duration: 0.4), value: mood)
        .sensoryFeedback(.warning, trigger: pulse)
        .sensoryFeedback(.success, trigger: hasArrived) { _, arrived in arrived }
        .task(id: isAlerting) {
            guard isAlerting else { return }
            while !Task.isCancelled {
                pulse += 1
                try? await Task.sleep(for: .seconds(1.5))
            }
        }
        .onChange(of: target, initial: true) { _, target in follow(target) }
        .onChange(of: hasArrived) { _, arrived in if arrived { land() } }
        // The question is out of date once it is time to get off.
        .onChange(of: ride.phase) { isConfirmingEnd = false }
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Label(closeTitle, systemImage: closeSymbol)
                .labelStyle(.iconOnly)
                .font(.system(size: 17, weight: .bold))
                .frame(width: 44, height: 44)
                .background(.white.opacity(0.15), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer()
        .frame(maxWidth: .infinity, alignment: .trailing)
        .opacity(hasArrived ? 0 : 1)
        .accessibilityHidden(hasArrived)
    }

    private func content(markHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)
            TrackMark(progress: progress, isMoving: isMoving, isCalling: isAlerting)
                .frame(height: markHeight)
            Spacer(minLength: 24)
            RideWords(ride: ride, hasArrived: hasArrived)
            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity)
    }

    private var answers: some View {
        VStack(spacing: 4) {
            if ride.phase == .comingUp {
                // Not "Got it": that ends the ride, and the alert still has to come.
                Button("Keep dozing", action: onClose)
                    .buttonStyle(SceneButtonStyle(mood: mood))
                Button("End this ride") { isConfirmingEnd = true }
                    .buttonStyle(SceneSecondaryButtonStyle())
                    .confirmationDialog("End this ride?", isPresented: $isConfirmingEnd, titleVisibility: .visible) {
                        Button("End this ride", role: .destructive, action: onEnd)
                    } message: {
                        Text("You will not be told to get off at \(ride.name).")
                    }
            } else {
                Button("Got it", action: onGotIt)
                    .buttonStyle(SceneButtonStyle(mood: mood))
                Button("Snooze 1 min", action: onSnooze)
                    .buttonStyle(SceneSecondaryButtonStyle())
                    // Keeps its place, so "Got it" does not jump when the alert starts.
                    .opacity(isAlerting ? 1 : 0)
                    .disabled(!isAlerting)
                    .accessibilityHidden(!isAlerting)
            }
        }
        .padding(.top, 8)
        .opacity(hasAnswers ? 1 : 0)
        .disabled(!hasAnswers)
        .accessibilityHidden(!hasAnswers)
    }

    /// The test has nothing to answer until "get off now".
    private var hasAnswers: Bool {
        if hasArrived { return false }
        return switch ride.phase {
        case .countdown: false
        case .comingUp: !ride.isTest
        case .urgent, .snoozed: true
        }
    }

    // MARK: The dot

    /// Where the dot is heading. The test has no distance: there it runs on time.
    private var target: Double {
        ride.progress ?? (ride.isTest ? 0.9 : 0.05)
    }

    private func follow(_ target: Double) {
        if reduceMotion {
            progress = target
        } else if ride.isTest, ride.phase == .comingUp {
            withAnimation(.linear(duration: AlertDemo.urgentGap)) { progress = target }
        } else if ride.phase == .urgent {
            withAnimation(.bouncy(duration: 0.7, extraBounce: 0.1)) { progress = target }
        } else {
            withAnimation(.smooth(duration: 1.2)) { progress = target }
        }
    }

    /// A last hop as the dot settles into the letter.
    private func land() {
        guard !reduceMotion else {
            progress = 1
            return
        }
        withAnimation(.easeOut(duration: 0.18)) {
            progress = 0.9
        } completion: {
            withAnimation(.bouncy(duration: 0.6, extraBounce: 0.25)) { progress = 1 }
        }
    }
}

/// What the ride has to say: one large word or number, and a line around it.
private struct RideWords: View {
    let ride: RideTracker.Ride
    let hasArrived: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var bigSize = 60.0

    var body: some View {
        VStack(spacing: 6) {
            Label(ride.name, systemImage: ride.kind.symbolName)
                .font(.title3.bold())
                .multilineTextAlignment(.center)
            headline
                .font(.system(size: min(bigSize, 96), weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(0.5)
            Text(detail)
                .font(.body)
                .multilineTextAlignment(.center)
                // Two lines are kept free, so the picture stays put as the words change.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 10 : 2, reservesSpace: !dynamicTypeSize.isAccessibilitySize)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder private var headline: some View {
        if hasArrived {
            Text("Arrivato!").transition(.blurReplace)
        } else {
            switch ride.phase {
            case .countdown(let until):
                TimelineView(.periodic(from: until.addingTimeInterval(-AlertDemo.countdown), by: 1)) { context in
                    let seconds = max(0, Int(until.timeIntervalSince(context.date).rounded()))
                    Text(seconds, format: .number)
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.snappy, value: seconds)
                }
            case .comingUp:
                if let distance = ride.distance {
                    Text(DistanceFormat.text(distance))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.snappy, value: DistanceFormat.text(distance))
                } else {
                    Text("Coming up").transition(.blurReplace)
                }
            case .urgent: Text("Get off now").transition(.blurReplace)
            case .snoozed: Text("Snoozed").transition(.blurReplace)
            }
        }
    }

    private var detail: LocalizedStringResource {
        if hasArrived { return "Mind the gap." }
        switch ride.phase {
        case .countdown: return "seconds to the heads-up. Lock your phone now, to see it as you would on a ride."
        case .comingUp:
            if ride.isTest { return "That was the heads-up. “Get off now” follows in a few seconds." }
            return ride.distance == nil ? "Looking for your position…" : "to go. Your stop is coming up."
        case .urgent:
            if ride.isTest { return "This is a test of the alert." }
            guard let distance = ride.distance else { return "This is your stop." }
            return "About \(DistanceFormat.text(distance)) to go"
        case .snoozed: return "The alert comes back in a minute."
        }
    }
}

/// A real ride, from the heads-up until the user gets off. Closes by itself
/// when the ride ends.
struct RideScreen: View {
    @Environment(RideTracker.self) private var rides
    @Environment(\.dismiss) private var dismiss
    /// The ride as last seen: it is still on screen while the dot lands.
    @State private var shown: RideTracker.Ride?
    @State private var hasArrived = false

    var body: some View {
        ZStack {
            if let shown {
                RideScene(
                    ride: shown, hasArrived: hasArrived,
                    closeTitle: "Show my stops", closeSymbol: "chevron.down",
                    onGotIt: gotIt, onSnooze: rides.snooze, onClose: { dismiss() },
                    onEnd: rides.acknowledge)
            } else {
                SceneBackground(mood: .calm)
            }
        }
        // White status bar text.
        .preferredColorScheme(.dark)
        .onChange(of: rides.ride, initial: true) { _, ride in
            if let ride, !ride.isTest {
                shown = ride
                hasArrived = false
            } else if !hasArrived {
                dismiss()
            }
        }
        .task(id: hasArrived) {
            guard hasArrived else { return }
            AccessibilityNotification.Announcement(String(localized: "Arrivato! Mind the gap.")).post()
            try? await Task.sleep(for: .seconds(2.4))
            if !Task.isCancelled { dismiss() }
        }
    }

    private func gotIt() {
        // While snoozed the button only ends the ride: there is nothing left to land.
        hasArrived = shown?.phase == .urgent
        rides.acknowledge()
    }
}

extension View {
    /// Puts "Get off now" on top of this screen, whatever the user is doing in
    /// it: an alert must never wait behind a form. The form is kept underneath.
    /// - Parameter isCovered: another screen is open on top of this one and
    ///   shows the alert itself.
    func alertsOnTop(isCovered: Bool = false) -> some View {
        modifier(AlertOnTop(isCovered: isCovered))
    }
}

private struct AlertOnTop: ViewModifier {
    let isCovered: Bool

    @Environment(RideTracker.self) private var rides
    @State private var isOpen = false

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: $isOpen) { RideScreen() }
            .onChange(of: rides.isCalling && !isCovered, initial: true) { _, mustShow in
                if mustShow { isOpen = true }
            }
    }
}

extension RideTracker {
    /// A real ride has reached "get off now".
    var isCalling: Bool { ride?.phase == .urgent && ride?.isTest == false }
}

/// The ride on the stop list, for someone who closed the full screen.
struct RideCard: View {
    let ride: RideTracker.Ride
    let onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var title: LocalizedStringKey {
        switch ride.phase {
        case .countdown, .comingUp: "On your way"
        case .urgent: "Get off now"
        case .snoozed: "Snoozed"
        }
    }

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 16))
        Button(action: onOpen) {
            layout {
                // Never the thinnest rails: at this size they would be hairlines.
                TrackMark(progress: 0.4 + 0.6 * (ride.progress ?? 0))
                    .animation(.smooth, value: ride.progress)
                    .frame(height: 52)
                VStack(alignment: .leading) {
                    Text(title)
                        .font(.subheadline)
                    Text(ride.name)
                        .font(.title3.bold())
                    if let distance = ride.distance {
                        Text("About \(DistanceFormat.text(distance)) to go")
                            .font(.subheadline)
                            .contentTransition(.numericText(countsDown: true))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(.white)
            .padding()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the ride")
    }
}

extension RideTracker.Ride {
    /// The light the ride is shown in.
    var mood: SceneMood {
        switch phase {
        case .countdown, .comingUp: .calm
        case .urgent: .urgent
        case .snoozed: .asleep
        }
    }
}
