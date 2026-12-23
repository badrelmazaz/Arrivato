// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import Foundation
import Testing
import UIKit
import UserNotifications

@testable import Arrivato

/// A whole ride, from entering the stop's circle to its end, with positions
/// and time fed by hand.
@MainActor
struct RideTrackerTests {
    private let world = RideWorld()
    private let stop = TestStops.tram()

    private var rides: RideTracker { world.rides }
    private var center: FakeNotifications { world.notifications }
    private func alertID(_ index: Int) -> String { Notifier.alertID(stop.id, index) }
    private var headsUpID: String { Notifier.headsUpID(stop.id) }

    // MARK: Starting

    @Test("Entering a stop's circle posts the heads-up and starts tracking")
    func start() throws {
        rides.start(for: stop)

        let ride = try #require(rides.ride)
        #expect(ride.stopID == stop.id)
        #expect(ride.name == "Krucza")
        #expect(ride.kind == .tram)
        #expect(!ride.isTest)
        #expect(ride.phase == .comingUp)
        #expect(world.location.isRunning)
        #expect(center.deliveredIDs == [headsUpID])
    }

    @Test("'Get off now' is scheduled ahead in case iOS suspends the app")
    func safetyNet() {
        rides.start(for: stop)
        // 300 m at a tram's 8 m/s: 37.5 s, then two repeats.
        #expect(center.pendingDelays == [alertID(0): 37.5, alertID(1): 57.5, alertID(2): 77.5])
    }

    @Test("A second entry for the same stop does not restart the ride")
    func sameStopTwice() {
        rides.start(for: stop)
        world.clock.advance(by: 10)
        rides.start(for: stop)
        #expect(center.pendingDelays[alertID(0)] == 27.5)
        #expect(center.deliveredIDs == [headsUpID])
    }

    @Test("A newer stop takes over and the old stop's alerts are cancelled")
    func newerStopTakesOver() {
        let next = TestStops.tram("Centrum")
        rides.start(for: stop)
        rides.start(for: next)

        #expect(rides.ride?.stopID == next.id)
        #expect(center.pending.keys.allSatisfy { $0.hasPrefix(Notifier.thread(next.id)) })
        #expect(world.location.isRunning)
    }

    // MARK: Getting closer

    @Test("Positions update the distance and move the scheduled alert")
    func approaching() {
        rides.start(for: stop)
        world.clock.advance(by: 5)
        // Slower than a tram usually is: the first guess (37.5 s) is too early.
        world.sendFix(280, from: stop, speed: 2)

        #expect(rides.ride?.phase == .comingUp)
        #expect(abs((rides.ride?.distance ?? 0) - 280) < 1)
        // 130 m to the 150 m mark at 2 m/s: about 65 s from now, not 32.5.
        #expect(abs((center.pendingDelays[alertID(0)] ?? 0) - 65) < 0.5)
        #expect(abs((center.pendingDelays[alertID(1)] ?? 0) - 85) < 0.5)
    }

    @Test("Close enough for the speed: 'get off now' starts with all its repeats")
    func closeEnough() {
        rides.start(for: stop)
        world.clock.advance(by: 20)
        world.sendFix(170, from: stop, speed: 5)

        #expect(rides.ride?.phase == .urgent)
        #expect(center.deliveredIDs == [headsUpID, alertID(0)])
        #expect(center.pending.count == ArrivalDecider.maxRepeats)
        #expect(center.pendingDelays[alertID(1)] == 20)
        #expect(center.pendingDelays[alertID(8)] == 160)
    }

    @Test("Without any position, 'get off now' still comes on time")
    func noPositions() async {
        rides.start(for: stop)
        await world.advance(by: 37)
        #expect(rides.ride?.phase == .comingUp)

        await world.advance(by: 1)
        #expect(rides.ride?.phase == .urgent)
        // The system delivered the scheduled alert; it is not sounded twice,
        // and it takes the heads-up's place on screen.
        #expect(center.deliveredIDs == [alertID(0)])
        #expect(center.pending.count == ArrivalDecider.maxRepeats)
        #expect(abs((center.pendingDelays[alertID(1)] ?? 0) - 19.5) < 0.01)
    }

