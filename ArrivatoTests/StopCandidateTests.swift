// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import MapKit
import Testing

@testable import Arrivato

/// How a place from Apple Maps search becomes a stop to add.
struct StopCandidateTests {
    private func item(_ name: String, category: MKPointOfInterestCategory?) -> MKMapItem {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: .init(latitude: 52.2288, longitude: 21.0032)))
        item.name = name
        item.pointOfInterestCategory = category
        return item
    }

    @Test("Name and position are taken from the place")
    func nameAndPosition() throws {
        let candidate = StopCandidate(item("Warszawa Centralna", category: .publicTransport))
        #expect(candidate.name == "Warszawa Centralna")
        let coordinate = try #require(candidate.coordinate)
        #expect(coordinate.latitude == 52.2288)
        #expect(coordinate.longitude == 21.0032)
    }

    @Test("The kind is guessed for public transport places")
    func kindForTransit() {
        #expect(StopCandidate(item("Metro Centrum", category: .publicTransport)).kind == .metro)
        #expect(StopCandidate(item("Krucza", category: .publicTransport)).kind == nil)
    }

    @Test("A hotel called 'Central Station Hostel' is not a train station")
    func noKindForOtherPlaces() {
        #expect(StopCandidate(item("Central Station Hostel", category: .hotel)).kind == nil)
        #expect(StopCandidate(item("Metro Cafe", category: nil)).kind == nil)
    }

    @Test("An address line that only repeats the name is left out")
    func subtitleRepeatingTheName() throws {
        let place = item("Centrum", category: .publicTransport)
        // Whatever Maps gives as the address line of this place.
        let address = try #require(place.placemark.title)
        #expect(StopCandidate(place).subtitle == address)

        place.name = address
        #expect(StopCandidate(place).subtitle.isEmpty)
    }

    @Test("An empty start for placing the pin by hand has no position")
    func emptyCandidate() {
        let candidate = StopCandidate()
        #expect(candidate.name.isEmpty)
        #expect(candidate.coordinate == nil)
        #expect(candidate.kind == nil)
        var half = StopCandidate()
        half.latitude = 1
        #expect(half.coordinate == nil)
    }
}
