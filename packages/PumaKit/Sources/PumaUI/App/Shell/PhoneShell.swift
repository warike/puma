import PumaCore
import SwiftUI

/// The app on the iPhone and the iPad: the first start until it is finished; then the Notetaker's and the Dictation's
/// tabs, each with its Settings over it, the note that is read over the notes, and one sheet over them all: the
/// recording's, or on the iPhone the search of the notes. On the iPad the search is the list's own field, and what it
/// finds takes the list's place.
public struct PhoneShell: View {
    /// The sheet that is up: never two at once, as the system shows one sheet at a time.
    private enum Sheet: Equatable { case recording, search }

    @Bindable private var phone: PhoneApp
    /// Where the search stands when a test says so; nil: as wide as the screen is.
    private let placed: SearchPlace?
    /// The last sheet that was up, so a sheet that goes keeps what it showed until it is gone.
    @State private var shown = Sheet.recording
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var width
    #endif

    public init(phone: PhoneApp) { self.init(phone: phone, place: nil) }

    /// `place`: the search in the list, as on the iPad, where the screen is not wide.
    init(phone: PhoneApp, place: SearchPlace?) {
        self.phone = phone
        placed = place
    }

    /// Where the search stands: over the page on a narrow screen, in the list on a wide one.
    private var place: SearchPlace {
        #if os(iOS)
        placed ?? (width == .regular ? .list : .page)
        #else
        placed ?? .page
        #endif
    }

    /// The recording's sheet comes first: a note opened from the search while one is recorded brings it back.
    private var sheet: Sheet? {
        if phone.isSheetUp { return .recording }
        return place == .page && phone.search.isOpen ? .search : nil
    }

    public var body: some View {
        if let welcome = phone.welcome, welcome.step != .finished {
            WelcomePage(welcome: welcome).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                .toastFoot { PhoneToasts(toasts: phone.app.toasts) }
                .onAppear { Signposts.end(.launchToPage) }
        } else {
            pages
        }
    }

    /// The tabs, and the one sheet over them.
    private var pages: some View {
        let sheet = sheet
        return ZStack {
            PageTabs(selection: $phone.page, items: [.init(.notetaker, "Notetaker", symbol: "waveform"), .init(.dictation, "Dictation", symbol: "mic")]) { page in
                // The toasts stand on every page of either tab, a note or Settings pushed over it too, while no sheet is up.
                Group {
                    switch page {
                    case .notetaker: notetaker
                    case .dictation: dictation
                    }
                }
                .toastFoot { if sheet == nil { PhoneToasts(toasts: phone.app.toasts) } }
            }
            .onAppear { Signposts.end(.launchToPage) }
            SheetLayer(isShown: sheet != nil, close: { close(sheet) }) {
                // While a sheet is up the toasts stand in it, over what it covers: the system's sheet hides the page under it.
                Group {
                    switch sheet ?? shown {
                    case .recording: RecordingPage(phone: phone).halfSheet()
                    case .search:
                        NavigationStack {
                            SearchPage(phone: phone, place: .page).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                                .sheetBar("Search") { phone.search.close() }
                                .pageSearch("Titles and words", text: phone.search.text) { phone.search.type($0) }
                        }
                    }
                }
                .toastFoot { if sheet != nil { PhoneToasts(toasts: phone.app.toasts) } }
            }
        }
        .onChange(of: sheet) { _, now in if let now { shown = now } }
    }

    /// A swipe down pulls the recording's sheet into the black bar, and closes the search.
    private func close(_ sheet: Sheet?) {
        switch sheet {
        case .recording: phone.pullDown()
        case .search: phone.search.close()
        case nil: break
        }
    }

    /// A note, or Settings, opens over the notes, with iOS's own back button to them.
    private var notetaker: some View {
        let isSet = phone.settingsOver == .notetaker
        return PushStack(isPushed: isSet || phone.isReading, back: { if isSet { phone.showSettings(false, over: .notetaker) } else { phone.closeNote() } }) {
            list
        } pushed: {
            Group { if isSet { PhoneSettingsPage(preferences: phone.app.preferences) } else { NotePage(phone: phone) } }
                .frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
        }
    }

    /// The notes, or on the iPad what its list's own field finds in their place.
    @ViewBuilder private var list: some View {
        let search = phone.search
        if place == .list {
            // The mock's warm grey under the notes' white cards.
            Group { if search.isOpen { SearchPage(phone: phone, place: .list) } else { NotesPage(phone: phone) } }
                .frame(maxWidth: .infinity, maxHeight: .infinity).pane(.side)
                .pageSearch("Titles and words", text: search.text, place: .list, isOpen: search.isOpen) { isUp in
                    if isUp { search.open() } else { search.close() }
                } edit: { search.type($0) }
        } else {
            NotesPage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.side)
        }
    }

    private var dictation: some View {
        PushStack(isPushed: phone.settingsOver == .dictation, back: { phone.showSettings(false, over: .dictation) }) {
            DictationPage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.side)
        } pushed: {
            PhoneSettingsPage(preferences: phone.app.preferences).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
        }
    }
}

/// The Puma keyboard, in the keyboard's own extension. It hands on SwiftUI's way to open Puma, the one a keyboard may use.
public struct KeyboardShell: View {
    @Environment(\.openURL) private var openURL
    private let keyboard: KeyboardModel
    private let typing: TypingModel
    private let needsGlobe: Bool
    private let onOpen: @MainActor (OpenURLAction) -> Void

    /// `needsGlobe`: iOS draws no globe of its own under this keyboard (`needsInputModeSwitchKey`).
    public init(keyboard: KeyboardModel, typing: TypingModel, needsGlobe: Bool, onOpen: @escaping @MainActor (OpenURLAction) -> Void) {
        self.keyboard = keyboard
        self.typing = typing
        self.needsGlobe = needsGlobe
        self.onOpen = onOpen
    }

    public var body: some View {
        KeyboardPage(keyboard: keyboard, typing: typing, needsGlobe: needsGlobe).onAppear {
            Signposts.end(.keyboardLoad)
            onOpen(openURL)
        }
    }
}
