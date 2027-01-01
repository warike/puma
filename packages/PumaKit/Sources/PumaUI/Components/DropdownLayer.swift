import SwiftUI

extension View {
    /// Where the open list of a `Dropdown` is drawn: over the whole window, under the dropdown, or over it when there is
    /// no room below. A click anywhere else closes it, and so does Escape.
    public func dropdownLayer(_ dropdowns: Dropdowns) -> some View { modifier(DropdownLayer(dropdowns: dropdowns)) }
}

private struct DropdownLayer: ViewModifier {
    let dropdowns: Dropdowns

    func body(content: Content) -> some View {
        content.environment(dropdowns).overlayPreferenceValue(OpenDropdownKey.self, alignment: .topLeading) { open in
            if let open {
                // lint:allow geometry-reader the layer takes the whole window on purpose, and reads where the dropdown is from its anchor
                GeometryReader { proxy in layer(open, at: proxy[open.anchor], in: proxy.size) }
            }
        }
    }

    private func layer(_ open: OpenDropdown, at frame: CGRect, in size: CGSize) -> some View {
        let place = place(open, at: frame, in: size)
        // Everything beside the list is one button that closes it; VoiceOver finds only the two.
        return ZStack(alignment: .topLeading) {
            Button(action: close) { Rectangle().fill(.clear) }.buttonStyle(.words()).accessibilityLabel("Close the list")
            DropdownList(open: open, height: place.height, close: close)
                .frame(minWidth: frame.width, maxWidth: Metrics.dropdownList.width).fixedSize(horizontal: true, vertical: false)
                .frame(width: max(frame.maxX, frame.width), alignment: .trailing)
                .offset(y: place.top).arrives(.veil).id(open.name)
        }
        .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
    }

    /// How tall the list is, and where its top is: below the dropdown, or above it when there is more room there.
    private func place(_ open: OpenDropdown, at frame: CGRect, in size: CGSize) -> (top: CGFloat, height: CGFloat) {
        let count = CGFloat(open.lines.count), gap = Space.xs, margin = Space.s
        let whole = min(Metrics.dropdownList.height, count * Metrics.control + max(count - 1, 0) * Space.xxs + 2 * Space.xs)
        let below = size.height - frame.maxY - gap - margin, above = frame.minY - gap - margin
        let isUp = below < whole && above > below
        let height = max(min(whole, isUp ? above : below), Metrics.control)
        return (isUp ? frame.minY - gap - height : frame.maxY + gap, height)
    }

    private func close() { dropdowns.open = nil }
}

/// The lines of an open dropdown on a card of their own, the chosen ones ticked. The arrows go from line to line, Return
/// picks, Escape closes; a long list scrolls within itself.
private struct DropdownList: View {
    let open: OpenDropdown
    let height: CGFloat
    let close: () -> Void
    /// The line the arrows are on.
    @State private var lit: Int?
    @FocusState private var isFocused: Bool

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: Space.xxs) { ForEach(open.lines) { line($0) } }.padding(Space.xs)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: lit) { if let lit { proxy.scrollTo(lit) } }
            // A line that comes or goes, like a microphone, moves the others: the arrows start again.
            .onChange(of: open.lines.map(\.name)) { lit = nil }
        }
        .frame(height: height)
        .surface(.list, radius: Metrics.fieldRadius)
        .focusable().focused($isFocused).focusEffectDisabled()
        .onKeyPress(.downArrow) { move(by: 1) }
        .onKeyPress(.upArrow) { move(by: -1) }
        .onKeyPress(.return) { choose(lit) }
        .onKeyPress(.space) { choose(lit) }
        #if os(macOS)
        .onExitCommand(perform: close)
        #endif
        .accessibilityElement(children: .contain).accessibilityLabel(open.name)
        .task {
            lit = open.lines.first { $0.isChosen }?.id
            isFocused = true
        }
    }

    private func line(_ line: OpenDropdown.Line) -> some View {
        Button { _ = choose(line.id) } label: {
            HStack(spacing: Space.s) {
                Image(systemName: "checkmark").font(Typeface.symbol(11, .bold)).edgeIcon("The tick of a chosen line", isShown: line.isChosen).opacity(line.isChosen ? 1 : 0)
                Text(line.name).textStyle(.row).lineLimit(1).truncationMode(.middle)
            }
        }
        .buttonStyle(.row(height: Metrics.control, isSelected: lit == line.id))
        .help(line.name)
        .accessibilityLabel(line.name).accessibilityAddTraits(line.isChosen ? .isSelected : [])
        .id(line.id)
    }

    private func move(by step: Int) -> KeyPress.Result {
        guard !open.lines.isEmpty else { return .ignored }
        let last = open.lines.count - 1
        lit = min(max((lit ?? (step > 0 ? -1 : last + 1)) + step, 0), last)
        return .handled
    }

    private func choose(_ place: Int?) -> KeyPress.Result {
        guard let place, open.pick(place) else { return .ignored }
        if !open.isMany { close() }
        return .handled
    }
}
