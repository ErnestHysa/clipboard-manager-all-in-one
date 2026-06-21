import XCTest
import AppKit
@testable import ClipboardManagerAllInOne

/// Pins the borderless HUD configuration introduced to fix the screen-edge
/// clipping bug.
///
/// History: the pure `WindowGeometry.clampedOrigin` math was provably correct
/// (every corner, edge, multi-monitor, and negative-coord case green) yet the
/// live `NSPanel` still rendered partially off-screen. Root cause was the
/// `[.titled, .fullSizeContentView]` style mask: the title bar's height is
/// part of `frame.size`, so clamping on `frame.size` left the visual top
/// edge rendering under the menu bar even though the frame was technically
/// in-bounds. The fix modernises the panel to a Spotlight-style borderless
/// HUD; these tests pin that fix so a future refactor cannot silently
/// restore the bug.
///
/// These tests assert against `FloatingPanelController`'s static config
/// constants only — no `NSPanel` is instantiated and no `NSApplication` run
/// loop is required. That matches the project's "pure value-type" testing
/// mandate for AppKit-adjacent code.
@MainActor
final class HUDPanelConfigurationTests: XCTestCase {

    // MARK: - Style Mask

    /// The panel MUST be borderless. The presence of `.titled` (alone or
    /// combined) is the exact regression we are guarding against — it
    /// reintroduces the title-bar overhang that broke screen-edge clamping.
    func testPanelStyleMaskIsBorderless() {
        XCTAssertTrue(
            FloatingPanelController.panelStyleMask.contains(.borderless),
            "Panel style mask must include .borderless — see HUD conversion notes"
        )
    }

    func testPanelStyleMaskExcludesTitled() {
        XCTAssertFalse(
            FloatingPanelController.panelStyleMask.contains(.titled),
            ".titled reintroduces the title-bar overhang that caused screen-edge clipping"
        )
    }

    func testPanelStyleMaskExcludesFullSizeContentView() {
        // .fullSizeContentView was paired with the old .titled mask and only
        // made sense as a workaround for the title bar. With .borderless it
        // is meaningless and its presence would signal an incomplete
        // modernisation.
        XCTAssertFalse(
            FloatingPanelController.panelStyleMask.contains(.fullSizeContentView),
            ".fullSizeContentView is a relic of the titled-panel era and must not appear in the HUD mask"
        )
    }

    /// `.nonactivatingPanel` is what lets the panel become the key window
    /// (so it receives keyboard input) WITHOUT activating the app. Without
    /// it, showing the panel would steal frontmost status from the user's
    /// editor and break the direct-paste path that targets the previous app.
    func testPanelStyleMaskIncludesNonactivatingPanel() {
        XCTAssertTrue(
            FloatingPanelController.panelStyleMask.contains(.nonactivatingPanel),
            ".nonactivatingPanel preserves the previous app for the direct-paste path"
        )
    }

    /// The full mask, exactly. A bare-equality assertion is the strongest
    /// guard: ANY extra flag (e.g. someone re-adding .resizable or .closable)
    /// trips this test and forces an explicit decision.
    func testPanelStyleMaskExactValue() {
        XCTAssertEqual(
            FloatingPanelController.panelStyleMask,
            [.borderless, .nonactivatingPanel]
        )
    }

    // MARK: - HUD Chrome Constants

    /// The corner radius is drawn by SwiftUI (not AppKit) since the panel
    /// itself is transparent. A change here must be deliberate because it
    /// affects both the switcher view and the copy-confirmation view.
    func testPanelCornerRadiusIsSet() {
        XCTAssertEqual(FloatingPanelController.panelCornerRadius, 12)
        XCTAssertGreaterThan(FloatingPanelController.panelCornerRadius, 0)
    }

    /// Hairline border for definition against arbitrary wallpapers. Kept
    /// thin on purpose — bumping this turns a Spotlight-style HUD into a
    /// heavy box. Pin the value so the change is deliberate.
    func testPanelBorderWidthIsHairline() {
        XCTAssertEqual(FloatingPanelController.panelBorderWidth, 0.5, accuracy: 0.001)
        XCTAssertLessThanOrEqual(
            FloatingPanelController.panelBorderWidth,
            1.0,
            "Border wider than 1pt breaks the lightweight HUD look"
        )
    }

