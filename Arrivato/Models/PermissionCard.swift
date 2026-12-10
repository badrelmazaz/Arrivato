// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation

/// Which permission the card at the top of the stop list asks for, if any.
///
/// Location comes first: without "Always" a stop is not noticed while the app
/// is closed. Notifications come next, for someone whose location is already
/// set to "Always" (in Settings, say) and who was never asked about them:
/// without notifications the alert has no way to reach the user.
enum PermissionCard: Equatable {
    case location
    case notifications

    /// - Parameter notificationsUndecided: the notification prompt has not
    ///   been answered yet. After a refusal no card is shown: iOS asks only
    ///   once, and the way back is in Settings (see `AlertReadiness`).
    static func needed(location: CLAuthorizationStatus, notificationsUndecided: Bool) -> PermissionCard? {
        if location != .authorizedAlways { return .location }
        return notificationsUndecided ? .notifications : nil
    }
}
