import SwiftUI

extension View {
    /// Pins a screen's main action to the bottom, where a thumb reaches it
    /// one-handed, and keeps content scrolling underneath it legible.
    @ViewBuilder
    func bottomAction(@ViewBuilder _ action: () -> some View) -> some View {
        let bar = action()
            .buttonStyle(.primary)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.s)
        if #available(iOS 26, *) {
            safeAreaBar(edge: .bottom) { bar }
        } else {
            safeAreaInset(edge: .bottom) { bar.background(.bar) }
        }
    }
}
