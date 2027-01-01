import PumaLink
import PumaUI
import UIKit

/// The Puma keyboard. It asks Puma to listen and puts in the text it asked for; it sends, keeps and reads nothing that
/// is typed.
final class KeyboardController: UIInputViewController {
    private var keyboard: KeyboardModel?
    private var host: KeyboardHost?

    override func viewDidLoad() {
        super.viewDidLoad()
        // Puma's round mic is the keyboard's dictation: the system's own microphone key is turned off.
        hasDictationKey = true
        // The keyboard links the shared files and the pages only: no speech, no sound (ADR 0005).
        let keyboard = KeyboardModel(link: FileAppLink(folder: SharedFolder.url) { [weak self] in self?.host?.open() })
        keyboard.onInsert = { [weak self] in self?.textDocumentProxy.insertText($0) }
        keyboard.onKey = { [weak self] in self?.press($0) }
        let shown = KeyboardHost(keyboard: keyboard)
        addChild(shown)
        view.addSubview(shown.view)
        shown.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            shown.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            shown.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            shown.view.topAnchor.constraint(equalTo: view.topAnchor),
            shown.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        shown.didMove(toParent: self)
        keyboard.start()
        self.keyboard = keyboard
        host = shown
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Where iOS draws its own globe under the keyboard, a second one would be one too many.
        keyboard?.needsGlobe = needsInputModeSwitchKey
        keyboard?.show(true)
    }

    /// iOS reads `hasDictationKey` once the keyboard is joined to the field, not when its view loads: set again here,
    /// each time, so that Apple's microphone goes from the bar under the keyboard.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hasDictationKey = true
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        keyboard?.show(false)
    }

    private func press(_ key: KeyboardModel.HostKey) {
        switch key {
        case .next: advanceToNextInputMode()
        case .space: textDocumentProxy.insertText(" ")
        case .delete: textDocumentProxy.deleteBackward()
        case .newLine: textDocumentProxy.insertText("\n")
        }
    }
}
