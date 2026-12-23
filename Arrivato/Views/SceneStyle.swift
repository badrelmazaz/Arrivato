// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// The full-screen colour fields: the welcome, a ride, and the alert test.
/// They look the same in light and dark mode, so text on them is always white.
enum SceneMood: Equatable {
    /// The teal of the app icon.
    case calm
    case urgent
    /// Snoozed: the lights are down for a minute.
    case asleep

    var colors: [Color] {
        switch self {
        case .calm: [Color(.sceneCalmTop), Color(.sceneCalmBottom)]
        case .urgent: [Color(.sceneUrgentTop), Color(.sceneUrgentBottom)]
        case .asleep: [Color(.sceneAsleepTop), Color(.sceneAsleepBottom)]
        }
    }

    /// For text on a white button.
    var ink: Color { colors[1] }
}

struct SceneBackground: View {
    let mood: SceneMood

    var body: some View {
        LinearGradient(colors: mood.colors, startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

/// The one thing to do on a colour field: a large white capsule that gives
/// under the finger.
struct SceneButtonStyle: ButtonStyle {
    let mood: SceneMood

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.bold())
            .multilineTextAlignment(.center)
            .foregroundStyle(mood.ink)
            .frame(maxWidth: .infinity, minHeight: 60)
            .padding(.horizontal)
            .background(.white, in: .capsule)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

/// The quieter choice under it.
struct SceneSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.bold())
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal)
            .contentShape(.capsule)
            .background(.white.opacity(configuration.isPressed ? 0.12 : 0), in: .capsule)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

extension View {
    /// Marks the view another screen grows out of, from iOS 18.
    @ViewBuilder
    func zoomSource(id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18, *) {
            matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    /// Makes a presented screen grow out of its source, from iOS 18. Before
    /// that it slides up as usual.
    @ViewBuilder
    func zooms(from id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18, *) {
            navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }
}
