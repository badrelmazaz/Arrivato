// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import UIKit
import UserNotifications

/// What has to be switched on for the alert to reach the user, as plain
/// values, and the checklist shown from them.
struct AlertReadiness: Equatable {
    var notificationsAllowed = false
    /// The user has not been asked about notifications yet.
    var notificationsUndecided = false
    var soundOn = false
    var timeSensitiveOn = false
    var showsOnLockScreen = false
    var showsBanners = false
    var locationAlways = false
    var locationPrecise = false
    var backgroundRefreshOn = false
    /// False where geofences are unsupported, e.g. in the iOS Simulator.
    var canWatchStops = false

    /// Where the user can put a warning right.
    enum Fix: Equatable { case none, notificationSettings, appSettings }

    struct Row: Identifiable, Equatable {
        let id: String
        let isOK: Bool
        let title: String
        /// One line on why it matters. Nil when all is well.
        var detail: String?
        var fix = Fix.none
    }

    var rows: [Row] {
        var rows: [Row] = []

        if notificationsAllowed {
            rows.append(Row(id: "notifications", isOK: true, title: "Notifications are allowed"))
            rows.append(
                soundOn
                    ? Row(id: "sound", isOK: true, title: "Sound is on")
                    : Row(
                        id: "sound", isOK: false, title: "Sound is off",
                        detail: "The alert would arrive silently.", fix: .notificationSettings))
            rows.append(
                timeSensitiveOn
                    ? Row(id: "timeSensitive", isOK: true, title: "Time Sensitive is allowed")
                    : Row(
                        id: "timeSensitive", isOK: false, title: "Time Sensitive is off",
                        detail: "A Focus could hold the alert back.", fix: .notificationSettings))
            rows.append(
                showsOnLockScreen && showsBanners
                    ? Row(id: "delivery", isOK: true, title: "Shows on the Lock Screen and as a banner")
                    : Row(
                        id: "delivery", isOK: false, title: "Lock Screen or banners are off",
                        detail: "You might not see the alert when it arrives.", fix: .notificationSettings))
        } else if notificationsUndecided {
            rows.append(
                Row(
                    id: "notifications", isOK: false, title: "Notifications are not allowed yet",
                    detail: "Arrivato asks when you start the test."))
        } else {
            rows.append(
                Row(
                    id: "notifications", isOK: false, title: "Notifications are off",
                    detail: "Without them Arrivato cannot alert you.", fix: .notificationSettings))
        }

        rows.append(
            locationAlways
                ? Row(id: "locationAlways", isOK: true, title: "Location is set to Always")
                : Row(
                    id: "locationAlways", isOK: false, title: "Location is not set to Always",
                    detail: "Arrivato can only notice your stop with the app closed if it is.", fix: .appSettings))
        rows.append(
            locationPrecise
                ? Row(id: "locationPrecise", isOK: true, title: "Precise Location is on")
                : Row(
                    id: "locationPrecise", isOK: false, title: "Precise Location is off",
                    detail: "The alert could come too early or too late.", fix: .appSettings))
        rows.append(
            backgroundRefreshOn
                ? Row(id: "backgroundRefresh", isOK: true, title: "Background App Refresh is on")
                : Row(
                    id: "backgroundRefresh", isOK: false, title: "Background App Refresh is off",
                    detail: "iOS might not wake Arrivato at your stop.", fix: .appSettings))
        rows.append(
            canWatchStops
                ? Row(id: "watching", isOK: true, title: "This device can watch stops")
                : Row(
                    id: "watching", isOK: false, title: "This device cannot watch stops",
                    detail: "The iOS Simulator cannot notice arriving at a stop. Real alerts need an iPhone."))
        return rows
    }

    var warnings: [Row] { rows.filter { !$0.isOK } }
}

extension AlertReadiness {
    /// Reads the current state from the system.
    @MainActor
    static func current(monitor: StopMonitor) async -> AlertReadiness {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return AlertReadiness(
            notificationsAllowed: [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus),
            notificationsUndecided: settings.authorizationStatus == .notDetermined,
            soundOn: settings.soundSetting == .enabled,
            timeSensitiveOn: settings.timeSensitiveSetting == .enabled,
            showsOnLockScreen: settings.lockScreenSetting == .enabled,
            showsBanners: settings.alertSetting == .enabled,
            locationAlways: monitor.authorization == .authorizedAlways,
            locationPrecise: monitor.isLocationPrecise,
            // "Restricted" cannot be changed by the user, so Apple asks not to warn about it.
            backgroundRefreshOn: UIApplication.shared.backgroundRefreshStatus != .denied,
            canWatchStops: StopMonitor.canWatchStops)
    }
}
