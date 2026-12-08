// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import Foundation
import SwiftData
import Testing

@testable import Arrivato

/// Stops saved to and read back from a SwiftData store held in memory.
@MainActor
struct StopStoreTests {
    @Test("A new stop starts enabled, at any time, as 'other'")
    func defaults() {
        let stop = Stop(name: "Krucza", coordinate: .init(latitude: 52.2297, longitude: 21.0122))
        #expect(stop.kind == .other)
        #expect(stop.radius == 400)
        #expect(stop.isEnabled)
        #expect(!stop.usesSchedule)
        #expect(stop.weekdays == [2, 3, 4, 5, 6])
        #expect(stop.startMinute == 7 * 60)
        #expect(stop.endMinute == 9 * 60)
        #expect(stop.lastNotifiedAt == nil)
    }

    @Test("A saved stop reads back as it was saved")
    func roundTrip() throws {
        let container = try TestStops.container()
        let stop = Stop(name: "Centrum", coordinate: .init(latitude: 52.2301, longitude: 21.0105), radius: 500, kind: .metro)
        stop.usesSchedule = true
        stop.weekdays = [1, 7]
        stop.startMinute = 22 * 60
        stop.endMinute = 60
        container.mainContext.insert(stop)
        try container.mainContext.save()

        // A second context reads from the store, not from the first one's memory.
        let read = try #require(try ModelContext(container).fetch(FetchDescriptor<Stop>()).first)
        #expect(read.id == stop.id)
        #expect(read.name == "Centrum")
        #expect(read.kind == .metro)
        #expect(read.kindRaw == "metro")
        #expect(read.radius == 500)
        #expect(read.coordinate.latitude == 52.2301)
        #expect(read.coordinate.longitude == 21.0105)
        #expect(read.usesSchedule)
        #expect(read.weekdays == [1, 7])
        #expect(read.startMinute == 22 * 60)
        #expect(read.endMinute == 60)
    }

    @Test("A kind this version does not know opens as 'other'")
    func unknownKind() {
        let stop = TestStops.tram()
        stop.kindRaw = "ferry"
        #expect(stop.kind == .other)
        stop.kindRaw = ""
        #expect(stop.kind == .other)
    }

    @Test("Changing the kind or the place changes what is stored")
    func settersWriteThrough() {
        let stop = TestStops.tram()
        stop.kind = .train
        #expect(stop.kindRaw == "train")
        stop.coordinate = .init(latitude: 1.5, longitude: -2.5)
        #expect(stop.latitude == 1.5)
        #expect(stop.longitude == -2.5)
    }

    @Test("Stops are found by id, as the geofence handler looks them up")
    func fetchByID() throws {
        let container = try TestStops.container()
        let wanted = TestStops.tram("Wanted")
        container.mainContext.insert(TestStops.tram("Other"))
        container.mainContext.insert(wanted)
        try container.mainContext.save()

        let id = wanted.id
        let found = try container.mainContext.fetch(FetchDescriptor<Stop>(predicate: #Predicate { $0.id == id }))
        #expect(found.map(\.name) == ["Wanted"])
    }

    @Test("A disabled stop is never active, whatever its schedule")
    func disabledIsNeverActive() {
        let stop = TestStops.tram()
        stop.isEnabled = false
        #expect(!stop.isActive(at: .now))
        stop.usesSchedule = true
        stop.weekdays = [1, 2, 3, 4, 5, 6, 7]
        stop.startMinute = 0
        stop.endMinute = 24 * 60 - 1
        #expect(!stop.isActive(at: .now))
    }
}
