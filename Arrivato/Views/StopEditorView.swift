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
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var visibleRegion: MKCoordinateRegion?
    @State private var isSearchingAgain = false
    @State private var isTryingAlert = false
    @State private var didLoad = false
    @FocusState private var isNameFocused: Bool

    var body: some View {
        Form {
            Section("Stop") {
                // Wraps instead of cutting off a long name at large text sizes.
                TextField("Name", text: $name, axis: .vertical)
                    // A wrapping field with text in it no longer says what it is for.
                    .accessibilityLabel("Name")
                    .focused($isNameFocused)
                    .submitLabel(.done)
                    .onChange(of: name, endNameOnReturn)
                MapReader { proxy in
                    Map(position: $camera) {
                        UserAnnotation()
                        if let coordinate {
                            Marker(name.isEmpty ? "Stop" : name, systemImage: kind.symbolName, coordinate: coordinate)
                                .tint(kind.tint)
                            MapCircle(center: coordinate, radius: radius)
                                .foregroundStyle(kind.tint.opacity(0.2))
                        }
                    }
                    .onMapCameraChange { visibleRegion = $0.region }
                    .onTapGesture { point in
                        guard let tapped = proxy.convert(point, from: .local) else { return }
                        let isFirstPin = coordinate == nil
                        coordinate = tapped
                        // Do not leave the first pin on a view of a whole city or country.
                        if isFirstPin, (visibleRegion?.span.latitudeDelta ?? 0) > 0.05 { showStop() }
                    }
                }
                .frame(height: 260)
                .listRowInsets(EdgeInsets())
                .accessibilityLabel("Map of the stop")
                Text(coordinate == nil ? "Tap the map to place the stop." : "Tap the map to move the pin.")
                    .font(.footnote).foregroundStyle(.secondary)
                if stop != nil {
                    Button("Search for a different place", systemImage: "magnifyingglass") {
                        isSearchingAgain = true
                    }
                }
            }

            Section("Type") {
                KindPicker(selection: $kind)
            }

            Section {
                VStack(alignment: .leading) {
                    Text("Alert \(DistanceFormat.text(radius)) before the stop")
                    Slider(value: $radius, in: 150...5000, step: 50) {
                        Text("Alert distance")
                    } onEditingChanged: { isEditing in
                        if !isEditing { showStop() }
                    }
                    .accessibilityValue(DistanceFormat.text(radius))
                }
                Toggle("Enabled", isOn: $isEnabled)
            } footer: {
                Text("Use a larger distance for fast trains, and for metro lines where the signal is weak underground.")
            }

            Section("When") {
                Toggle("Only at my usual times", isOn: $usesSchedule)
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
        .onChange(of: kind) { old, new in
            // Follow the new kind's usual distance, unless the user chose their own.
            if radius == old.defaultRadius { radius = new.defaultRadius }
            showStop()
        }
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
        }
    }

    /// A name is one line: Return ends editing instead of adding a line.
    private func endNameOnReturn() {
        guard name.contains(where: \.isNewline) else { return }
        name.removeAll(where: \.isNewline)
        isNameFocused = false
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
        showStop()
    }

    /// Takes the name, position and (when known) kind of a found place.
    private func use(_ place: StopCandidate) {
        if !place.name.isEmpty { name = place.name }
        coordinate = place.coordinate
        if let found = place.kind { kind = found }
        showStop()
    }

    /// Centres the map on the stop, zoomed so the whole alert circle is visible.
    private func showStop() {
        guard let coordinate else { return }
        let span = max(radius * 3, 600)
        camera = .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: span, longitudinalMeters: span))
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
