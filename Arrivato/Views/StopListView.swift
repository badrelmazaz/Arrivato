import SwiftUI
import SwiftData
import CoreLocation

struct StopListView: View {
    @Environment(\.modelContext) private var context
    @Environment(StopMonitor.self) private var monitor
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Stop.name) private var stops: [Stop]
    @State private var editing: Stop?
    @State private var isAdding = false

    var body: some View {
        NavigationStack {
            List {
                if monitor.authorization != .authorizedAlways {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Allow location \"Always\"")
                                .font(.headline)
                            Text("Arrivato can only warn you with the app closed if location access is set to Always. Your location never leaves this phone.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Button("Continue") { Task { await monitor.requestPermissions() } }
                                .buttonStyle(.borderedProminent)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    ForEach(stops) { stop in
                        Button { editing = stop } label: { StopRow(stop: stop) }
                            .tint(.primary)
                    }
                    .onDelete(perform: delete)
                } footer: {
                    if stops.filter(\.isEnabled).count > StopMonitor.maxRegions {
                        Text("iOS can watch at most \(StopMonitor.maxRegions) stops at once. Only the first \(StopMonitor.maxRegions) enabled stops are active.")
                    }
                }
            }
            .overlay {
                if stops.isEmpty {
                    ContentUnavailableView("No stops yet",
                                           systemImage: "tram.fill",
                                           description: Text("Add the stop where you get off and Arrivato will remind you when you get close."))
                }
            }
            .navigationTitle("Arrivato")
            .toolbar {
                Button("Add stop", systemImage: "plus") { isAdding = true }
            }
            .sheet(isPresented: $isAdding, onDismiss: resync) {
                StopEditorView(stop: nil)
            }
            .sheet(item: $editing, onDismiss: resync) { stop in
                StopEditorView(stop: stop)
            }
            .onChange(of: scenePhase) { _, phase in
                // The permission may have been changed in Settings meanwhile.
                if phase == .active { monitor.refreshAuthorization() }
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets { context.delete(stops[index]) }
        resync()
    }

    private func resync() {
        try? context.save()
        Task { await monitor.sync() }
    }
}

private struct StopRow: View {
    let stop: Stop

    var body: some View {
        HStack {
            Image(systemName: stop.isEnabled ? "bell.fill" : "bell.slash")
                .foregroundStyle(stop.isEnabled ? Color.accentColor : .secondary)
            VStack(alignment: .leading) {
                Text(stop.name).font(.body)
                Text(summary).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var summary: String {
        let distance = "\(Int(stop.radius)) m before"
        guard stop.usesSchedule else { return "\(distance) · any time" }
        return "\(distance) · \(ScheduleFormat.time(stop.startMinute)) to \(ScheduleFormat.time(stop.endMinute))"
    }
}

enum ScheduleFormat {
    static func time(_ minutes: Int) -> String {
        let date = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }
}
