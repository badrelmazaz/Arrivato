// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

extension View {
    /// Pins a control to the bottom of a scrolling screen. It stays above the
    /// keyboard and the content scrolls underneath it: on Liquid Glass from
    /// iOS 26, on a bar material before.
    @ViewBuilder
    func pinnedBottomBar(@ViewBuilder _ bar: () -> some View) -> some View {
        if #available(iOS 26, *) {
            safeAreaBar(edge: .bottom) {
                bar()
                    .buttonStyle(.glass)
                    .padding(.bottom)
            }
        } else {
            safeAreaInset(edge: .bottom) {
                bar()
                    .buttonStyle(.bordered)
                    .padding(.vertical)
                    .background(.bar)
            }
        }
    }
}
