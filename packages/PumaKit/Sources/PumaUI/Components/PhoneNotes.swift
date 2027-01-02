import SwiftUI

extension View {
    /// A page that shows its own header: no bar over it, and its navigation title names the way back to it.
    @ViewBuilder public func barHidden() -> some View {
        #if os(iOS)
        toolbar(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }
}
