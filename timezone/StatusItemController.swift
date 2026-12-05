import AppKit
import os

/// Owns the menu bar item. The item opens the popover only through the
/// expanded interface session of AppKit. The button has no target and no
/// action, and the item has no menu.
final class StatusItemController: NSObject {
    private static let logger = Logger(
        subsystem: "com.calmdonut.timezone", category: "StatusItem")

    private let statusItem: NSStatusItem
    private let presenter = PopoverPresenter()

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        statusItem.autosaveName = "TimezoneStatusItem"
        if let button = statusItem.button {
            let label = "Time zones"
            let image = NSImage(systemSymbolName: "clock", accessibilityDescription: label)
            image?.isTemplate = true
            button.image = image
            button.setAccessibilityLabel(label)
        }
        statusItem.expandedInterfaceDelegate = self
        presenter.onUserClose = { [weak self] in
            self?.popoverClosedByUser()
        }

        Self.logger.notice(
            "Status item created, isVisible: \(self.statusItem.isVisible, privacy: .public)")
    }

    private func popoverClosedByUser() {
        Self.logger.notice("Popover closed by the user")
        // AppKit then calls statusItemDidEndExpandedInterfaceSession. The
        // presenter ignores that close call, because the popover is closed.
        statusItem.expandedInterfaceSession?.cancel()
    }
}

extension StatusItemController: NSStatusItemExpandedInterfaceDelegate {
    func statusItem(
        _ statusItem: NSStatusItem,
        didBegin expandedInterfaceSession: NSStatusItemExpandedInterfaceSession
    ) {
        Self.logger.notice("Expanded interface session began")
        guard let button = statusItem.button else {
            expandedInterfaceSession.cancel()
            return
        }
        presenter.show(relativeTo: button)
    }

    func statusItemDidEndExpandedInterfaceSession(_ statusItem: NSStatusItem, animated: Bool) {
        Self.logger.notice(
            "Expanded interface session ended, animated: \(animated, privacy: .public)")
        presenter.close(animated: animated)
    }
}
