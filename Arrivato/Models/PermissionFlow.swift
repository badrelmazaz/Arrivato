// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreLocation

/// Decides what the permission card's "Continue" asks for, one system prompt
/// at a time.
///
/// iOS shows a single prompt. A second request made while one is on screen
/// can be dropped without ever being shown, so notifications are only asked
/// for once the location prompt has been answered.
struct PermissionFlow: Equatable {
    enum Ask: Equatable {
        case locationWhenInUse
        /// The upgrade to "Always", which geofences need with the app closed.
        case locationAlways
        case notifications
    }

    /// True while the first location prompt is up and notifications are next.
    private(set) var notificationsWaiting = false

    /// "Continue" was tapped. The asks are made in order, each one after the
    /// previous was answered. An ask the user already answered shows nothing.
    mutating func continueTapped(location: CLAuthorizationStatus) -> [Ask] {
        if location == .notDetermined {
            notificationsWaiting = true
            return [.locationWhenInUse]
        }
        return [.notifications, .locationAlways]
    }

    /// The location permission changed or was read again. After a refusal
    /// nothing more is asked: a second prompt right then would likely be
    /// refused too, and iOS asks about notifications only once. The next
    /// "Continue" asks.
    mutating func locationChanged(to status: CLAuthorizationStatus) -> [Ask] {
        guard notificationsWaiting, status != .notDetermined else { return [] }
        notificationsWaiting = false
        let allowed = status == .authorizedWhenInUse || status == .authorizedAlways
        return allowed ? [.notifications] : []
    }
}
