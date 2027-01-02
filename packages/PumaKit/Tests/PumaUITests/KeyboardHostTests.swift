#if os(iOS)
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing
import UIKit

/// The keyboard's view in its extension. iOS makes a new controller each time the keyboard shows again, in the same
/// process, and keeps the input view of the one that went: the keyboard that went takes its view and models with it.
@MainActor @Suite struct KeyboardHostTests {
    @Test func aKeyboardThatWentLeavesNothingInTheViewIOSKeeps() async {
        let kept = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 320))
        weak var model: KeyboardModel?
        weak var shown: UIView?
        do {
            let controller = UIInputViewController(), keyboard = KeyboardModel(link: HandApp())
            let host = KeyboardHost(keyboard: keyboard, in: controller)
            kept.addSubview(host.view)
            host.view.layoutIfNeeded()
            model = keyboard
            shown = host.view
        }
        #expect(await settle { model == nil && shown == nil })
        #expect(kept.subviews.isEmpty)
    }
}
#endif
