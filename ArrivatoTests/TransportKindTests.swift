// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Testing

@testable import Arrivato

struct TransportKindTests {
    @Test("Saved stops store the kind as text, so these values must never change")
    func rawValuesAreStable() {
        #expect(TransportKind.allCases.map(\.rawValue) == ["tram", "metro", "train", "bus", "other"])
    }

    @Test(
        "Faster vehicles start with an earlier warning",
        arguments: [
            (TransportKind.tram, 300.0, 8.0), (.bus, 300, 8), (.metro, 500, 12), (.train, 1500, 25), (.other, 400, 10)
        ])
    func defaults(kind: TransportKind, radius: Double, speed: Double) {
        #expect(kind.defaultRadius == radius)
        #expect(kind.typicalSpeed == speed)
    }

    @Test("Default distances fit the editor's slider")
    func defaultsFitTheSlider() {
        for kind in TransportKind.allCases {
            #expect((150...5000).contains(kind.defaultRadius))
        }
    }

    @Test("Every kind has a name and an icon of its own")
    func namesAndIcons() {
        #expect(Set(TransportKind.allCases.map(\.displayName)).count == TransportKind.allCases.count)
        #expect(Set(TransportKind.allCases.map(\.symbolName)).count == TransportKind.allCases.count)
        #expect(TransportKind.allCases.allSatisfy { $0.id == $0.rawValue })
    }

    @Test(
        "The kind is guessed from words in the name",
        arguments: [
            ("Metro Politechnika", TransportKind.metro),
            ("Alexanderplatz U-Bahn", .metro),
            ("Canal Street Subway", .metro),
            ("Tram stop Krucza", .tram),
            ("Light Rail Central", .tram),
            ("Bus Station", .bus),
            ("Warszawa Centralna", .train),
            ("Dworzec Gdański", .train),
            ("Hauptbahnhof", .train),
            ("Gare de Lyon", .train),
            ("Estación de Atocha", .train),
            ("King's Cross Railway", .train)
        ])
    func guess(name: String, expected: TransportKind) {
        #expect(TransportKind.guess(from: name) == expected)
    }

    @Test("Capitals and accents do not matter")
    func guessIgnoresCaseAndAccents() {
        #expect(TransportKind.guess(from: "MÉTRO Bastille") == .metro)
        #expect(TransportKind.guess(from: "estacion sants") == .train)
    }

    @Test("A metro station is metro and a bus station is bus, not train")
    func guessPrefersTheMoreSpecificWord() {
        #expect(TransportKind.guess(from: "Metro Station Centrum") == .metro)
        #expect(TransportKind.guess(from: "Central Bus Station") == .bus)
        #expect(TransportKind.guess(from: "Tram Station Depot") == .tram)
    }

    @Test("No guess when nothing matches")
    func guessIsNilForOtherNames() {
        #expect(TransportKind.guess(from: "Krucza 5") == nil)
        #expect(TransportKind.guess(from: "") == nil)
    }
}
