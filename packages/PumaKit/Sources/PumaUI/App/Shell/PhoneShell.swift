import PumaCore
import SwiftUI

/// The app on the iPhone and the iPad: the Notetaker, the note that is read, and one sheet over them: the recording's, or
/// on the iPhone the search of the notes. On the iPad the search is the list's own field, and what it finds takes the
/// list's place. Settings come with their own page.
public struct PhoneShell: View {
    /// The sheet that is up: never two at once, as the system shows one sheet at a time.
    private enum Sheet: Equatable { case recording, search }

    private let phone: PhoneApp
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
        let sheet = sheet
        ZStack {
            notes
            SheetLayer(isShown: sheet != nil, close: { close(sheet) }) {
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

    /// A note opens over the notes, with iOS's own back button to them.
    private var notes: some View {
        NavigationStack {
            list.navigationDestination(isPresented: Bindable(phone).isReading) {
                NotePage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
            }
        }
    }

    /// The notes, or on the iPad what its list's own field finds in their place.
    @ViewBuilder private var list: some View {
        let search = phone.search
        let notes = NotesPage(phone: phone, openSettings: {}, openSearch: { search.open() })
        if place == .list {
            Group { if search.isOpen { SearchPage(phone: phone, place: .list) } else { notes } }
                .frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                .onAppear { Signposts.end(.launchToPage) }
                .pageSearch("Titles and words", text: search.text, place: .list, isOpen: search.isOpen) { isUp in
                    if isUp { search.open() } else { search.close() }
                } edit: { search.type($0) }
        } else {
            notes.frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page).onAppear { Signposts.end(.launchToPage) }
        }
    }
}

/// The Puma keyboard, in the keyboard's own extension. It hands on SwiftUI's way to open Puma, the one a keyboard may use.
public struct KeyboardShell: View {
    @Environment(\.openURL) private var openURL
    private let keyboard: KeyboardModel
    private let needsGlobe: Bool
    private let onOpen: @MainActor (OpenURLAction) -> Void

    /// `needsGlobe`: iOS draws no globe of its own under this keyboard (`needsInputModeSwitchKey`).
    public init(keyboard: KeyboardModel, needsGlobe: Bool, onOpen: @escaping @MainActor (OpenURLAction) -> Void) {
        self.keyboard = keyboard
        self.needsGlobe = needsGlobe
        self.onOpen = onOpen
    }

    public var body: some View {
        KeyboardPage(keyboard: keyboard, needsGlobe: needsGlobe).onAppear {
            Signposts.end(.keyboardLoad)
            onOpen(openURL)
        }
    }
}
