import SwiftUI

/// Not Puma: a plain app with one field, for the walk to type into with the Puma keyboard. The field is ready at once.
@main
struct HostApp: App {
    @State private var text = ""
    @FocusState private var isTyping: Bool

    var body: some Scene {
        WindowGroup {
            TextField("Message", text: $text, axis: .vertical).textFieldStyle(.roundedBorder).padding().focused($isTyping).onAppear { isTyping = true }
        }
    }
}
