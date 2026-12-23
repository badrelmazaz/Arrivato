// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import MapKit
import SwiftData
import SwiftUI

/// The details of a stop: its name and place on the map, the kind of
/// transport, the alert distance, and optionally the usual riding times.
struct StopEditorView: View {
    @Environment(\.modelContext) private var context

    /// The stop being edited, or nil for a new one.
    let stop: Stop?
    /// Where a new stop starts from: a search result, or empty to place the pin by hand.
    var place = StopCandidate()
    /// Called after saving or cancelling.
    let onDone: () -> Void

    @State private var name = ""
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var kind = TransportKind.other
    @State private var radius = TransportKind.other.defaultRadius
    @State private var isEnabled = true
    @State private var usesSchedule = false
    @State private var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    @State private var start = Self.date(minutes: 7 * 60)
    @State private var end = Self.date(minutes: 9 * 60)
    @State private var visibleRegion: MKCoordinateRegion?
    @State private var isSearchingAgain = false
    @State private var isTryingAlert = false
    @State private var didLoad = false
    @FocusState private var isNameFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Gives way to the keyboard while the name is typed, and to very large text.
    private var mapHeight: CGFloat {
        if isNameFocused { 180 } else if dynamicTypeSize.isAccessibilitySize { 240 } else { 320 }
    }

    var body: some View {
        // The map stays in view while the details under it are changed.
        VStack(spacing: 0) {
            ZStack {
                // Only once the stop is loaded, so that the map opens on it.
                if didLoad {
                    StopMap(coordinate: $coordinate, visibleRegion: $visibleRegion, kind: kind, radius: radius)
                } else {
                    Color(.systemGroupedBackground)
                }
            }
            .containerRelativeFrame(.vertical) { screen, _ in min(mapHeight, screen * 0.42) }
            Form {
                Section {
                    // Wraps instead of cutting off a long name at large text sizes.
                    TextField("Name", text: $name, axis: .vertical)
                        .font(.title3.bold())
                        // A wrapping field with text in it no longer says what it is for.
                        .accessibilityLabel("Name")
                        .focused($isNameFocused)
                        .submitLabel(.done)
                        .onChange(of: name, endNameOnReturn)
                    KindPicker(selection: Binding(get: { kind }, set: choose))
                    if stop != nil {
                        Button("Search for a different place", systemImage: "magnifyingglass") {
                            isSearchingAgain = true
                        }
                    }
                }

                Section {
                    DistanceControl(radius: $radius, kind: kind)
                    Toggle("Enabled", isOn: $isEnabled)
                } header: {
                    Text("Alert me")
                } footer: {
                    Text(
                        "Use a larger distance for fast trains, and for metro lines where the signal is weak underground.")
                }

                Section("When") {
                    Toggle("Only at my usual times", isOn: $usesSchedule.animation())
                    if usesSchedule {
                        WeekdayPicker(selection: $weekdays)
                        DatePicker("From", selection: $start, displayedComponents: .hourAndMinute)
                        DatePicker("Until", selection: $end, displayedComponents: .hourAndMinute)
                    }
                }

                Section {
                    Button("Test alert", systemImage: "bell.badge") { isTryingAlert = true }
                } footer: {
                    Text("See and hear this stop's alert without travelling.")
                }
            }
        }
        .animation(.smooth(duration: 0.3), value: isNameFocused)
        .ignoresSafeArea(edges: .top)
        // The map runs up behind the buttons, without a bar or a title on it.
        .clearTopEdge()
        .navigationTitle(stop == nil ? "New stop" : "Edit stop")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if stop != nil {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onDone) }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || coordinate == nil)
            }
        }
        .onAppear(perform: load)
        .sheet(isPresented: $isTryingAlert) {
            AlertDemoView(stopName: name, kind: kind)
        }
        .sheet(isPresented: $isSearchingAgain) {
            NavigationStack {
                StopSearchView(
                    nearby: visibleRegion,
                    onPick: { found in
                        use(found)
                        isSearchingAgain = false
                    }
                )
                .navigationTitle("Find the stop")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { isSearchingAgain = false }
                    }
                }
            }
            .alertsOnTop()
        }
        .alertsOnTop(isCovered: isTryingAlert || isSearchingAgain)
    }

    /// A name is one line: Return ends editing instead of adding a line.
    private func endNameOnReturn() {
        guard name.contains(where: \.isNewline) else { return }
        name.removeAll(where: \.isNewline)
        isNameFocused = false
    }

    /// Follows the new kind's usual distance, unless the user chose their own.
    /// Not done when a saved stop is loaded: its distance is the one saved.
    private func choose(_ new: TransportKind) {
        if radius == kind.defaultRadius { radius = new.defaultRadius }
        kind = new
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        guard let stop else {
            use(place)
            return
        }
        name = stop.name
        coordinate = stop.coordinate
        kind = stop.kind
        radius = stop.radius
        isEnabled = stop.isEnabled
        usesSchedule = stop.usesSchedule
        weekdays = Set(stop.weekdays)
        start = Self.date(minutes: stop.startMinute)
        end = Self.date(minutes: stop.endMinute)
    }

    /// Takes the name, position and (when known) kind of a found place.
    private func use(_ place: StopCandidate) {
        if !place.name.isEmpty { name = place.name }
        coordinate = place.coordinate
        if let found = place.kind { choose(found) }
    }

    private func save() {
        guard let coordinate else { return }
        let target = stop ?? Stop(name: name, coordinate: coordinate)
        if stop == nil { context.insert(target) }
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.coordinate = coordinate
        target.kind = kind
        target.radius = radius
        target.isEnabled = isEnabled
        target.usesSchedule = usesSchedule
        target.weekdays = weekdays.sorted()
        target.startMinute = Self.minutes(of: start)
        target.endMinute = Self.minutes(of: end)
        onDone()
    }

    private static func date(minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
    }

    private static func minutes(of date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}

extension View {
    /// No bar behind the navigation buttons, and no blur from iOS 26.
    @ViewBuilder
    fileprivate func clearTopEdge() -> some View {
        if #available(iOS 26, *) {
            scrollEdgeEffectHidden(true, for: .top)
                .toolbar(removing: .title)
        } else {
            toolbarBackground(.hidden, for: .navigationBar)
        }
    }
}
