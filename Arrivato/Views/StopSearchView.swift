// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import MapKit
import SwiftUI

/// Find a stop or station by name. Suggestions appear while typing; pressing
/// Return runs a full search. Used to start a new stop and to pick a different
/// place for an existing one.
struct StopSearchView: View {
    /// Places near this region are listed first.
    var nearby: MKCoordinateRegion?
    /// Asks for the location, when that was not done yet. Shows a row offering it.
    var onAllowLocation: (() -> Void)?
    var onPick: (StopCandidate) -> Void
    /// Shows a "Choose on the map" row when set.
    var onChooseOnMap: (() -> Void)?

    @State private var search = StopSearch()
    @State private var query = ""
    @FocusState private var isFieldFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        List {
            Section {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    TextField("Search for a stop or station", text: $query)
                        .focused($isFieldFocused)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                        .onSubmit { Task { await search.searchAll() } }
                        .accessibilityAddTraits(.isSearchField)
                    if !query.isEmpty {
                        Button {
                            query = ""
                            isFieldFocused = true
                        } label: {
                            Label("Clear text", systemImage: "xmark.circle.fill")
                                .labelStyle(.iconOnly)
                                // A small drawing with a full-size place to tap.
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }
                }
                if let onChooseOnMap, !pinsChooseOnMap {
                    Button(action: onChooseOnMap) {
                        Label("Choose on the map", systemImage: "mappin.and.ellipse")
                    }
                }
            }
            if search.isSearching {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Searching…").foregroundStyle(.secondary)
                }
            }
            content
        }
        // Pinned above the keyboard, so it is in reach however long the results are.
        .pinnedBottomBar(isShown: onChooseOnMap != nil && pinsChooseOnMap) {
            if let onChooseOnMap {
                Button(action: onChooseOnMap) {
                    Label("Choose on the map", systemImage: "mappin.and.ellipse")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .padding(.horizontal)
            }
        }
        .onChange(of: query) { _, text in search.update(query: text) }
        .onChange(of: nearby?.center.latitude) { search.prefer(nearby) }
        .onAppear {
            search.prefer(nearby)
            isFieldFocused = true
        }
    }

    @ViewBuilder private var content: some View {
        if trimmedQuery.isEmpty {
            Text(hint)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .listRowBackground(Color.clear)
            if let onAllowLocation {
                Section {
                    Button("Show stops near me first", systemImage: "location.fill", action: onAllowLocation)
                } footer: {
                    Text("When you search, Apple Maps gets the words you type and the rough area you are in.")
                }
            }
        } else if search.failed {
            ContentUnavailableView {
                Label("Search isn't available", systemImage: "wifi.slash")
            } description: {
                Text("Check your internet connection and try again, or choose the place on the map.")
            } actions: {
                Button("Try again") {
                    search.update(query: query)
                    Task { await search.searchAll() }
                }
            }
        } else if let results = search.results {
            if search.resultsAreTransit {
                placesSection("Stops and stations", results)
            } else {
                // No stop matched the full search: keep the stop suggestions
                // if there are any, and offer other places below them.
                if search.suggestionsAreTransit { suggestionsSection }
                if results.isEmpty && !hasTransitSuggestions {
                    ContentUnavailableView.search(text: trimmedQuery)
                } else {
                    placesSection("Other places", results)
                }
            }
        } else if search.suggestions.isEmpty {
            if search.suggestionsReady {
                ContentUnavailableView.search(text: trimmedQuery)
            }
        } else {
            suggestionsSection
        }
    }

    /// At the largest text sizes a pinned button would leave too little room
    /// between the search field and the keyboard. It is then a row right
    /// under the search field, ahead of the results.
    private var pinsChooseOnMap: Bool { !dynamicTypeSize.isAccessibilitySize }

    private var hint: LocalizedStringResource {
        if onChooseOnMap == nil {
            "Type the name of the stop where you get off, as it is written on the sign at the stop."
        } else {
            "Type the name of the stop where you get off, as it is written on the sign at the stop. If search can't find it, choose the place on the map."
        }
    }

    private var hasTransitSuggestions: Bool {
        search.suggestionsAreTransit && !search.suggestions.isEmpty
    }

    @ViewBuilder private var suggestionsSection: some View {
        if !search.suggestions.isEmpty {
            Section {
                ForEach(search.suggestions) { suggestion in
                    let kind = search.suggestionsAreTransit ? TransportKind.guess(from: suggestion.title) : nil
                    PlaceRow(title: suggestion.title, subtitle: suggestion.subtitle, kind: kind) {
                        Task {
                            if let place = await search.resolve(suggestion) { onPick(place) }
                        }
                    }
                }
            } header: {
                Text(search.suggestionsAreTransit ? "Stops and stations" : "Other places")
            } footer: {
                if !search.suggestionsAreTransit {
                    Text("No public transport stop matched. Try the name written on the sign at the stop.")
                }
            }
        }
    }

    @ViewBuilder private func placesSection(_ title: String, _ places: [StopCandidate]) -> some View {
        if !places.isEmpty {
            Section(title) {
                ForEach(places) { place in
                    PlaceRow(title: place.name, subtitle: place.subtitle, kind: place.kind) { onPick(place) }
                }
            }
        }
    }
}

private struct PlaceRow: View {
    let title: String
    let subtitle: String
    let kind: TransportKind?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    // Explicit colours: inside a button, .primary would be the tint.
                    Text(title).foregroundStyle(Color.primary)
                    if !subtitle.isEmpty {
                        Text(subtitle).font(.subheadline).foregroundStyle(Color.secondary)
                    }
                }
            } icon: {
                KindBadge(kind: kind ?? .other)
            }
        }
    }
}