    @Test("A vague position, as underground, is not trusted for the distance")
    func vaguePosition() {
        rides.start(for: stop)
        world.clock.advance(by: 5)
        world.sendFix(20, from: stop, accuracy: 500)
        #expect(rides.ride?.phase == .comingUp)
        #expect(rides.ride?.distance == nil)
    }

    @Test("A position from before the ride is ignored")
    func stalePosition() {
        rides.start(for: stop)
        let old = CLLocation(
            coordinate: stop.coordinate, altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5,
            timestamp: world.clock.after(-60))
        world.location.send(old)
        #expect(rides.ride?.phase == .comingUp)
        #expect(rides.ride?.distance == nil)
    }

    @Test("When iOS gives no speed, it is worked out from two positions")
    func speedFromTwoPositions() {
        let train = Stop(name: "Centralna", coordinate: stop.coordinate, radius: 1500, kind: .train)
        rides.start(for: train)
        world.clock.advance(by: 1)
        world.sendFix(1400, from: train)
        #expect(rides.ride?.phase == .comingUp)

        // 700 m in 28 s is 25 m/s: at that speed 700 m is close enough.
        world.clock.advance(by: 28)
        world.sendFix(700, from: train)
        #expect(rides.ride?.phase == .urgent)
    }

    // MARK: Ending

    @Test("'Got it' ends the ride and clears its notifications")
    func acknowledge() {
        rides.start(for: stop)
        world.clock.advance(by: 20)
        world.sendFix(100, from: stop)
        #expect(rides.ride?.phase == .urgent)

        rides.acknowledge()
        #expect(rides.ride == nil)
        #expect(center.pending.isEmpty)
        #expect(center.deliveredIDs.isEmpty)
        #expect(!world.location.isRunning)
    }

    @Test("An alert that shows up just after 'Got it' is removed")
    func lateAlertAfterGotIt() async {
        rides.start(for: stop)
        rides.acknowledge()
        Notifier(center: center).postHeadsUp(stopID: stop.id, name: stop.name, distance: nil, now: world.clock.now)
        await rides.sweeping?.value
        #expect(center.deliveredIDs.isEmpty)
    }

    @Test("The look for a late alert leaves a new ride to the same stop alone")
    func newRideAfterGotIt() async {
        rides.start(for: stop)
        rides.acknowledge()
        rides.start(for: stop)
        await rides.sweeping?.value
        #expect(center.deliveredIDs == [headsUpID])
    }

    @Test("Snooze pauses the alert for a minute, then it starts again")
    func snooze() async {
        rides.start(for: stop)
        world.clock.advance(by: 20)
        world.sendFix(100, from: stop)

        rides.snooze()
        #expect(rides.ride?.phase == .snoozed)
        #expect(center.deliveredIDs.isEmpty)
        #expect(center.pendingDelays[alertID(0)] == 60)
        #expect(center.pending.count == ArrivalDecider.maxRepeats + 1)

        await world.advance(by: 59)
        #expect(rides.ride?.phase == .snoozed)
        await world.advance(by: 1)
        #expect(rides.ride?.phase == .urgent)
        #expect(center.deliveredIDs == [alertID(0)])
    }

    @Test("Snooze does nothing before 'get off now' has started")
    func snoozeTooEarly() {
        rides.start(for: stop)
        rides.snooze()
        #expect(rides.ride?.phase == .comingUp)
        #expect(center.deliveredIDs == [headsUpID])
    }

    @Test("Passing the stop ends the ride and stops further alerts")
    func passedTheStop() {
        rides.start(for: stop)
        world.clock.advance(by: 20)
        world.sendFix(100, from: stop)
        world.clock.advance(by: 20)
        world.sendFix(20, from: stop)
        world.clock.advance(by: 30)
        world.sendFix(260, from: stop)

        #expect(rides.ride == nil)
        #expect(center.pending.isEmpty)
        #expect(!world.location.isRunning)
        // What was delivered stays: the user may have missed it.
        #expect(center.deliveredIDs.contains(alertID(0)))
    }

    @Test("If nobody reacts, the alert stops after its last repeat")
    func repeatsRunOut() async {
        rides.start(for: stop)
        await world.advance(by: 38)
        #expect(rides.ride?.phase == .urgent)

        // First alert, eight repeats, and one more interval to react.
        await world.advance(by: 179)
        #expect(rides.ride != nil)
        await world.advance(by: 1)
        #expect(rides.ride == nil)
        #expect(center.pending.isEmpty)
    }

