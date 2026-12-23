// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// Icon chips for the kind of transport. Falls back to a standard picker at
/// the largest text sizes, where five chips no longer fit side by side.
struct KindPicker: View {
    @Binding var selection: TransportKind
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Picker("Type", selection: $selection) {
                ForEach(TransportKind.allCases) { kind in
                    Label(kind.displayName, systemImage: kind.symbolName).tag(kind)
                }
            }
        } else {
            HStack {
                ForEach(TransportKind.allCases) { kind in
                    let isOn = kind == selection
                    Button {
                        selection = kind
                    } label: {
                        VStack {
                            Image(systemName: kind.symbolName)
                                .font(.title3)
                                .frame(height: 26)
                            Text(kind.displayName)
                                .font(.caption)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            isOn ? AnyShapeStyle(kind.tint) : AnyShapeStyle(.fill.tertiary),
                            in: .rect(cornerRadius: 10)
                        )
                        // On the colour: white in light mode, dark in dark mode, where the colours are light.
                        .foregroundStyle(isOn ? AnyShapeStyle(.background) : AnyShapeStyle(.primary))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(kind.displayName)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .sensoryFeedback(.selection, trigger: selection)
        }
    }
}
