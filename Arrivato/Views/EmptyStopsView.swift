// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// The first thing anyone sees: the ride in one picture, and how to begin.
/// The dot comes down the track once and settles into the logo. Tapping the
/// picture plays it again.
struct EmptyStopsView: View {
    let onAdd: () -> Void
    let onTryAlert: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress = 0.0
    @State private var isMoving = false
    @State private var landings = 0

    var body: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .vertical) {
                content(markHeight: 260)
                content(markHeight: 130)
                ScrollView { content(markHeight: 130) }
            }
            // Outside the scrolling part: always on screen, however large the text.
            VStack(spacing: 4) {
                Button("Add stop", action: onAdd)
                    .buttonStyle(SceneButtonStyle(mood: .calm))
                Button("Try the alert", action: onTryAlert)
                    .buttonStyle(SceneSecondaryButtonStyle())
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
        .background { SceneBackground(mood: .calm) }
        .sensoryFeedback(.impact(weight: .medium), trigger: landings)
        .task { await ride() }
    }

    private func content(markHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)
            TrackMark(progress: progress, isMoving: isMoving)
                .frame(height: markHeight)
                .contentShape(.rect)
                // Only a flourish, and hidden from VoiceOver like the picture.
                .onTapGesture { Task { await ride() } }
            Spacer(minLength: 32)
            VStack(spacing: 12) {
                Text("Doze off.\nGet off on time.")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text("Add the stop where you get off and Arrivato will remind you when you get close.")
                    .font(.body)
            }
            .multilineTextAlignment(.center)
            Spacer(minLength: 24)
        }
        .frame(maxWidth: .infinity)
    }

    private func ride() async {
        guard !isMoving else { return }
        guard !reduceMotion else {
            progress = 1
            return
        }
        progress = 0
        isMoving = true
        try? await Task.sleep(for: .seconds(0.3))
        withAnimation(.easeIn(duration: 2)) { progress = 0.92 }
        try? await Task.sleep(for: .seconds(2))
        withAnimation(.smooth(duration: 0.4)) { isMoving = false }
        withAnimation(.bouncy(duration: 0.6, extraBounce: 0.2)) { progress = 1 }
        landings += 1
    }
}