    @Test("While the alert repeats, older copies are tidied away")
    func tidiesWhileUrgent() async {
        rides.start(for: stop)
        await world.advance(by: 38)
        await world.advance(by: 45)
        #expect(center.deliveredIDs == [alertID(2)])
    }

    @Test("Leaving the circle ends the ride, but not in the first seconds")
    func exitedRegion() {
        rides.start(for: stop)
        world.clock.advance(by: 10)
        rides.exitedRegion(stopID: stop.id)
        #expect(rides.ride != nil)

        world.clock.advance(by: 30)
        rides.exitedRegion(stopID: UUID())
        #expect(rides.ride != nil)
        rides.exitedRegion(stopID: stop.id)
        #expect(rides.ride == nil)
    }

    @Test("After iOS suspended the app past the alert time, the ride follows the schedule")
    func wakesUpLate() async {
        rides.start(for: stop)
        // Nothing ran for a minute; the system alerted at 37.5 s and 57.5 s.
        await world.advance(by: 60)

        #expect(rides.ride?.phase == .urgent)
        // Three went out meanwhile; only the newest is left on screen.
        #expect(center.deliveredIDs == [alertID(1)])
        // The remaining repeats continue the same 20 s rhythm.
        #expect(abs((center.pendingDelays[alertID(2)] ?? 0) - 17.5) < 0.01)
        #expect(center.pendingDelays[alertID(0)] == nil)
    }

    @Test("After a very long suspension the ride is over")
    func wakesUpMuchLater() async {
        rides.start(for: stop)
        await world.advance(by: 600)
        #expect(rides.ride == nil)
    }

    // MARK: Out-of-date notifications

    @Test("When a ride ends by itself, only its newest alert stays on screen")
    func endLeavesOnlyTheNewestAlert() async {
        rides.start(for: stop)
        await world.advance(by: 38)
        // Everything delivered while iOS had the app suspended.
        world.clock.advance(by: 180)
        center.deliverDue()
        // The first alert, which was on screen, and the eight repeats.
        #expect(center.deliveredIDs.count == ArrivalDecider.maxRepeats + 1)

        await rides.tick()
        await rides.tidying?.value
        #expect(rides.ride == nil)
        #expect(center.deliveredIDs == [alertID(ArrivalDecider.maxRepeats)])
    }

    @Test("Passing the stop also tidies up to the newest alert")
    func passingLeavesOnlyTheNewestAlert() async {
        rides.start(for: stop)
        world.clock.advance(by: 20)
        world.sendFix(100, from: stop)
        world.clock.advance(by: 45)
        center.deliverDue()
        world.sendFix(20, from: stop)
        world.clock.advance(by: 20)
        center.deliverDue()
        world.sendFix(260, from: stop)

        await rides.tidying?.value
        #expect(rides.ride == nil)
        // Alerts went out at 20, 40, 60 and 80 s; the ride ended at 85 s.
        #expect(center.deliveredIDs == [alertID(3)])
    }

    @Test("A test that runs to its end leaves nothing behind")
    func demoLeavesNothing() async throws {
        rides.startDemo(name: "Krucza", kind: .tram)
        await world.advance(by: 10)
        await world.advance(by: 10)
        await world.advance(by: 60)
        await rides.tidying?.value
        #expect(rides.ride == nil)
        #expect(center.deliveredIDs.isEmpty)
    }

    @Test("Opening the app with no ride in progress clears old ride alerts, and nothing else")
    func openingTheAppClearsOldAlerts() async {
        // Left on screen by a ride that ended while the app was closed.
        let notifier = Notifier(center: center)
        notifier.postHeadsUp(stopID: stop.id, name: stop.name, distance: nil, now: world.clock.now)
        notifier.scheduleAlerts(stopID: stop.id, name: stop.name, firstAt: world.clock.now, repeats: 0, now: world.clock.now)
        let other = UNMutableNotificationContent()
        other.categoryIdentifier = "something-else"
        center.add(UNNotificationRequest(identifier: "unrelated", content: other, trigger: nil))
        #expect(center.deliveredIDs.count == 3)

        await rides.tidyDelivered()
        #expect(center.deliveredIDs == ["unrelated"])
    }

