import UserNotifications

enum Notifier {
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func notifyArrival(stopName: String) {
        let content = UNMutableNotificationContent()
        content.title = "Your stop is next: \(stopName)"
        content.body = "Get ready to get off."
        content.sound = .default
        // Time Sensitive lets the alert break through Focus modes if the user allows it.
        content.interruptionLevel = .timeSensitive
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
