// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import Testing
import UserNotifications

@testable import Arrivato

/// What the app hands to the system's notification centre, checked against a
/// stand-in that keeps requests until they are due.
@MainActor
struct NotifierTests {
    private let clock = TestClock()
    private let center: FakeNotifications
    private let notifier: Notifier
    private let stopID = UUID()

    init() {
        center = FakeNotifications(clock: clock)
        notifier = Notifier(center: center)
    }

    private func alertID(_ index: Int) -> String { Notifier.alertID(stopID, index) }
    private var headsUpID: String { Notifier.headsUpID(stopID) }

    @Test("The heads-up goes out at once and says how far the stop is")
    func headsUpNow() throws {
        notifier.postHeadsUp(stopID: stopID, name: "Krucza", distance: "300 m", now: clock.now)

        #expect(center.deliveredIDs == [headsUpID])
        let content = try #require(center.contents[headsUpID])
        // The wording may change; what it must say may not.
        let text = content.title + " " + content.body
        #expect(text.contains("Krucza"))
        #expect(text.contains("300 m"))
        #expect(content.subtitle.isEmpty)
    }

    @Test("Without a distance the heads-up still says what to do")
    func headsUpWithoutDistance() throws {
        notifier.postHeadsUp(stopID: stopID, name: "Krucza", distance: nil, now: clock.now)
        let content = try #require(center.contents[headsUpID])
        #expect(!content.title.isEmpty)
        #expect(!content.body.isEmpty)
        #expect((content.title + " " + content.body).contains("Krucza"))
        // Its button ends the ride and must not be called "Got it".
        #expect(content.categoryIdentifier == Notifier.headsUpCategory)
    }

    @Test("A heads-up for later waits with the system until its time")
    func headsUpLater() {
        notifier.postHeadsUp(stopID: stopID, name: "Krucza", distance: nil, at: clock.after(10), now: clock.now)
        #expect(center.deliveredIDs.isEmpty)
        #expect(center.pendingDelays == [headsUpID: 10])

        clock.advance(by: 10)
        center.deliverDue()
        #expect(center.deliveredIDs == [headsUpID])
    }

    @Test("Ride notifications carry the buttons, the stop and Time Sensitive")
    func content() throws {
        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.after(30), repeats: 0, now: clock.now)
        let content = try #require(center.contents[alertID(0)])

