/// What the Escape key does in the panel. The first matching rule wins.
public enum EscapeAction: Sendable, Equatable {
    /// Stop the rename and keep the old name.
    case cancelRename

    /// Remove the text from the search field.
    case clearSearch

    /// Close the popover.
    case closePanel

    /// Chooses the action for the panel state.
    ///
    /// A rename comes first. A search field with any text, also only spaces, comes
    /// second. Otherwise the popover closes.
    public init(isRenaming: Bool, searchText: String) {
        if isRenaming {
            self = .cancelRename
        } else if !searchText.isEmpty {
            self = .clearSearch
        } else {
            self = .closePanel
        }
    }
}
