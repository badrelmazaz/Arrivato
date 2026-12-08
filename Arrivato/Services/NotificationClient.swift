// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import UserNotifications

/// A notification the system has delivered and still shows.
struct DeliveredNotification: Equatable {
    let identifier: String
    let thread: String
    let category: String
    let date: Date
}

/// The calls the app makes to schedule and remove notifications. The app
/// talks to the system; tests use a stand-in that records the calls.
@MainActor
protocol NotificationClient {
    /// Schedules a notification. One with the same identifier is replaced.
    func add(_ request: UNNotificationRequest)
    func removePending(_ identifiers: [String])
    func removeDelivered(_ identifiers: [String])
    func delivered() async -> [DeliveredNotification]
    /// The threads of the notifications still waiting to be delivered.
    func pendingThreads() async -> Set<String>
}

/// The system's notification centre.
struct SystemNotificationClient: NotificationClient {
    private var center: UNUserNotificationCenter { .current() }

    func add(_ request: UNNotificationRequest) {
        center.add(request)
    }

    func removePending(_ identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func removeDelivered(_ identifiers: [String]) {
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    func delivered() async -> [DeliveredNotification] {
        await center.deliveredNotifications().map {
            DeliveredNotification(
                identifier: $0.request.identifier,
                thread: $0.request.content.threadIdentifier,
                category: $0.request.content.categoryIdentifier,
                date: $0.date)
        }
    }

    func pendingThreads() async -> Set<String> {
        Set(await center.pendingNotificationRequests().map(\.content.threadIdentifier))
    }
}
