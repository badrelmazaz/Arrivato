// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import Foundation
import SwiftData
import Testing

@testable import Arrivato

/// Saved stops turned into watched circles, and circle events turned into
/// rides. The store is in memory and the geofences are a stand-in.
@MainActor
struct StopMonitorTests {
    private let world = RideWorld()
    private let container: ModelContainer

    init() throws {
        container = try TestStops.container()
    }

    private func monitor(_ watcher: FakeRegionWatcher) -> StopMonitor {
        StopMonitor(container: container, rides: world.rides, makeWatcher: { watcher })
    }

    @discardableResult
    private func save(_ stop: Stop) throws -> Stop {
        container.mainContext.insert(stop)
        try container.mainContext.save()
        return stop
    }

    private func entered(_ stop: Stop, at date: Date) -> RegionEvent {
        RegionEvent(identifier: stop.id.uuidString, change: .entered, date: date)
    }

    /// Feeds the events to a monitor and waits until it has handled them all.
    private func handle(_ events: [RegionEvent]) async {
        let watcher = FakeRegionWatcher()
        for event in events { watcher.report(event) }
        watcher.finish()
        await monitor(watcher).listen(watcher)
    }

    // MARK: Which circles are watched

    @Test("Every enabled stop is watched with its own place and distance")
    func watchesEnabledStops() async throws {
        let tram = try save(TestStops.tram())
        let train = try save(Stop(name: "Centralna", coordinate: .init(latitude: 52.2288, longitude: 21.0032), radius: 1500, kind: .train))
        let off = try save(TestStops.tram("Off"))
        off.isEnabled = false
        try container.mainContext.save()

        let watcher = FakeRegionWatcher()
        await monitor(watcher).start()
        watcher.finish()

        let circles = await watcher.circles
        #expect(Set(circles.keys) == [tram.id.uuidString, train.id.uuidString])
        #expect(circles[train.id.uuidString] == .init(latitude: 52.2288, longitude: 21.0032, radius: 1500))
        #expect(circles[tram.id.uuidString]?.radius == 300)
    }

    @Test("Circles of deleted or switched-off stops are removed")
    func removesStaleCircles() async throws {
        let kept = try save(TestStops.tram("Kept"))
        let switchedOff = try save(TestStops.tram("Switched off"))
        let deleted = UUID().uuidString
        let watcher = FakeRegionWatcher(watching: [deleted, switchedOff.id.uuidString])
        let monitor = monitor(watcher)
        await monitor.start()
        #expect(await watcher.removed == [deleted])

        switchedOff.isEnabled = false
        try container.mainContext.save()
        await monitor.sync()
        watcher.finish()

        #expect(await Set(watcher.identifiers) == [kept.id.uuidString])
        #expect(await watcher.removed == [deleted, switchedOff.id.uuidString])
    }

    @Test("A changed distance replaces the stop's circle")
    func updatesCircle() async throws {
        let stop = try save(TestStops.tram())
        let watcher = FakeRegionWatcher()
        let monitor = monitor(watcher)
        await monitor.start()

        stop.radius = 800
        try container.mainContext.save()
        await monitor.sync()
        watcher.finish()

        #expect(await watcher.circles[stop.id.uuidString]?.radius == 800)
        #expect(await watcher.circles.count == 1)
    }

    @Test("A change to one stop leaves the circles of the others alone")
    func addsOnlyWhatChanged() async throws {
        // Adding a circle again reports an arrival when the phone is inside it.
        let home = try save(TestStops.tram("Home"))
        let work = try save(TestStops.tram("Work"))
        let watcher = FakeRegionWatcher()
        let monitor = monitor(watcher)
        await monitor.start()

        work.isEnabled = false
        try container.mainContext.save()
        await monitor.sync()
        work.isEnabled = true
        try container.mainContext.save()
        await monitor.sync()
        watcher.finish()

        #expect(await watcher.added == [home, work, work].map(\.id.uuidString))
    }

    @Test("Switches flipped quickly leave every stop that is on with its circle")
    func overlappingSyncs() async throws {
        let stops = try (1...3).map { try save(TestStops.tram("Stop \($0)")) }
        let watcher = FakeRegionWatcher()
        let monitor = monitor(watcher)
        await monitor.start()

        for stop in stops { stop.isEnabled = false }
        try container.mainContext.save()
        let off = Task { await monitor.sync() }
        await Task.yield()
        for stop in stops { stop.isEnabled = true }
        try container.mainContext.save()
        await monitor.sync()
        await off.value
        watcher.finish()

        #expect(await Set(watcher.identifiers) == Set(stops.map(\.id.uuidString)))
    }

    @Test("iOS allows 20 circles: only the first 20 enabled stops by name are watched")
    func capsAtTwentyStops() async throws {
        var stops: [Stop] = []
        for number in 1...25 {
            stops.append(try save(TestStops.tram(String(format: "Stop %02d", number))))
        }
        let watcher = FakeRegionWatcher()
        await monitor(watcher).start()
        watcher.finish()

        let watched = await Set(watcher.identifiers)
        #expect(watched.count == StopMonitor.maxRegions)
        #expect(watched == Set(stops.prefix(20).map { $0.id.uuidString }))
    }

    @Test("Before monitoring has started, syncing does nothing")
    func syncBeforeStart() async throws {
        try save(TestStops.tram())
        let watcher = FakeRegionWatcher()
        await monitor(watcher).sync()
        #expect(await watcher.circles.isEmpty)
    }

    // MARK: Arriving

