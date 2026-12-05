import AppKit
import SwiftUI

/// Shows and closes the expanded interface of the status item. This type is
/// the only place that knows about `NSPopover`, so an `NSPanel` can replace
/// the popover later.
final class PopoverPresenter: NSObject, NSPopoverDelegate {
    /// Called each time the popover closes, for any reason, including a call
    /// to `close(animated:)`. The callback does not run when the popover
    /// shows again before its close animation ends.
    var onClose: (() -> Void)?

    private let popover = NSPopover()

    init(model: PanelModel) {
        super.init()
        let panel = PanelView(model: model, quit: { NSApp.terminate(nil) })
        let hostingController = NSHostingController(rootView: panel)
        // The popover size follows the SwiftUI content, for example when a row,
        // a search result, or the settings section appears or disappears.
        hostingController.sizingOptions = .preferredContentSize
        popover.contentViewController = hostingController
        // The status item controller decides when the popover closes. It
        // watches clicks and the Escape key while the session is open.
        popover.behavior = .applicationDefined
        popover.delegate = self
    }

    /// The window of the popover, or nil when the popover is not shown.
    var window: NSWindow? {
        popover.isShown ? popover.contentViewController?.view.window : nil
    }

    /// Shows the popover. A call during the close animation shows the
    /// popover again.
    func show(relativeTo view: NSView) {
        popover.animates = true
        popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        makeKey()
    }

    /// Makes the popover window the key window, so that it gets keyboard
    /// input. The window becomes key only while the app is active.
    func makeKey() {
        window?.makeKey()
    }

    func close(animated: Bool) {
        guard popover.isShown else { return }
        popover.animates = animated
        popover.close()
    }

    func popoverDidClose(_ notification: Notification) {
        // A new session can show the popover again before the close
        // animation of the previous session ends. Do not report that close.
        guard !popover.isShown else { return }
        onClose?()
    }
}
