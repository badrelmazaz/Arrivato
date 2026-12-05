import Foundation
import UserNotifications

/// Posts and cancels the local notifications of a ride: one heads-up when the
/// stop is coming up, then a repeating "get off now" alert.
///
/// The repeats are scheduled ahead with the system, so they still arrive if
/// iOS suspends the app in the meantime.
enum Notifier {
    static let rideCategory = "ride"
    static let gotItAction = "ride.gotIt"
    static let snoozeAction = "ride.snooze"
    static let stopIDKey = "stopID"
    static let stopNameKey = "stopName"

    /// A synthesised tone made for this app (no third-party audio). Falls
    /// back to the default sound if the file is missing.
    private static let alertSound = UNNotificationSound(named: UNNotificationSoundName("arrival-alert.caf"))

    private static var center: UNUserNotificationCenter { .current() }

    static func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Adds the "Got it" and "Snooze" buttons. Both work without opening the app.
    static func registerCategory() {
        let gotIt = UNNotificationAction(identifier: gotItAction, title: "Got it")
        let snooze = UNNotificationAction(identifier: snoozeAction, title: "Snooze 1 min")
        center.setNotificationCategories([
            UNNotificationCategory(identifier: rideCategory, actions: [gotIt, snooze], intentIdentifiers: [])
        ])
    }

    /// "The stop is coming up." `distance` is the text for how far it is, if known.
    static func postHeadsUp(stopID: UUID, name: String, distance: String?) {
        let content = rideContent(stopID: stopID, name: name)
        content.title = "\(name) is coming up"
        content.body = distance.map { "About \($0) to go. Get ready." } ?? "Get ready to get off."
        content.sound = .default
        content.relevanceScore = 0.8
        center.add(UNNotificationRequest(identifier: headsUpID(stopID), content: content, trigger: nil))
    }

    /// Schedules "get off now" at `firstAt` and then `repeats` more times,
    /// `ArrivalDecider.repeatInterval` apart. Replaces what was scheduled
    /// before for this stop.
    ///
    /// - Parameter keepFirst: leave the first alert as it is, because the
    ///   system is delivering it right now.
    static func scheduleAlerts(stopID: UUID, name: String, firstAt: Date, repeats: Int, keepFirst: Bool = false, now: Date = .now) {
        let content = rideContent(stopID: stopID, name: name)
        content.title = "Get off now: \(name)"
        content.body = "This is your stop."
        content.sound = alertSound
        content.relevanceScore = 1

        for index in stride(from: keepFirst ? 1 : 0, through: repeats, by: 1) {
            let delay = firstAt.addingTimeInterval(Double(index) * ArrivalDecider.repeatInterval).timeIntervalSince(now)
            // Nil delivers at once. Time triggers must be in the future.
            let trigger = delay < 1 ? nil : UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            center.add(UNNotificationRequest(identifier: alertID(stopID, index), content: content, trigger: trigger))
        }
        // Drop leftovers from a longer schedule.
        if repeats < ArrivalDecider.maxRepeats {
            center.removePendingNotificationRequests(withIdentifiers: ((repeats + 1)...ArrivalDecider.maxRepeats).map { alertID(stopID, $0) })
        }
    }

    /// Stops alerts that have not been delivered yet.
    static func cancelPendingAlerts(stopID: UUID) {
        center.removePendingNotificationRequests(withIdentifiers: allIDs(stopID))
    }

    /// Stops pending alerts and removes delivered ones, e.g. after "Got it".
    static func clear(stopID: UUID) {
        cancelPendingAlerts(stopID: stopID)
        center.removeDeliveredNotifications(withIdentifiers: allIDs(stopID))
    }

    /// Keeps only the newest delivered notification of a ride, so repeats do
    /// not pile up on the Lock Screen.
    static func keepOnlyLatest(stopID: UUID) async {
        let mine = await center.deliveredNotifications()
            .filter { $0.request.content.threadIdentifier == thread(stopID) }
            .sorted { $0.date < $1.date }
        let older = mine.dropLast().map(\.request.identifier)
        if !older.isEmpty { center.removeDeliveredNotifications(withIdentifiers: older) }
    }

    private static func rideContent(stopID: UUID, name: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.categoryIdentifier = rideCategory
        content.threadIdentifier = thread(stopID)
        content.userInfo = [stopIDKey: stopID.uuidString, stopNameKey: name]
        // Time Sensitive lets the alert break through Focus modes if the user allows it.
        content.interruptionLevel = .timeSensitive
        return content
    }

    private static func thread(_ stopID: UUID) -> String { "ride-\(stopID.uuidString)" }
    private static func headsUpID(_ stopID: UUID) -> String { thread(stopID) + "-headsUp" }
    private static func alertID(_ stopID: UUID, _ index: Int) -> String { thread(stopID) + "-alert-\(index)" }
    private static func allIDs(_ stopID: UUID) -> [String] {
        [headsUpID(stopID)] + (0...ArrivalDecider.maxRepeats).map { alertID(stopID, $0) }
    }
}
