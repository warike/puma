import AppKit

/// The menu bar while Puma is in front. The keys for copy, paste and quit work only because they are in it.
@MainActor enum MainMenu {
    static func make(app: AppModel) -> NSMenu {
        let menu: NSMenu = NSMenu()
        menu.addItem(holding(puma(app)))
        menu.addItem(holding(edit()))
        menu.addItem(holding(window(app)))
        return menu
    }

    /// The item in the menu bar that opens one menu.
    private static func holding(_ submenu: NSMenu) -> NSMenuItem {
        let item: NSMenuItem = NSMenuItem()
        item.submenu = submenu
        return item
    }

    private static func puma(_ app: AppModel) -> NSMenu {
        let menu = NSMenu(title: "Puma")
        menu.addItem(withTitle: "About Puma", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(ActItem("Settings…", key: ",") { app.openLibrary(settings: .general) })
        menu.addItem(.separator())
        menu.addItem(withTitle: "Hide Puma", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        menu.addItem(withTitle: "Quit Puma", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    private static func edit() -> NSMenu {
        let menu = NSMenu(title: "Edit")
        menu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        menu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        menu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        menu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        menu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        return menu
    }

    private static func window(_ app: AppModel) -> NSMenu {
        let menu = NSMenu(title: "Window")
        menu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        menu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        menu.addItem(.separator())
        menu.addItem(ActItem("Open Puma", key: "0") { app.openLibrary() })
        return menu
    }
}
