import AppKit
import SwiftUI

/// Shows and closes the expanded interface of the status item. This type is
/// the only place that knows about `NSPopover`, so an `NSPanel` can replace
/// the popover later.
final class PopoverPresenter: NSObject, NSPopoverDelegate {
    /// Called when the popover closes for a reason other than `close()`, for
    /// example a click outside the popover or the Escape key.
    var onUserClose: (() -> Void)?

    private let popover = NSPopover()
    private var isClosingProgrammatically = false

    override init() {
        super.init()
        let hostingController = NSHostingController(rootView: PopoverContentView())
        hostingController.sizingOptions = .preferredContentSize
        popover.contentViewController = hostingController
        popover.behavior = .transient
        popover.delegate = self
    }

    func show(relativeTo view: NSView) {
        guard !popover.isShown else { return }
        NSApp.activate()
        popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
    }

    func close(animated: Bool) {
        // Do not set the flag when the popover is not shown. AppKit then
        // sends no close notification, and the flag would stay set.
        guard popover.isShown else { return }
        isClosingProgrammatically = true
        popover.animates = animated
        popover.close()
        popover.animates = true
    }

    func popoverDidClose(_ notification: Notification) {
        // The notification can arrive after the close animation, so the flag
        // stays set until this point.
        let closedByUser = !isClosingProgrammatically
        isClosingProgrammatically = false
        if closedByUser {
            onUserClose?()
        }
    }
}

/// Placeholder content. A later slice adds the slider and the locations.
struct PopoverContentView: View {
    var body: some View {
        Text("Time zones")
            .padding()
            .frame(minWidth: 200)
    }
}
