/// The login item status that macOS reports for the app. The cases copy the
/// system status values, so that this package needs no system framework.
public enum LoginItemStatus: Sendable, Equatable {
    /// The app is not a login item.
    case notRegistered

    /// The app is a login item and opens at login.
    case enabled

    /// The app is a login item, but the user must approve it in System Settings.
    case requiresApproval

    /// The system cannot find the login item of the app.
    case notFound
}

/// A short text that the panel shows under the open at login switch.
public enum LoginItemMessage: Sendable, Equatable {
    /// The user must approve the app in System Settings > General > Login Items.
    case needsApproval

    /// The system did not make the change that the user asked for.
    case changeFailed
}

/// What the open at login switch shows. The system status is the only source of
/// truth. The app stores no login item state.
public struct LoginItemState: Sendable, Equatable {
    /// The value of the switch.
    public let isOn: Bool

    /// The text under the switch, or `nil` for no text.
    public let message: LoginItemMessage?

    /// Maps the system status to the switch value and the text.
    ///
    /// The switch is on when the app is a login item, also when the user must
    /// still approve it. The approval text comes first. The error text shows only
    /// when a system call failed and the status differs from the requested value.
    /// For example, a failed unregister of an app that is not a login item shows
    /// no error.
    ///
    /// - Parameters:
    ///   - status: The status that the system reports now.
    ///   - requestedValue: The switch value that the user asked for when the
    ///     system call failed. `nil` when no call failed.
    public init(status: LoginItemStatus, failedChangeTo requestedValue: Bool? = nil) {
        switch status {
        case .enabled, .requiresApproval:
            isOn = true
        case .notRegistered, .notFound:
            isOn = false
        }
        if status == .requiresApproval {
            message = .needsApproval
        } else if let requestedValue, requestedValue != isOn {
            message = .changeFailed
        } else {
            message = nil
        }
    }
}
