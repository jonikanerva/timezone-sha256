import ServiceManagement
import TimezoneCore

/// The thin adapter between the panel and the login item of the app. The system
/// value uses `SMAppService.mainApp`. Previews use a fake value, so that they never
/// change the real login item.
struct LoginItemClient {
    /// Reads the status that the system reports now.
    var status: () -> LoginItemStatus

    /// Registers the app as a login item for `true`, unregisters it for `false`.
    var setEnabled: (Bool) throws -> Void

    /// The login item of this app, through `SMAppService.mainApp`.
    static var system: LoginItemClient {
        LoginItemClient(
            status: {
                switch SMAppService.mainApp.status {
                case .notRegistered:
                    .notRegistered
                case .enabled:
                    .enabled
                case .requiresApproval:
                    .requiresApproval
                case .notFound:
                    .notFound
                @unknown default:
                    .notFound
                }
            },
            setEnabled: { enabled in
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            })
    }
}

#if DEBUG
    extension LoginItemClient {
        /// A fake login item that keeps its status in memory.
        static func preview(status initial: LoginItemStatus) -> LoginItemClient {
            final class Box {
                var status: LoginItemStatus
                init(_ status: LoginItemStatus) { self.status = status }
            }
            let box = Box(initial)
            return LoginItemClient(
                status: { box.status },
                setEnabled: { box.status = $0 ? .enabled : .notRegistered })
        }
    }
#endif
