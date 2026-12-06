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

    var body: some View {
        Form {
            Section("Stop") {
                TextField("Name", text: $name)
                MapReader { proxy in
                    Map(position: $camera) {
                        UserAnnotation()
                        if let coordinate {
                            Marker(name.isEmpty ? "Stop" : name, systemImage: kind.symbolName, coordinate: coordinate)
                            MapCircle(center: coordinate, radius: radius)
                                .foregroundStyle(.tint.opacity(0.2))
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

/// Icon chips for the kind of transport. Falls back to a standard picker at
/// the largest text sizes, where five chips no longer fit side by side.
private struct KindPicker: View {
    @Binding var selection: TransportKind
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Picker("Type", selection: $selection) {
                ForEach(TransportKind.allCases) { kind in
                    Label(kind.displayName, systemImage: kind.symbolName).tag(kind)
                }
            }
        } else {
            HStack(spacing: 8) {
                ForEach(TransportKind.allCases) { kind in
                    let isOn = kind == selection
                    Button {
                        selection = kind
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: kind.symbolName)
                                .font(.title3)
                                .frame(height: 26)
                            Text(kind.displayName)
                                .font(.caption)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            isOn ? Color.accentColor : Color.secondary.opacity(0.15),
                            in: RoundedRectangle(cornerRadius: 10)
                        )
                        .foregroundStyle(isOn ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(kind.displayName)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
    }
}

private struct WeekdayPicker: View {
    @Binding var selection: Set<Int>

    var body: some View {
        let calendar = Calendar.current
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        // Order the days starting from the user's first day of the week.
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        HStack {
            ForEach(order, id: \.self) { day in
                let isOn = selection.contains(day)
                Button {
                    if isOn { selection.remove(day) } else { selection.insert(day) }
                } label: {
                    Text(symbols[day - 1])
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(isOn ? Color.accentColor : Color.secondary.opacity(0.15), in: Circle())
                        .foregroundStyle(isOn ? .white : .primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(calendar.weekdaySymbols[day - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}
