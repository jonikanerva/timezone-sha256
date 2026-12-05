import AppKit

/// Starts the agent app with an AppKit life cycle. The app has no window
/// scene. The status item is the only user interface at launch.
@main
enum TimezoneApp {
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        // The application keeps only a weak reference to its delegate.
        withExtendedLifetime(delegate) {
            application.run()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItemController: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        statusItemController = StatusItemController()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        statusItemController?.applicationDidBecomeActive()
    }
}
