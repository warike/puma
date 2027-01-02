import PumaCore
import SwiftUI

/// The app on the iPhone and the iPad: the notes, the notetaker while it runs, or the note that is read. The search of the
/// notes rises in a sheet on the iPhone; on the iPad it is the list's own field, and what it finds takes the list's place.
public struct PhoneShell: View {
    private let phone: PhoneApp
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var width
    #endif

    public init(phone: PhoneApp) { self.phone = phone }

    /// Where the search stands: over the page on a narrow screen, in the list on a wide one.
    private var place: SearchPlace {
        #if os(iOS)
        width == .regular ? .list : .page
        #else
        .page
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
        let search = phone.search, isListing = place == .list
        return NavigationStack {
            Group {
                if isListing, search.isOpen { SearchPage(phone: phone, place: .list) } else { NotesPage(phone: phone) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
            .onAppear { Signposts.end(.launchToPage) }
            .navigationTitle("Notes").barHidden(!isListing)
            .pageSearch("Titles and words", text: search.text, place: .list, isOpen: isListing && search.isOpen) { isUp in
                if isUp { search.open() } else { search.close() }
            } edit: { search.type($0) }
            .navigationDestination(isPresented: Bindable(phone).isReading) {
                NotePage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
            }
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
