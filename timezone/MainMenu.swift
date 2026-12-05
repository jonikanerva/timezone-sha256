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

        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redoItem = editMenu.addItem(
            withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(
            withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(
            withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let editItem = NSMenuItem()
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        return mainMenu
    }
}