    @Test("Opening the app during a ride keeps that ride's newest alert and clears other stops'")
    func openingTheAppDuringARide() async {
        let earlier = TestStops.tram("Earlier")
        Notifier(center: center).postHeadsUp(stopID: earlier.id, name: earlier.name, distance: nil, now: world.clock.now)
        rides.start(for: stop)
        await world.advance(by: 38)
        // The other stop's heads-up and this ride's first alert.
        #expect(center.deliveredIDs.count == 2)

        await rides.tidyDelivered()
        #expect(rides.ride?.phase == .urgent)
        #expect(center.deliveredIDs == [alertID(0)])
        #expect(center.pending.count == ArrivalDecider.maxRepeats)
    }

    @Test("A ride that ends before 'get off now' takes its heads-up with it")
    func endWithoutAlertRemovesTheHeadsUp() async {
        rides.start(for: stop)
        #expect(center.deliveredIDs == [headsUpID])
        // Left the circle again without ever getting close.
        world.clock.advance(by: 31)
        rides.exitedRegion(stopID: stop.id)

        await rides.tidying?.value
        #expect(rides.ride == nil)
        #expect(center.deliveredIDs.isEmpty)
    }

    @Test("After iOS restarted the app mid-ride, opening it keeps the alert that is still repeating")
    func openingTheAppKeepsARideThatIsStillAlerting() async {
        // No ride in memory, but its alerts are still scheduled with the system.
        let notifier = Notifier(center: center)
        notifier.scheduleAlerts(stopID: stop.id, name: stop.name, firstAt: world.clock.now, repeats: 3, now: world.clock.now)
        let finished = TestStops.tram("Finished")
        notifier.postHeadsUp(stopID: finished.id, name: finished.name, distance: nil, now: world.clock.now)
        #expect(center.deliveredIDs.count == 2)

        await rides.tidyDelivered()
        #expect(center.deliveredIDs == [alertID(0)])
        #expect(center.pending.count == 3)
    }

    @Test("The app coming to the front is what triggers the clean-up")
    func comingToTheFrontTidies() async {
        Notifier(center: center).postHeadsUp(stopID: stop.id, name: stop.name, distance: nil, now: world.clock.now)
        world.events.post(name: UIApplication.didBecomeActiveNotification, object: nil)

        await rides.tidying?.value
        #expect(center.deliveredIDs.isEmpty)
    }

    // MARK: Try the alert

    @Test("The demo counts down, gives the heads-up, then 'get off now' with two repeats")
    func demo() async throws {
        rides.startDemo(name: "Krucza", kind: .tram)
        let demoStop = try #require(rides.ride?.stopID)

        #expect(rides.ride?.isTest == true)
        #expect(rides.ride?.phase == .countdown(until: world.clock.after(AlertDemo.countdown)))
        #expect(!world.location.isRunning)
        #expect(center.deliveredIDs.isEmpty)
        #expect(
            center.pendingDelays == [
                Notifier.headsUpID(demoStop): 10, Notifier.alertID(demoStop, 0): 20,
                Notifier.alertID(demoStop, 1): 40, Notifier.alertID(demoStop, 2): 60
            ])

        await world.advance(by: 9)
        #expect(rides.ride?.phase == .countdown(until: world.clock.after(1)))
        await world.advance(by: 1)
        #expect(rides.ride?.phase == .comingUp)
        #expect(center.deliveredIDs == [Notifier.headsUpID(demoStop)])

        await world.advance(by: 10)
        #expect(rides.ride?.phase == .urgent)
        #expect(center.deliveredIDs.last == Notifier.alertID(demoStop, 0))
        #expect(center.pending.count == AlertDemo.repeats)

