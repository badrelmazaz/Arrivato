// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation
import Foundation
import SwiftData

/// A stop the user wants to be reminded about. Stored only on the device.
@Model
final class Stop {
    var id: UUID = UUID()
    var name: String = ""
    var latitude: Double = 0
    var longitude: Double = 0
    /// Distance in metres at which the alert fires. Larger = earlier warning.
    var radius: Double = 400
    var isEnabled: Bool = true
    /// Raw value of `kind`. Stored as text with a default so that older saved
    /// stops, which have no kind, open as "other".
    var kindRaw: String = TransportKind.other.rawValue

    /// When false, the stop alerts at any time.
    var usesSchedule: Bool = false
    /// Weekdays as Calendar numbers: 1 = Sunday ... 7 = Saturday.
    var weekdays: [Int] = [2, 3, 4, 5, 6]
    /// Minutes after midnight. A window may cross midnight (e.g. 22:00 to 01:00).
    var startMinute: Int = 7 * 60
    var endMinute: Int = 9 * 60

    var lastNotifiedAt: Date?

    init(name: String, coordinate: CLLocationCoordinate2D, radius: Double = 400, kind: TransportKind = .other) {
        self.name = name
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
        self.radius = radius
        self.kindRaw = kind.rawValue
    }

    var kind: TransportKind {
        get { TransportKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var coordinate: CLLocationCoordinate2D {
        get { .init(latitude: latitude, longitude: longitude) }
        set {
            latitude = newValue.latitude
            longitude = newValue.longitude
        }
    }

    /// True if an alert is allowed at `date` under this stop's schedule.
    func isActive(at date: Date, calendar: Calendar = .current) -> Bool {
        guard isEnabled else { return false }
        guard usesSchedule else { return true }
        let parts = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let weekday = parts.weekday else { return false }
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)

        if startMinute <= endMinute {
            return weekdays.contains(weekday) && (startMinute...endMinute).contains(minute)
        }
        // Window crosses midnight: the part after midnight belongs to the previous day.
        if minute >= startMinute { return weekdays.contains(weekday) }
        if minute <= endMinute {
            let previous = weekday == 1 ? 7 : weekday - 1
            return weekdays.contains(previous)
        }
        return false
    }

    /// Minutes before its usual times in which coming near a stop already
    /// counts: about what a tram needs from the edge of the widest circle.
    static let earlyEntryMinutes = 10

    /// True if coming near the stop at `date` should alert: inside its usual
    /// times, or so shortly before that they may have begun on arrival. iOS
    /// reports the entry only once, so there is no second chance at that time.
    func alertsOnEntry(at date: Date, calendar: Calendar = .current) -> Bool {
        // Every minute is checked: the usual times may be shorter than the lead.
        (0...Self.earlyEntryMinutes).contains {
            isActive(at: date.addingTimeInterval(Double($0) * 60), calendar: calendar)
        }
    }

    /// The last minute an alert is allowed, counted from `date`. Nil if there
    /// is no end within a day, or if no alert is allowed at `date`.
    func activeUntil(from date: Date, calendar: Calendar = .current) -> Date? {
        guard usesSchedule, isActive(at: date, calendar: calendar) else { return nil }
        let endTime = DateComponents(hour: endMinute / 60, minute: endMinute % 60)
        var moment = date
        while moment.timeIntervalSince(date) < 24 * 60 * 60 {
            // From just before this minute, which may itself be the last one.
            guard let minute = calendar.dateInterval(of: .minute, for: moment)?.start,
                let end = calendar.nextDate(after: minute.addingTimeInterval(-1), matching: endTime, matchingPolicy: .nextTime)
            else { return nil }
            // One window may run straight into the next, e.g. all day, every day.
            moment = end.addingTimeInterval(60)
            if !isActive(at: moment, calendar: calendar) {
                return end.timeIntervalSince(date) < 24 * 60 * 60 ? end : nil
            }
        }
        return nil
    }
}
