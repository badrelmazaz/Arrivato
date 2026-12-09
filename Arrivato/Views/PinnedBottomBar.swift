// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

extension View {
    /// Pins a control to the bottom of a scrolling screen while `isShown`. It
    /// stays above the keyboard and the content scrolls underneath it: on
    /// Liquid Glass from iOS 26, on a bar material before. When not shown
    /// nothing is added, not even an empty bar.
    @ViewBuilder
    func pinnedBottomBar(isShown: Bool, @ViewBuilder _ bar: () -> some View) -> some View {
        if #available(iOS 26, *) {
            safeAreaBar(edge: .bottom) {
                if isShown {
                    bar()
                        .buttonStyle(.glass)
                        .padding(.bottom)
                }
            }
        } else {
            safeAreaInset(edge: .bottom) {
                if isShown {
                    bar()
                        .buttonStyle(.bordered)
                        .padding(.vertical)
                        .frame(maxWidth: .infinity)
                        .background(.bar)
                }
            }
        }
    }
}
