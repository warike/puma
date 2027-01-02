import PumaCore
import SwiftUI

/// The app on the iPhone and the iPad: the notes, the notetaker while it runs, or the note that is read. The search of the
/// notes rises in a sheet on the iPhone; on the iPad it is the list's own field, and what it finds takes the list's place.
public struct PhoneShell: View {
    private let phone: PhoneApp
    /// Where the search stands when a test says so; nil: as wide as the screen is.
    private let placed: SearchPlace?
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

    public var body: some View {
        if phone.app.recorder.mode == .noting {
            RecordingPage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
        } else {
            ZStack {
                notes
                SheetLayer(isShown: place == .page && phone.search.isOpen) { phone.search.close() } sheet: {
                    NavigationStack {
                        SearchPage(phone: phone, place: .page).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                            .sheetBar("Search") { phone.search.close() }
                            .pageSearch("Titles and words", text: phone.search.text) { phone.search.type($0) }
                    }
                }
            }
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

    /// The notes, or on the iPad what its list's own field finds in their place. The iPhone's notes draw their own header.
    @ViewBuilder private var list: some View {
        let search = phone.search
        if place == .list {
            Group { if search.isOpen { SearchPage(phone: phone, place: .list) } else { NotesPage(phone: phone) } }
                .frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page).navigationTitle("Notes")
                .onAppear { Signposts.end(.launchToPage) }
                .pageSearch("Titles and words", text: search.text, place: .list, isOpen: search.isOpen) { isUp in
                    if isUp { search.open() } else { search.close() }
                } edit: { search.type($0) }
        } else {
            NotesPage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page).navigationTitle("Notes").barHidden()
                .onAppear { Signposts.end(.launchToPage) }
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