        // Two repeats and one interval to react, then it ends by itself.
        await world.advance(by: 59)
        #expect(rides.ride != nil)
        await world.advance(by: 1)
        #expect(rides.ride == nil)
    }

    @Test("Demo notifications are marked as a test")
    func demoIsMarked() throws {
        rides.startDemo(name: "Krucza", kind: .tram)
        #expect(!center.contents.isEmpty)
        #expect(center.contents.values.allSatisfy { $0.subtitle == "Test" })
    }

    @Test("A demo never interrupts a real ride")
    func demoDuringRide() {
        rides.start(for: stop)
        rides.startDemo(name: "Elsewhere", kind: .bus)
        #expect(rides.ride?.stopID == stop.id)
        #expect(rides.ride?.isTest == false)
    }

    @Test("Starting the demo again restarts it from the countdown")
    func demoRestarts() async {
        rides.startDemo(name: "Krucza", kind: .tram)
        await world.advance(by: 25)
        #expect(rides.ride?.phase == .urgent)

        rides.startDemo(name: "Krucza", kind: .tram)
        #expect(rides.ride?.phase == .countdown(until: world.clock.after(AlertDemo.countdown)))
        #expect(center.deliveredIDs.isEmpty)
        #expect(center.pending.count == AlertDemo.repeats + 2)
    }

    @Test("A real ride replaces a running demo")
    func rideDuringDemo() {
        rides.startDemo(name: "Krucza", kind: .tram)
        rides.start(for: stop)
        #expect(rides.ride?.stopID == stop.id)
        #expect(center.pending.keys.allSatisfy { $0.hasPrefix(Notifier.thread(stop.id)) })
    }

    // MARK: Buttons on the notification

    @Test("'Got it' on the notification ends the ride")
    func gotItButton() {
        rides.start(for: stop)
        rides.respond(to: Notifier.gotItAction, stopID: stop.id, name: stop.name, isTest: false)
        #expect(rides.ride == nil)
        #expect(center.pending.isEmpty)
        #expect(center.deliveredIDs.isEmpty)
    }

    @Test("'Snooze' on the notification snoozes the ride")
    func snoozeButton() {
        rides.start(for: stop)
        world.clock.advance(by: 20)
        world.sendFix(100, from: stop)
        rides.respond(to: Notifier.snoozeAction, stopID: stop.id, name: stop.name, isTest: false)
        #expect(rides.ride?.phase == .snoozed)
    }

    @Test("After iOS restarted the app, 'Got it' still silences the scheduled alerts")
    func gotItWithoutRide() {
        // Left over from before the restart.
        let notifier = Notifier(center: center)
        notifier.scheduleAlerts(stopID: stop.id, name: stop.name, firstAt: world.clock.now, repeats: 3, now: world.clock.now)
        #expect(center.pending.count == 3)

        rides.respond(to: Notifier.gotItAction, stopID: stop.id, name: stop.name, isTest: false)
        #expect(center.pending.isEmpty)
        #expect(center.deliveredIDs.isEmpty)
        #expect(rides.ride == nil)
    }

    @Test("After iOS restarted the app, 'Snooze' moves the alerts a minute on")
    func snoozeWithoutRide() {
        rides.respond(to: Notifier.snoozeAction, stopID: stop.id, name: stop.name, isTest: false)
        #expect(center.pendingDelays[alertID(0)] == 60)
        #expect(center.pending.count == ArrivalDecider.maxRepeats + 1)
        let content = center.contents[alertID(0)]
        #expect(((content?.title ?? "") + " " + (content?.body ?? "")).contains("Krucza"))
        #expect(content?.subtitle.isEmpty == true)
    }

    @Test("A snoozed test alert keeps its shorter run")
    func snoozeTestWithoutRide() {
        rides.respond(to: Notifier.snoozeAction, stopID: stop.id, name: stop.name, isTest: true)
        #expect(center.pending.count == AlertDemo.repeats + 1)
        #expect(center.contents[alertID(0)]?.subtitle == "Test")
    }

    @Test("A button for another stop leaves the current ride alone")
    func buttonForAnotherStop() {
        rides.start(for: stop)
        rides.respond(to: Notifier.gotItAction, stopID: UUID(), name: "Other", isTest: false)
        #expect(rides.ride?.stopID == stop.id)
        #expect(center.deliveredIDs == [headsUpID])
    }

    @Test("Tapping the notification itself changes nothing: the app opens on the ride")
    func plainTap() {
        rides.start(for: stop)
        rides.respond(to: "com.apple.UNNotificationDefaultActionIdentifier", stopID: stop.id, name: stop.name, isTest: false)
        #expect(rides.ride?.phase == .comingUp)
    }
}
