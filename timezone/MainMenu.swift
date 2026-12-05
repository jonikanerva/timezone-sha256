import AppKit

/// The main menu of the agent app. The menu bar never shows this menu, but
/// the key equivalents of the Edit items work in text fields of the popover.
enum MainMenu {
    static func make() -> NSMenu {
        let mainMenu = NSMenu()

        // AppKit treats the first item as the application menu. An empty
        // first item keeps the Edit menu in its own place.
        let applicationItem = NSMenuItem()
        applicationItem.submenu = NSMenu()
        mainMenu.addItem(applicationItem)

        let editMenu = NSMenu(title: String(localized: "Edit", comment: "Title of the Edit menu"))
        editMenu.addItem(
            withTitle: String(localized: "Undo", comment: "Edit menu item"),
            action: Selector(("undo:")), keyEquivalent: "z")
        let redoItem = editMenu.addItem(
            withTitle: String(localized: "Redo", comment: "Edit menu item"),
            action: Selector(("redo:")), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(
            withTitle: String(localized: "Cut", comment: "Edit menu item"),
            action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(
            withTitle: String(localized: "Copy", comment: "Edit menu item"),
            action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(
            withTitle: String(localized: "Paste", comment: "Edit menu item"),
            action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(
            withTitle: String(localized: "Select All", comment: "Edit menu item"),
            action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let editItem = NSMenuItem()
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        return mainMenu
    }
}
