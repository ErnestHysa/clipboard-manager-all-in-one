import AppKit

/// Pure, testable geometry calculations for positioning floating panels.
///
/// All math operates on value types (`CGPoint`, `CGSize`, `CGRect`) so the
/// boundary logic can be exhaustively unit-tested without instantiating
/// `NSScreen` objects or running `NSApplication`. The controller layer
/// (`FloatingPanelController`) translates between `NSScreen.visibleFrame`
/// (a `CGRect`) and these functions.
enum WindowGeometry {

    /// Default padding between the panel edge and the screen's visible frame,
    /// preventing the panel from touching the exact pixel edge.
    static let defaultPadding: CGFloat = 16

    /// Computes the clamped origin for a panel of the given size, centered on
    /// `anchor` (typically the mouse cursor), constrained to fit entirely
    /// within `visibleFrame` with `padding` on every side.
    ///
    /// If the panel is taller or wider than the available space (visible frame
    /// minus double padding), it is centered within the visible frame rather
    /// than forced partially off-screen.
    ///
    /// - Parameters:
    ///   - panelSize: The panel's width and height.
    ///   - anchor: The point to center on (e.g. `NSEvent.mouseLocation`).
    ///   - visibleFrame: The target screen's `visibleFrame` — already adjusted
    ///     for the menu bar and Dock.
    ///   - padding: Inset from each edge of `visibleFrame`. Defaults to 16.
    /// - Returns: The clamped bottom-left origin, suitable for
    ///   `NSWindow.setFrameOrigin(_:)`.
    static func clampedOrigin(
        panelSize: CGSize,
        anchor: CGPoint,
        visibleFrame: CGRect,
        padding: CGFloat = defaultPadding
    ) -> CGPoint {
        // Start by centering the panel on the anchor point.
        var x = anchor.x - panelSize.width / 2
        var y = anchor.y - panelSize.height / 2

        let minX = visibleFrame.minX + padding
        let maxX = visibleFrame.maxX - panelSize.width - padding
        let minY = visibleFrame.minY + padding
        let maxY = visibleFrame.maxY - panelSize.height - padding

        if maxX >= minX {
            x = Swift.max(minX, Swift.min(x, maxX))
        } else {
            // Panel wider than available area: center horizontally.
            x = visibleFrame.midX - panelSize.width / 2
        }

        if maxY >= minY {
            y = Swift.max(minY, Swift.min(y, maxY))
        } else {
            // Panel taller than available area: center vertically.
            y = visibleFrame.midY - panelSize.height / 2
        }

        return CGPoint(x: x, y: y)
    }

    /// Finds the first screen frame (from the given list) that contains the
    /// specified point. Used to identify which monitor the mouse cursor is on
    /// without needing live `NSScreen` objects in tests.
    ///
    /// A point exactly on a screen's edge is considered contained, matching
    /// `NSMouseInRect`'s flipped=false semantics used in production.
    ///
    /// - Parameters:
    ///   - point: The point to locate (e.g. `NSEvent.mouseLocation`).
    ///   - screenFrames: Screen frames to search, typically
    ///     `NSScreen.screens.map(\.frame)`.
    /// - Returns: The first matching frame, or nil if none contain the point.
    static func screenFrame(
        containing point: CGPoint,
        in screenFrames: [CGRect]
    ) -> CGRect? {
        screenFrames.first { rect in
            point.x >= rect.minX
                && point.x <= rect.maxX
                && point.y >= rect.minY
                && point.y <= rect.maxY
        }
    }

    /// Pure, testable representation of the Quick Switcher state that should
    /// be active immediately after the panel is (re)opened: cleared search
    /// text, selection snapped to the first row, and scroll at the top.
    ///
    /// Extracted from the SwiftUI view so the reset intent is unit-testable
    /// without rendering a view (SwiftPM test targets cannot host SwiftUI).
    struct ResetState: Equatable {
        let searchText: String
        let selectedEntryID: UUID?
        let searchFieldFocused: Bool
    }

    /// Computes the reset state for a panel open event given the current
    /// visible entries. Selection snaps to the first row (index 0); search
    /// text is cleared; focus returns to the search field.
    static func resetState(for entries: [ClipboardEntry]) -> ResetState {
        ResetState(
            searchText: "",
            selectedEntryID: entries.first?.id,
            searchFieldFocused: true
        )
    }
}
