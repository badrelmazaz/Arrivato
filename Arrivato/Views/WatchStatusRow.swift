// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// The answer to "can I doze off?", at the top of the stop list.
struct WatchStatusRow: View {
    let status: WatchStatus
    let onFix: (AlertReadiness.Fix) -> Void

    var body: some View {
        switch status {
        case .ready(let stops, let until):
            NoticeRow(
                title: until.map { "You can doze off until \($0, format: .dateTime.hour().minute())" }
                    ?? "You can doze off",
                message: "Arrivato is watching ^[\(stops) stop](inflect: true).",
                systemImage: "moon.zzz.fill")
        case .allOff:
            NoticeRow(
                title: "All stops are off",
                message: "Switch on the stop you are riding to.",
                systemImage: "bell.slash.fill",
                tint: .secondary)
        case .outsideTimes:
            NoticeRow(
                title: "No alert at this time",
                message: "It is outside the usual times of your stops. Tap a stop to change them.",
                systemImage: "clock.badge.xmark",
                tint: Color(.statusWarning))
        case .problem(let row):
            VStack(alignment: .leading) {
                NoticeRow(
                    title: "\(row.title)",
                    message: "\(row.detail ?? "")",
                    systemImage: "exclamationmark.triangle.fill",
                    tint: Color(.statusWarning))
                if row.fix != .none {
                    Button("Open Settings") { onFix(row.fix) }
                        .buttonStyle(.bordered)
                }
            }
        }
    }
}
