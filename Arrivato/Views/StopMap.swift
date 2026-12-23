// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import MapKit
import SwiftUI

/// The map at the top of the stop editor. The circle keeps its size on screen
/// while the distance changes, and the city zooms underneath it.
struct StopMap: View {
    @Binding var coordinate: CLLocationCoordinate2D?
    @Binding var visibleRegion: MKCoordinateRegion?
    let kind: TransportKind
    let radius: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var camera: MapCameraPosition
    @State private var drops = 0
    /// Where the pin was last put by hand.
    @State private var placedByHand: PlaceKey?

    init(
        coordinate: Binding<CLLocationCoordinate2D?>, visibleRegion: Binding<MKCoordinateRegion?>,
        kind: TransportKind, radius: Double
    ) {
        _coordinate = coordinate
        _visibleRegion = visibleRegion
        self.kind = kind
        self.radius = radius
        // Opens on the stop, without first showing where the phone is.
        let region = coordinate.wrappedValue.map { Self.region(around: $0, radius: radius) }
        _camera = State(initialValue: region.map { .region($0) } ?? .userLocation(fallback: .automatic))
    }

    var body: some View {
        MapReader { proxy in
            Map(position: $camera) {
                UserAnnotation()
                if let coordinate {
                    MapCircle(center: coordinate, radius: radius)
                        .foregroundStyle(kind.tint.opacity(0.18))
                        .stroke(kind.tint, lineWidth: 2)
                    // The name is in the field below, not on the map.
                    Annotation("", coordinate: coordinate) {
                        StopPin(kind: kind, drops: drops)
                    }
                }
            }
            // Keeps the circle clear of the buttons above and the hint below.
            .safeAreaPadding(EdgeInsets(top: 56, leading: 0, bottom: 40, trailing: 0))
            .onMapCameraChange { visibleRegion = $0.region }
            .onTapGesture { point in
                guard let tapped = proxy.convert(point, from: .local) else { return }
                let isFirstPin = coordinate == nil
                placedByHand = PlaceKey(tapped)
                coordinate = tapped
                drops += 1
                // Do not leave the first pin on a view of a whole city or country.
                if isFirstPin, (visibleRegion?.span.latitudeDelta ?? 0) > 0.05 { showStop() }
            }
        }
        .overlay(alignment: .bottom) {
            Text(coordinate == nil ? "Tap the map to place the stop" : "Tap the map to move the pin")
                .font(.footnote)
                // Any larger and it would hide the pin it talks about.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: .capsule)
                .padding(.bottom, 10)
                .allowsHitTesting(false)
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: drops)
        .accessibilityLabel("Map of the stop")
        .onChange(of: radius) { old, new in
            // Follows the slider step by step: animating each small step would
            // fall behind the finger. A jump to another preset is animated.
            showStop(animated: max(old, new) > min(old, new) * 1.4)
        }
        .onChange(of: PlaceKey(coordinate)) { _, place in
            // A place found by search moves the map; a tap on it does not.
            if place != placedByHand { showStop() }
        }
    }

    /// Centres the map on the stop, zoomed so the whole alert circle is visible.
    private func showStop(animated: Bool = true) {
        guard let coordinate else { return }
        let region = Self.region(around: coordinate, radius: radius)
        withAnimation(animated && !reduceMotion ? .smooth(duration: 0.3) : nil) { camera = .region(region) }
    }

    /// A little more than the whole alert circle.
    private static func region(around center: CLLocationCoordinate2D, radius: Double) -> MKCoordinateRegion {
        MKCoordinateRegion(center: center, latitudinalMeters: radius * 2.3, longitudinalMeters: radius * 2.3)
    }
}

/// `CLLocationCoordinate2D` is not Equatable.
private struct PlaceKey: Equatable {
    var latitude: Double?
    var longitude: Double?

    init(_ coordinate: CLLocationCoordinate2D?) {
        latitude = coordinate?.latitude
        longitude = coordinate?.longitude
    }
}

/// The stop on the map. Falls into place whenever it is set down.
private struct StopPin: View {
    let kind: TransportKind
    let drops: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        KindBadge(kind: kind)
            .overlay { Circle().stroke(.background, lineWidth: 3) }
            .shadow(radius: 4, y: 2)
            .keyframeAnimator(initialValue: 0.0, trigger: reduceMotion ? 0 : drops) { pin, height in
                pin.offset(y: height)
            } keyframes: { _ in
                KeyframeTrack {
                    MoveKeyframe(-46)
                    SpringKeyframe(0, duration: 0.5, spring: .bouncy)
                }
            }
    }
}
