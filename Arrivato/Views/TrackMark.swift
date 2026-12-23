// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// The Arrivato mark as a picture of the ride. The letter A is the track
/// running to the horizon and the amber dot is the stop. Far away the rails
/// are thin and the dot is small; as the stop gets closer the dot comes down
/// the track, and at the stop the picture is exactly the logo.
struct TrackMark: View {
    /// 0 far away, 1 at the stop.
    var progress: Double
    /// Lets the sleepers run towards the viewer, as they do on a ride.
    var isMoving = false
    /// Sends rings out from the dot.
    var isCalling = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || !isMoving)) { context in
            TrackDrawing(
                progress: progress,
                sleepers: isMoving ? 1 : 0,
                phase: context.date.timeIntervalSinceReferenceDate.remainder(dividingBy: 1.1) / 1.1 + 0.5)
        }
        .aspectRatio(TrackDrawing.box.width / TrackDrawing.box.height, contentMode: .fit)
        .background { if isCalling { CallingRings(isStill: reduceMotion) } }
        .accessibilityHidden(true)
    }
}

/// The geometry of `assets/logo.svg`, on its 1024 grid, drawn at any progress.
private struct TrackDrawing: View, Animatable {
    /// The part of the grid the mark fills, stroke included.
    static let box = CGRect(x: 236, y: 220, width: 552, height: 604)
    static let apex = CGPoint(x: 512, y: 272)
    static let foot = CGPoint(x: 736, y: 772)
    /// Where the dot rests in the logo, and its size there.
    static let dot = CGPoint(x: 512, y: 664)
    static let dotRadius = 62.0
    static let railWidth = 104.0

    var progress: Double
    /// How visible the sleepers are.
    var sleepers: Double
    /// How far the sleepers have run since the last one passed, from 0 to 1.
    var phase: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(progress, sleepers) }
        set {
            progress = newValue.first
            sleepers = newValue.second
        }
    }

    var body: some View {
        Canvas { context, size in
            let scale = size.width / Self.box.width
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -Self.box.minX, y: -Self.box.minY)

            let near = min(max(progress, 0), 1)
            let width = 26 + (Self.railWidth - 26) * near
            drawSleepers(in: context, railWidth: width)

            var rails = Path()
            rails.move(to: CGPoint(x: 2 * Self.apex.x - Self.foot.x, y: Self.foot.y))
            rails.addLine(to: Self.apex)
            rails.addLine(to: Self.foot)
            context.stroke(rails, with: .color(.white), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))

            // `progress` may overshoot while a spring settles: the dot follows it.
            let radius = 12 + (Self.dotRadius - 12) * max(progress, 0)
            let y = 352 + (Self.dot.y - 352) * progress
            context.fill(
                Path(ellipseIn: CGRect(x: Self.dot.x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)),
                with: .color(Color(.stopAmber)))
        }
    }

    private func drawSleepers(in context: GraphicsContext, railWidth: Double) {
        guard sleepers > 0 else { return }
        let slope = (Self.foot.x - Self.apex.x) / (Self.foot.y - Self.apex.y)
        let count = 6
        for index in 0..<count {
            // Squared, so they bunch up at the horizon and spread out nearby.
            let along = (Double(index) + phase) / Double(count)
            let y = Self.apex.y + (Self.foot.y - Self.apex.y) * along * along
            let half = (y - Self.apex.y) * slope
            guard half > railWidth / 2 else { continue }
            var sleeper = Path()
            sleeper.move(to: CGPoint(x: Self.apex.x - half, y: y))
            sleeper.addLine(to: CGPoint(x: Self.apex.x + half, y: y))
            // Fades in at the horizon and out at the viewer's feet.
            let fade = min(along * 3, (1 - along) * 5, 1)
            context.stroke(
                sleeper, with: .color(.white.opacity(0.22 * fade * sleepers)), style: StrokeStyle(lineWidth: 4 + 18 * along))
        }
    }
}

/// Rings running out from the dot, like a sound. One still ring with Reduce Motion.
private struct CallingRings: View {
    let isStill: Bool

    var body: some View {
        GeometryReader { proxy in
            let scale = proxy.size.width / TrackDrawing.box.width
            let center = CGPoint(
                x: (TrackDrawing.dot.x - TrackDrawing.box.minX) * scale,
                y: (TrackDrawing.dot.y - TrackDrawing.box.minY) * scale)
            TimelineView(.animation(paused: isStill)) { context in
                ForEach(0..<3) { index in
                    let time = context.date.timeIntervalSinceReferenceDate / 3 + Double(index) / 3
                    let along = isStill ? Double(index + 1) / 4 : time - time.rounded(.down)
                    Circle()
                        .stroke(Color(.stopAmber), lineWidth: 3)
                        .frame(width: 124 * scale, height: 124 * scale)
                        .scaleEffect(1 + 6 * along)
                        .opacity(0.7 * (1 - along))
                        .position(center)
                }
            }
        }
    }
}
