// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// The days of the week a stop is ridden on, as a row of round buttons.
/// Becomes a list of switches with full day names at the largest text sizes.
struct WeekdayPicker: View {
    /// Weekdays as `Calendar` numbers them: 1 is Sunday.
    @Binding var selection: Set<Int>

    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Order the days starting from the user's first day of the week.
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        if dynamicTypeSize.isAccessibilitySize {
            ForEach(order, id: \.self) { day in
                Toggle(calendar.standaloneWeekdaySymbols[day - 1], isOn: $selection[contains: day])
            }
        } else {
            HStack(spacing: 0) {
                ForEach(order, id: \.self) { day in
                    let isOn = selection.contains(day)
                    Button {
                        selection[contains: day].toggle()
                    } label: {
                        Text(calendar.veryShortStandaloneWeekdaySymbols[day - 1])
                            .font(.subheadline)
                            .bold()
                            .frame(width: 36, height: 36)
                            .background(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.tertiary), in: .circle)
                            .foregroundStyle(isOn ? AnyShapeStyle(.background) : AnyShapeStyle(.primary))
                            // The circle is the drawing; the whole cell takes the tap (44 pt high).
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(calendar.standaloneWeekdaySymbols[day - 1])
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .animation(.snappy(duration: 0.2), value: selection)
            .sensoryFeedback(.selection, trigger: selection)
        }
    }
}

extension Set {
    /// Whether the set has this member. Setting it adds or removes the member.
    fileprivate subscript(contains member: Element) -> Bool {
        get { contains(member) }
        set {
            if newValue { insert(member) } else { remove(member) }
        }
    }
}
