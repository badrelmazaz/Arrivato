// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation

/// The kind of public transport a stop belongs to. Chosen by the user: map
/// search does not say whether a place is a tram, metro, train or bus stop.
enum TransportKind: String, Codable, CaseIterable, Identifiable {
    case tram, metro, train, bus, other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .tram: "Tram"
        case .metro: "Metro"
        case .train: "Train"
        case .bus: "Bus"
        case .other: "Other"
        }
    }

    /// SF Symbol name.
    var symbolName: String {
        switch self {
        case .tram: "tram.fill"
        case .metro: "tram.fill.tunnel"
        case .train: "train.side.front.car"
        case .bus: "bus.fill"
        case .other: "mappin"
        }
    }

    /// Alert distance in metres to start from. Faster vehicles need an earlier warning.
    var defaultRadius: Double {
        switch self {
        case .tram, .bus: 300
        case .metro: 500
        case .train: 1500
        case .other: 400
        }
    }

    /// Rough speed near a stop, in m/s. Only used to guess the arrival time
    /// until real positions come in.
    var typicalSpeed: Double {
        switch self {
        case .tram, .bus: 8
        case .metro: 12
        case .train: 25
        case .other: 10
        }
    }

    /// A best guess from a place's name and address, e.g. "Metro Politechnika".
    /// Returns nil when nothing matches; the user can always change the kind.
    static func guess(from text: String) -> TransportKind? {
        let text = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        // Checked in this order so "Metro Station" is metro and "Bus Station" is bus.
        let keywords: [(TransportKind, [String])] = [
            (.metro, ["metro", "subway", "underground", "u-bahn"]),
            (.tram, ["tram", "streetcar", "light rail"]),
            (.bus, ["bus"]),
            (.train, ["train", "railway", "station", "dworzec", "bahnhof", "gare ", "stazione", "estacion", "centralna"]),
        ]
        return keywords.first { _, words in words.contains { text.contains($0) } }?.0
    }
}
