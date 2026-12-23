// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Testing

@testable import Arrivato

@Suite("Alert distance on the slider")
struct AlertDistanceTests {
    @Test("The ends of the slider are the ends of the range")
    func ends() {
        #expect(AlertDistance.meters(at: 0) == 150)
        #expect(AlertDistance.meters(at: 1) == 5000)
        #expect(AlertDistance.position(of: 150) == 0)
        #expect(AlertDistance.position(of: 5000) == 1)
    }

    @Test("A position off the slider gives the nearest end", arguments: [(-0.5, 150.0), (1.5, 5000.0)])
    func beyondTheEnds(position: Double, meters: Double) {
        #expect(AlertDistance.meters(at: position) == meters)
    }

    @Test("Every kind's usual distance can be picked with the slider", arguments: TransportKind.allCases)
    func usualDistances(kind: TransportKind) {
        let position = AlertDistance.position(of: kind.defaultRadius)
        #expect(AlertDistance.meters(at: position) == kind.defaultRadius)
    }

    @Test("Moving right never makes the distance shorter, and every value is a round one")
    func roundAndRising() {
        let values = (0...1000).map { AlertDistance.meters(at: Double($0) / 1000) }
        #expect(values == values.sorted())
        #expect(values.allSatisfy { $0.truncatingRemainder(dividingBy: 50) == 0 })
        // The short end is fine-grained: no 50 m step is skipped below 1 km.
        let short = Set(values.filter { $0 < 1000 })
        #expect(short == Set(stride(from: 150.0, to: 1000, by: 50)))
    }

    @Test("The time is in whole minutes, and nil when it is less than one")
    func minutes() {
        #expect(AlertDistance.minutes(for: 1500, by: .train) == 1)
        #expect(AlertDistance.minutes(for: 5000, by: .train) == 3)
        #expect(AlertDistance.minutes(for: 5000, by: .tram) == 10)
        #expect(AlertDistance.minutes(for: 150, by: .train) == nil)
    }
}
