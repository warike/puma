import SwiftUI

/// A round button in the bar of a phone's page: its glyph, and the name VoiceOver reads.
public struct BarButton {
    let symbol: String
    let name: String
    let act: () -> Void

    public init(_ symbol: String, _ name: String, act: @escaping () -> Void) {
        self.symbol = symbol
        self.name = name
        self.act = act
    }
}

extension View {
    /// The bar of a phone's page: its name in the middle and a round button at each end. On the iPhone and the iPad it is
    /// the system's own bar, in its glass; the Mac, where the tests look at it, lays the same out over the page.
    @ViewBuilder public func centredBar(_ title: String, leading: BarButton, trailing: BarButton) -> some View {
        #if os(iOS)
        navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbar {
            ToolbarItem(placement: .topBarLeading) { barButton(leading) }
            ToolbarItem(placement: .topBarTrailing) { barButton(trailing) }
        }
        #else
        VStack(spacing: 0) {
            SpreadRow {
                barButton(leading)
            } trailing: {
                barButton(trailing)
            }
            .overlay { Text(title).textStyle(.bodyStrong).accessibilityAddTraits(.isHeader) }
            .padding(.horizontal, Space.l)
            self
        }
        #endif
    }

    private func barButton(_ button: BarButton) -> some View {
        // lint:allow edge-icon the system's bar draws the glass round the glyph, and keeps its room
        Button(button.name, systemImage: button.symbol, action: button.act).labelStyle(.iconOnly).touchRoom()
    }

    /// What floats at the foot of a page that scrolls, as the round record button or the black bar: the page scrolls on
    /// under it and fades there, the system's soft edge, so no row stands hard against it. It keeps over the tabs.
    public func floatingFoot<Foot: View>(@ViewBuilder _ foot: () -> Foot) -> some View {
        safeAreaBar(edge: .bottom) { foot().padding(.bottom, Space.s) }.scrollEdgeEffectStyle(.soft, for: .bottom)
    }

    /// The recording sheet over the page: the system's own sheet, half high, that a swipe down sends into the black bar
    /// (`pull`), and `isUp` brings back. Its ground is nearly solid where the words stand and goes to the system's glass
    /// at its edges; solid with Reduce Transparency on. On the Mac, where the tests look at it, it stands at the foot.
    @ViewBuilder public func recordingSheet<Sheet: View>(isUp: Bool, pull: @escaping () -> Void, @ViewBuilder sheet: () -> Sheet) -> some View {
        #if os(iOS)
        let sheet = sheet()
        self.sheet(isPresented: .choice(isUp) { if !$0 { pull() } }) {
            // The ground stands behind the sheet's content, so where it thins the system's own glass shows.
            sheet.frame(maxWidth: .infinity, maxHeight: .infinity).background { SheetGround().ignoresSafeArea() }
                .presentationDetents([.medium, .large]).accessibilityIdentifier("Recording sheet")
        }
        #else
        overlay(alignment: .bottom) {
            if isUp { sheet().frame(maxWidth: .infinity).background { SheetGround() }.accessibilityIdentifier("Recording sheet") }
        }
        #endif
    }
}

/// The recording sheet's ground: the page's own colour, solid through its middle, thinning to nothing at its edges, where
/// the system's glass shows through. One surface: nothing boxed on it.
struct SheetGround: View {
    @Environment(\.accessibilityReduceTransparency) private var isSolid

    var body: some View {
        if isSolid {
            Palette.page
        } else {
            Palette.page.mask {
                LinearGradient(stops: Self.stops, startPoint: .top, endPoint: .bottom)
            }
        }
    }

    /// Clear at the rim, nearly solid by the words, and as solid down to where the pill stands.
    static let stops: [Gradient.Stop] = [.init(color: .clear, location: 0), .init(color: .black.opacity(Opacity.solidSheet), location: Metrics.Phone.sheetRim),
                                         .init(color: .black.opacity(Opacity.solidSheet), location: 1 - Metrics.Phone.sheetRim), .init(color: .clear, location: 1)]
}