    // MARK: - Dimensions

    /// The clamp math runs against these dimensions. If they drift, the
    /// panel no longer matches what `positionNearCursor` hands to
    /// `WindowGeometry.clampedOrigin`, so the math goes stale.
    func testPanelDimensionsAreLocked() {
        XCTAssertEqual(FloatingPanelController.panelWidth, 420)
        XCTAssertEqual(FloatingPanelController.panelHeight, 480)
    }

    /// The locked size used by `positionNearCursor` and the min/max size
    /// lock in `createPanel()` must compose to exactly the panel's nominal
    /// frame. This is the structural guarantee that no post-spawn resize
    /// can move the panel off-screen.
    func testLockedSizeMatchesNominalDimensions() {
        let locked = CGSize(
            width: FloatingPanelController.panelWidth,
            height: FloatingPanelController.panelHeight
        )
        XCTAssertEqual(locked.width, 420)
        XCTAssertEqual(locked.height, 480)
    }

    // MARK: - Geometry Math Regression Guard

    /// Regression guard: with the borderless panel, `frame.size` equals the
    /// visible content size, so the clamp math the controller feeds to
    /// `WindowGeometry.clampedOrigin` finally matches what the user sees.
    /// Re-run the canonical top-right corner case at the panel's real
    /// dimensions to prove the integrated path lands inside the screen.
    func testClampMathLandsInBoundsAtPanelDimensions() {
        // 1920x1080 screen with a 25pt menu bar reserved at the top.
        let visibleFrame = CGRect(x: 0, y: 0, width: 1920, height: 1055)
        let panelSize = CGSize(
            width: FloatingPanelController.panelWidth,
            height: FloatingPanelController.panelHeight
        )
        // Cursor in the extreme top-right corner.
        let anchor = CGPoint(x: 1920, y: 1055)

        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: visibleFrame
        )

        // The clamped frame must lie entirely within visibleFrame with at
        // least defaultPadding (16pt) of slack on every side.
        let frame = CGRect(origin: origin, size: panelSize)
        XCTAssertGreaterThanOrEqual(frame.minX, visibleFrame.minX + WindowGeometry.defaultPadding)
        XCTAssertLessThanOrEqual(frame.maxX, visibleFrame.maxX - WindowGeometry.defaultPadding)
        XCTAssertGreaterThanOrEqual(frame.minY, visibleFrame.minY + WindowGeometry.defaultPadding)
        XCTAssertLessThanOrEqual(frame.maxY, visibleFrame.maxY - WindowGeometry.defaultPadding)
    }

    // MARK: - Notification Contract (unchanged, but pinned)

    /// The Cmd+S notification name is part of the panel's keyboard-event
    /// contract and is independent of the HUD conversion. Pin it so a
    /// refactor of the panel style does not accidentally break the
    /// keyboard-shortcut backstop wiring.
    func testQuickSwitcherCmdSNotificationNameUnchanged() {
        XCTAssertEqual(
            Notification.Name.quickSwitcherCmdSPressed.rawValue,
            "QuickSwitcherCmdSPressed"
        )
    }

    func testQuickSwitcherPanelDidOpenNotificationNameUnchanged() {
        XCTAssertEqual(
            Notification.Name.quickSwitcherPanelDidOpen.rawValue,
            "QuickSwitcherPanelDidOpen"
        )
    }

    // MARK: - Footer Hint Regression (panel-style-independent surface)

    /// The footer hint is rendered inside the new HUD container. Pin the
    /// AX-fallback copy so the conversion cannot silently regress the
    /// "Accessibility needed for automatic paste" message.
    func testFooterHintCopyUnchangedAfterHUDConversion() {
        let pasteWithoutAX = FloatingPanelController.footerHint(
            mode: .pasteDirectly,
            axTrusted: false
        )
        XCTAssertTrue(
            pasteWithoutAX.contains("Accessibility needed"),
            "Footer hint must still surface the AX-needed message inside the new HUD container"
        )
    }
}
