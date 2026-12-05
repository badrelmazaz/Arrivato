import SwiftUI
import SwiftData
import MapKit

/// Create or edit a stop: pick the place on the map, choose the alert
/// distance, and optionally limit alerts to the usual riding times.
struct StopEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let stop: Stop?

    @State private var name = ""
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var radius = 400.0
    @State private var isEnabled = true
    @State private var usesSchedule = false
    @State private var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    @State private var start = Self.date(minutes: 7 * 60)
    @State private var end = Self.date(minutes: 9 * 60)
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)

    var body: some View {
        NavigationStack {
            Form {
                Section("Stop") {
                    TextField("Name, e.g. Central Station", text: $name)
                    MapReader { proxy in
                        Map(position: $camera) {
                            UserAnnotation()
                            if let coordinate {
                                Marker(name.isEmpty ? "Stop" : name, systemImage: "tram.fill", coordinate: coordinate)
                                MapCircle(center: coordinate, radius: radius)
                                    .foregroundStyle(.tint.opacity(0.2))
                            }
                        }
                        .onTapGesture { point in
                            coordinate = proxy.convert(point, from: .local)
                        }
                    }
                    .frame(height: 260)
                    .listRowInsets(EdgeInsets())
                    Text("Tap the map to place the stop.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section {
                    VStack(alignment: .leading) {
                        Text("Alert \(Int(radius)) m before the stop")
                        Slider(value: $radius, in: 150...2000, step: 50)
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
            }
            .navigationTitle(stop == nil ? "New stop" : "Edit stop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || coordinate == nil)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard let stop else { return }
        name = stop.name
        coordinate = stop.coordinate
        radius = stop.radius
        isEnabled = stop.isEnabled
        usesSchedule = stop.usesSchedule
        weekdays = Set(stop.weekdays)
        start = Self.date(minutes: stop.startMinute)
        end = Self.date(minutes: stop.endMinute)
        camera = .region(MKCoordinateRegion(center: stop.coordinate,
                                            latitudinalMeters: stop.radius * 5,
                                            longitudinalMeters: stop.radius * 5))
    }

    private func save() {
        guard let coordinate else { return }
        let target = stop ?? Stop(name: name, coordinate: coordinate)
        if stop == nil { context.insert(target) }
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.coordinate = coordinate
        target.radius = radius
        target.isEnabled = isEnabled
        target.usesSchedule = usesSchedule
        target.weekdays = weekdays.sorted()
        target.startMinute = Self.minutes(of: start)
        target.endMinute = Self.minutes(of: end)
        dismiss()
    }

    private static func date(minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
    }

    private static func minutes(of date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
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
