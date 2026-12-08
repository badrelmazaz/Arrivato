// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import MapKit
import Observation

/// A place that could become a stop: a search result, or an empty start for
/// placing the pin by hand.
struct StopCandidate: Identifiable, Hashable {
    let id = UUID()
    var name = ""
    var subtitle = ""
    var latitude: Double?
    var longitude: Double?
    var kind: TransportKind?

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return .init(latitude: latitude, longitude: longitude)
    }
}

extension StopCandidate {
    init(_ item: MKMapItem) {
        let name = item.name ?? ""
        let address = item.placemark.title ?? ""
        // Only guess the kind for public transport places: a hotel called
        // "Central Station Hostel" is not a train station.
        let isTransit = item.pointOfInterestCategory == .publicTransport
        self.init(
            name: name,
            subtitle: address == name ? "" : address,
            latitude: item.placemark.coordinate.latitude,
            longitude: item.placemark.coordinate.longitude,
            kind: isTransit ? TransportKind.guess(from: name) : nil)
    }
}

/// Finds stops and stations by name with Apple Maps search (MapKit). No
/// account, key or third-party service is involved.
///
/// Public transport places are preferred. When none match, other places are
/// offered instead so the user is never stuck.
@Observable
@MainActor
final class StopSearch: NSObject, MKLocalSearchCompleterDelegate {
    struct Suggestion: Identifiable {
        let id = UUID()
        let completion: MKLocalSearchCompletion
        var title: String { completion.title }
        var subtitle: String { completion.subtitle }
    }

    /// As-you-type suggestions for the current text.
    private(set) var suggestions: [Suggestion] = []
    /// False when no public transport place matched and `suggestions` holds other places.
    private(set) var suggestionsAreTransit = true
    /// True once Apple Maps has answered for the current text, even with nothing.
    private(set) var suggestionsReady = false
    /// Places from a full search. Nil until one has run for the current text.
    private(set) var results: [StopCandidate]?
    /// False when no public transport place matched and `results` holds other places.
    private(set) var resultsAreTransit = true
    private(set) var isSearching = false
    /// True when Apple Maps could not be reached, e.g. offline.
    private(set) var failed = false

    private static let transitFilter = MKPointOfInterestFilter(including: [.publicTransport])
    private static let maxSuggestions = 12

    @ObservationIgnored private let transitCompleter = MKLocalSearchCompleter()
    @ObservationIgnored private let anyCompleter = MKLocalSearchCompleter()
    @ObservationIgnored private var transitAnswered = false
    @ObservationIgnored private var anyAnswered = false
    @ObservationIgnored private var transitFailed = false
    @ObservationIgnored private var anyFailed = false
    @ObservationIgnored private var query = ""
    @ObservationIgnored private var region: MKCoordinateRegion?

    override init() {
        super.init()
        transitCompleter.resultTypes = .pointOfInterest
        transitCompleter.pointOfInterestFilter = Self.transitFilter
        anyCompleter.resultTypes = [.pointOfInterest, .address]
        transitCompleter.delegate = self
        anyCompleter.delegate = self
    }

    /// Ranks places near this region first. Places elsewhere are still found.
    func prefer(_ region: MKCoordinateRegion?) {
        self.region = region
        guard let region else { return }
        transitCompleter.region = region
        anyCompleter.region = region
    }

    /// Call whenever the search text changes.
    func update(query text: String) {
        query = text.trimmingCharacters(in: .whitespaces)
        results = nil
        isSearching = false
        failed = false
        suggestionsReady = false
        transitAnswered = false
        anyAnswered = false
        transitFailed = false
        anyFailed = false
        guard !query.isEmpty else {
            transitCompleter.cancel()
            anyCompleter.cancel()
            suggestions = []
            return
        }
        #if DEBUG
            if UITestMode.isOn {
                showTestPlaces()
                return
            }
        #endif
        transitCompleter.queryFragment = query
        anyCompleter.queryFragment = query
    }

    /// Runs a full search for the current text, e.g. when Return is pressed.
    func searchAll() async {
        guard !query.isEmpty else { return }
        #if DEBUG
            if UITestMode.isOn {
                showTestPlaces()
                return
            }
        #endif
        let text = query
        let transit = MKLocalSearch.Request()
        transit.naturalLanguageQuery = text
        transit.resultTypes = .pointOfInterest
        transit.pointOfInterestFilter = Self.transitFilter

        guard var found = await places(for: transit, text: text) else { return }
        resultsAreTransit = !found.isEmpty
        if found.isEmpty {
            let any = MKLocalSearch.Request()
            any.naturalLanguageQuery = text
            guard let other = await places(for: any, text: text) else { return }
            found = other
        }
        results = found
    }

    #if DEBUG
        /// Answers from a fixed list instead of Apple Maps. UI tests only.
        private func showTestPlaces() {
            suggestions = []
            suggestionsReady = true
            let found = UITestMode.places(matching: query)
            resultsAreTransit = !found.isEmpty
            results = found
        }
    #endif

    /// Looks up the place behind a suggestion. Returns nil when the lookup
    /// failed (see `failed`) or matched several places, which are then
    /// offered in `results`.
    func resolve(_ suggestion: Suggestion) async -> StopCandidate? {
        let request = MKLocalSearch.Request(completion: suggestion.completion)
        guard let found = await places(for: request, text: query) else { return nil }
        if found.count == 1 { return found[0] }
        resultsAreTransit = suggestionsAreTransit
        results = found
        return nil
    }

    /// Nil when the search failed or the text changed while it was running.
    private func places(for request: MKLocalSearch.Request, text: String) async -> [StopCandidate]? {
        if let region { request.region = region }
        isSearching = true
        failed = false
        var found: [StopCandidate]?
        var searchFailed = false
        do {
            found = try await MKLocalSearch(request: request).start().mapItems.map(StopCandidate.init)
        } catch let error as MKError where error.code == .placemarkNotFound {
            found = []  // MapKit reports "no match" as an error.
        } catch {
            searchFailed = true
        }
        guard text == query else { return nil }
        isSearching = false
        failed = searchFailed
        return found
    }

    // MARK: MKLocalSearchCompleterDelegate

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let isTransit = completer.pointOfInterestFilter != nil
        Task { @MainActor in completerAnswered(isTransit: isTransit, failed: false) }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        let isTransit = completer.pointOfInterestFilter != nil
        Task { @MainActor in completerAnswered(isTransit: isTransit, failed: true) }
    }

    private func completerAnswered(isTransit: Bool, failed completerFailed: Bool) {
        guard !query.isEmpty else { return }
        if isTransit {
            transitAnswered = true
            transitFailed = completerFailed
        } else {
            anyAnswered = true
            anyFailed = completerFailed
        }
        let transit = transitFailed ? [] : transitCompleter.results
        if !transit.isEmpty {
            suggestionsAreTransit = true
            suggestionsReady = true
            suggestions = transit.prefix(Self.maxSuggestions).map { Suggestion(completion: $0) }
        } else if transitAnswered {
            // Only fall back once the public transport search has answered,
            // so other places do not flash up first.
            suggestionsAreTransit = false
            suggestionsReady = anyAnswered
            let other = anyFailed ? [] : anyCompleter.results
            suggestions = other.prefix(Self.maxSuggestions).map { Suggestion(completion: $0) }
        }
        if results == nil {
            failed = transitFailed && anyFailed
        }
    }
}