    @Test("Entering a stop's circle starts its ride and notes the time")
    func arrivalStartsRide() async throws {
        let stop = try save(TestStops.tram())
        await handle([entered(stop, at: world.clock.now)])

        #expect(world.rides.ride?.stopID == stop.id)
        #expect(stop.lastNotifiedAt == world.clock.now)
        #expect(world.notifications.deliveredIDs == [Notifier.headsUpID(stop.id)])
    }

    @Test("A switched-off stop does not alert")
    func disabledStop() async throws {
        let stop = try save(TestStops.tram())
        stop.isEnabled = false
        await handle([entered(stop, at: world.clock.now)])
        #expect(world.rides.ride == nil)
        #expect(stop.lastNotifiedAt == nil)
    }

    @Test("Outside its usual times a stop does not alert")
    func outsideSchedule() async throws {
        let stop = try save(TestStops.tram())
        stop.usesSchedule = true
        stop.weekdays = [1, 2, 3, 4, 5, 6, 7]
        stop.startMinute = 7 * 60
        stop.endMinute = 9 * 60
        let calendar = Calendar.current
        let morning = try #require(calendar.date(bySettingHour: 8, minute: 0, second: 0, of: world.clock.now))
        let evening = try #require(calendar.date(bySettingHour: 20, minute: 0, second: 0, of: world.clock.now))

        await handle([entered(stop, at: evening)])
        #expect(world.rides.ride == nil)

        await handle([entered(stop, at: morning)])
        #expect(world.rides.ride?.stopID == stop.id)
    }

    @Test("Coming near just before the usual times begin still alerts")
    func shortlyBeforeSchedule() async throws {
        let stop = try save(TestStops.tram())
        stop.usesSchedule = true
        stop.weekdays = [1, 2, 3, 4, 5, 6, 7]
        stop.startMinute = 7 * 60
        stop.endMinute = 9 * 60
        let calendar = Calendar.current
        let early = try #require(calendar.date(bySettingHour: 6, minute: 40, second: 0, of: world.clock.now))
        let justBefore = try #require(calendar.date(bySettingHour: 6, minute: 59, second: 0, of: world.clock.now))

        await handle([entered(stop, at: early)])
        #expect(world.rides.ride == nil)

        await handle([entered(stop, at: justBefore)])
        #expect(world.rides.ride?.stopID == stop.id)
    }

    @Test("GPS jitter at the edge does not alert twice within ten minutes")
    func cooldown() async throws {
        let stop = try save(TestStops.tram())
        let first = world.clock.now
        await handle([entered(stop, at: first)])
        world.rides.acknowledge()

        await handle([entered(stop, at: first.addingTimeInterval(9 * 60))])
        #expect(world.rides.ride == nil)
        #expect(stop.lastNotifiedAt == first)

        await handle([entered(stop, at: first.addingTimeInterval(10 * 60))])
        #expect(world.rides.ride?.stopID == stop.id)
        #expect(stop.lastNotifiedAt == first.addingTimeInterval(10 * 60))
    }

    @Test("Events for unknown or malformed identifiers are ignored")
    func unknownIdentifiers() async throws {
        try save(TestStops.tram())
        await handle([
            RegionEvent(identifier: UUID().uuidString, change: .entered, date: world.clock.now),
            RegionEvent(identifier: "not-a-uuid", change: .entered, date: world.clock.now),
            RegionEvent(identifier: "not-a-uuid", change: .exited, date: world.clock.now)
        ])
        #expect(world.rides.ride == nil)
    }

    @Test("Switching a stop off ends the ride to it, and only that ride")
    func switchingOffEndsRide() async throws {
        let stop = try save(TestStops.tram())
        let other = try save(TestStops.tram("Other"))
        let watcher = FakeRegionWatcher()
        let monitor = monitor(watcher)
        await handle([entered(stop, at: world.clock.now)])

        other.isEnabled = false
        try container.mainContext.save()
        await monitor.sync()
        #expect(world.rides.ride?.stopID == stop.id)

        stop.isEnabled = false
        try container.mainContext.save()
        await monitor.sync()
        #expect(world.rides.ride == nil)
        #expect(world.notifications.pending.isEmpty)

        // A slip of the finger: switched on again, iOS reports the circle anew.
        stop.isEnabled = true
        try container.mainContext.save()
        await monitor.sync()
        await handle([entered(stop, at: world.clock.now)])
        #expect(world.rides.ride?.stopID == stop.id)
    }

    @Test("Deleting a stop ends the ride to it")
    func deletingEndsRide() async throws {
        let stop = try save(TestStops.tram())
        await handle([entered(stop, at: world.clock.now)])

        container.mainContext.delete(stop)
        try container.mainContext.save()
        await monitor(FakeRegionWatcher()).sync()
        #expect(world.rides.ride == nil)
    }

    @Test("Leaving the circle is passed on to the ride")
    func exitEndsRide() async throws {
        let stop = try save(TestStops.tram())
        await handle([entered(stop, at: world.clock.now)])
        #expect(world.rides.ride != nil)

        world.clock.advance(by: 60)
        await handle([RegionEvent(identifier: stop.id.uuidString, change: .exited, date: world.clock.now)])
        #expect(world.rides.ride == nil)
    }

    @Test("Events are handled in the order they arrive")
    func eventsInOrder() async throws {
        let first = try save(TestStops.tram("First"))
        let second = try save(TestStops.tram("Second"))
        await handle([entered(first, at: world.clock.now), entered(second, at: world.clock.now)])
        #expect(world.rides.ride?.stopID == second.id)
    }
}