        #expect(content.title.localizedCaseInsensitiveContains("get off"))
        #expect((content.title + " " + content.body).contains("Krucza"))
        #expect(content.categoryIdentifier == Notifier.rideCategory)
        #expect(content.threadIdentifier == Notifier.thread(stopID))
        #expect(content.interruptionLevel == .timeSensitive)
        #expect(content.sound != nil)
        #expect(content.userInfo[Notifier.stopIDKey] as? String == stopID.uuidString)
        #expect(content.userInfo[Notifier.stopNameKey] as? String == "Krucza")
        #expect(content.userInfo[Notifier.isTestKey] as? Bool == false)
    }

    @Test("Test alerts say so")
    func testAlertsAreMarked() throws {
        notifier.postHeadsUp(stopID: stopID, name: "Krucza", distance: nil, isTest: true, now: clock.now)
        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.after(5), repeats: 0, isTest: true, now: clock.now)
        for identifier in [headsUpID, alertID(0)] {
            let content = try #require(center.contents[identifier])
            #expect(content.subtitle == "Test")
            #expect(content.userInfo[Notifier.isTestKey] as? Bool == true)
        }
    }

    @Test("'Get off now' is scheduled once and then repeats every 20 seconds")
    func repeatsAreSpacedOut() {
        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.after(30), repeats: 3, now: clock.now)
        #expect(center.pendingDelays == [alertID(0): 30, alertID(1): 50, alertID(2): 70, alertID(3): 90])
    }

    @Test("An alert due right now is delivered without waiting")
    func dueNowIsDeliveredAtOnce() {
        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.now, repeats: 1, now: clock.now)
        #expect(center.deliveredIDs == [alertID(0)])
        #expect(center.pendingDelays == [alertID(1): 20])
    }

    @Test("Alerts whose time has passed are not sent again")
    func pastAlertsAreSkipped() {
        // The schedule started 45 s ago: alerts 0 to 2 already went out.
        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.after(-45), repeats: 4, now: clock.now)
        #expect(center.deliveredIDs.isEmpty)
        #expect(center.pendingDelays == [alertID(3): 15, alertID(4): 35])
    }

    @Test("The first alert is left alone while the system is delivering it")
    func keepFirst() {
        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.after(2), repeats: 1, now: clock.now)
        let before = center.pending[alertID(0)]?.request

        notifier.scheduleAlerts(
            stopID: stopID, name: "Krucza", firstAt: clock.after(2), repeats: 2, keepFirst: true, now: clock.now)
        #expect(center.pending[alertID(0)]?.request === before)
        #expect(center.pendingDelays == [alertID(0): 2, alertID(1): 22, alertID(2): 42])
    }

    @Test("A new schedule replaces the old one, including leftover repeats")
    func rescheduleReplaces() {
        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.after(30), repeats: 8, now: clock.now)
        #expect(center.pending.count == 9)

        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.after(60), repeats: 2, now: clock.now)
        #expect(center.pendingDelays == [alertID(0): 60, alertID(1): 80, alertID(2): 100])
    }

    @Test("Cancelling stops what is pending but leaves what was delivered")
    func cancelPending() {
        notifier.postHeadsUp(stopID: stopID, name: "Krucza", distance: nil, now: clock.now)
        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.after(30), repeats: 8, now: clock.now)

        notifier.cancelPendingAlerts(stopID: stopID)
        #expect(center.pending.isEmpty)
        #expect(center.deliveredIDs == [headsUpID])
    }

    @Test("Clearing removes pending and delivered notifications of that stop only")
    func clear() {
        let other = UUID()
        notifier.postHeadsUp(stopID: stopID, name: "Krucza", distance: nil, now: clock.now)
        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.now, repeats: 2, now: clock.now)
        notifier.postHeadsUp(stopID: other, name: "Centrum", distance: nil, now: clock.now)
        notifier.scheduleAlerts(stopID: other, name: "Centrum", firstAt: clock.after(30), repeats: 0, now: clock.now)

        notifier.clear(stopID: stopID)
        #expect(center.deliveredIDs == [Notifier.headsUpID(other)])
        #expect(Array(center.pending.keys) == [Notifier.alertID(other, 0)])
    }

    @Test("Only the newest delivered notification of a ride is kept")
    func keepOnlyLatest() async {
        let other = UUID()
        notifier.postHeadsUp(stopID: other, name: "Centrum", distance: nil, now: clock.now)
        notifier.postHeadsUp(stopID: stopID, name: "Krucza", distance: nil, now: clock.now)
        notifier.scheduleAlerts(stopID: stopID, name: "Krucza", firstAt: clock.after(10), repeats: 2, now: clock.now)
        clock.advance(by: 35)
        center.deliverDue()
        #expect(center.deliveredIDs.count == 4)

        await notifier.keepOnlyLatest(stopID: stopID)
        #expect(center.deliveredIDs == [Notifier.headsUpID(other), alertID(1)])
        // The repeat that has not come due is untouched.
        #expect(center.pendingDelays == [alertID(2): 15])
    }

    @Test("With one or no delivered notification there is nothing to tidy")
    func keepOnlyLatestWithLittleToDo() async {
        await notifier.keepOnlyLatest(stopID: stopID)
        notifier.postHeadsUp(stopID: stopID, name: "Krucza", distance: nil, now: clock.now)
        await notifier.keepOnlyLatest(stopID: stopID)
        #expect(center.deliveredIDs == [headsUpID])
    }
}
