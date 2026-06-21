import XCTest
import CoreGraphics
@testable import ClipboardManagerAllInOne

/// Exhaustive tests for `WindowGeometry`, the pure geometry utility that
/// clamps floating panel frames to screen bounds and detects which monitor
/// the cursor is on.
///
/// All tests operate on `CGRect`/`CGPoint`/`CGSize` value types — no
/// `NSScreen` or `NSApplication` needed. This is the "Testable Geometry"
/// mandate: the boundary math must be provably correct without UI tests.
final class WindowGeometryUtilsTests: XCTestCase {

    // Standard test dimensions (mirrors FloatingPanelController.panelWidth/Height)
    private let panelSize = CGSize(width: 420, height: 480)
    // A 1920x1080 screen with origin at (0,0); visibleFrame leaves room for a
    // 25pt menu bar at the top.
    private let mainScreen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    private let mainScreenVisible = CGRect(x: 0, y: 0, width: 1920, height: 1055)
    private let defaultPadding: CGFloat = WindowGeometry.defaultPadding

    // MARK: - clampedOrigin: no clamping needed (cursor centered)

    func testCenterAnchorProducesUnclampedOrigin() {
        let anchor = CGPoint(x: 960, y: 527)  // center of visible frame
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, 960 - 210, accuracy: 0.01)
        XCTAssertEqual(origin.y, 527 - 240, accuracy: 0.01)
    }

    // MARK: - clampedOrigin: bottom-left corner

    func testBottomLeftCornerClampsToMinXMinY() {
        let anchor = CGPoint(x: 0, y: 0)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, defaultPadding, accuracy: 0.01)
        XCTAssertEqual(origin.y, defaultPadding, accuracy: 0.01)
    }

    // MARK: - clampedOrigin: top-right corner

    func testTopRightCornerClampsToMaxXMaxY() {
        let anchor = CGPoint(x: 1920, y: 1055)  // top-right of visible frame
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, 1920 - 420 - defaultPadding, accuracy: 0.01)
        XCTAssertEqual(origin.y, 1055 - 480 - defaultPadding, accuracy: 0.01)
    }

    // MARK: - clampedOrigin: top-left corner

    func testTopLeftCornerClampsToMinXMaxY() {
        let anchor = CGPoint(x: 0, y: 1055)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, defaultPadding, accuracy: 0.01)
        XCTAssertEqual(origin.y, 1055 - 480 - defaultPadding, accuracy: 0.01)
    }

    // MARK: - clampedOrigin: bottom-right corner

    func testBottomRightCornerClampsToMaxXMinY() {
        let anchor = CGPoint(x: 1920, y: 0)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, 1920 - 420 - defaultPadding, accuracy: 0.01)
        XCTAssertEqual(origin.y, defaultPadding, accuracy: 0.01)
    }

    // MARK: - clampedOrigin: exactly on the edge

    func testAnchorExactlyOnLeftEdgeClampsWithPadding() {
        let anchor = CGPoint(x: 0, y: 500)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, defaultPadding, accuracy: 0.01)
    }

    func testAnchorExactlyOnRightEdgeClampsWithPadding() {
        let anchor = CGPoint(x: 1920, y: 500)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, 1920 - 420 - defaultPadding, accuracy: 0.01)
    }

    // MARK: - clampedOrigin: custom padding

    func testCustomPaddingRespected() {
        let anchor = CGPoint(x: 0, y: 0)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible,
            padding: 50
        )
        XCTAssertEqual(origin.x, 50, accuracy: 0.01)
        XCTAssertEqual(origin.y, 50, accuracy: 0.01)
    }

    func testZeroPaddingAllowsEdgeTouch() {
        let anchor = CGPoint(x: 0, y: 0)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible,
            padding: 0
        )
        XCTAssertEqual(origin.x, 0, accuracy: 0.01)
        XCTAssertEqual(origin.y, 0, accuracy: 0.01)
    }

    // MARK: - clampedOrigin: panel larger than visible frame

    func testPanelTallerThanVisibleFrameCentersVertically() {
        let hugePanel = CGSize(width: 420, height: 1100)  // taller than 1080
        let anchor = CGPoint(x: 960, y: 527)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: hugePanel,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        // When the panel doesn't fit, center it rather than forcing off-screen
        XCTAssertEqual(origin.x, 960 - 210, accuracy: 0.01)
        XCTAssertEqual(origin.y, mainScreenVisible.midY - 550, accuracy: 0.01)
    }

    func testPanelWiderThanVisibleFrameCentersHorizontally() {
        let hugePanel = CGSize(width: 2000, height: 480)  // wider than 1920
        let anchor = CGPoint(x: 960, y: 527)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: hugePanel,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, mainScreenVisible.midX - 1000, accuracy: 0.01)
        XCTAssertEqual(origin.y, 527 - 240, accuracy: 0.01)
    }

    func testPanelLargerThanVisibleFrameInBothDimensions() {
        let hugePanel = CGSize(width: 2000, height: 1100)
        let anchor = CGPoint(x: 0, y: 0)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: hugePanel,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, mainScreenVisible.midX - 1000, accuracy: 0.01)
        XCTAssertEqual(origin.y, mainScreenVisible.midY - 550, accuracy: 0.01)
    }

    // MARK: - clampedOrigin: secondary smaller monitor

    func testSecondarySmallerMonitorClampsToItsVisibleFrame() {
        // Secondary 1280x800 monitor to the right of a 1920-wide primary.
        // Cursor at the left edge of the secondary monitor.
        let secondaryVisible = CGRect(x: 1920, y: 0, width: 1280, height: 800)
        let anchor = CGPoint(x: 1930, y: 10)  // near the bottom-left of secondary
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: secondaryVisible
        )
        XCTAssertEqual(origin.x, 1920 + defaultPadding, accuracy: 0.01)
        XCTAssertEqual(origin.y, defaultPadding, accuracy: 0.01)
    }

    func testSecondaryMonitorTopRightCorner() {
        let secondaryVisible = CGRect(x: 1920, y: 0, width: 1280, height: 800)
        let anchor = CGPoint(x: 3200, y: 800)  // top-right of secondary
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: secondaryVisible
        )
        XCTAssertEqual(origin.x, 1920 + 1280 - 420 - defaultPadding, accuracy: 0.01)
        XCTAssertEqual(origin.y, 800 - 480 - defaultPadding, accuracy: 0.01)
    }

    // MARK: - clampedOrigin: negative coordinates (left-side secondary monitor)

    func testLeftSideSecondaryMonitorWithNegativeOrigin() {
        // Secondary monitor to the LEFT of primary: -1440..0 x 0..900
        let leftVisible = CGRect(x: -1440, y: 0, width: 1440, height: 900)
        let anchor = CGPoint(x: -1430, y: 10)  // near bottom-left of left monitor
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: leftVisible
        )
        XCTAssertEqual(origin.x, -1440 + defaultPadding, accuracy: 0.01)
        XCTAssertEqual(origin.y, defaultPadding, accuracy: 0.01)
    }

    // MARK: - clampedOrigin: the result is always fully inside the visible frame

    func testResultingFrameFitsEntirelyWithinVisibleFrame() {
        // Try every position along the bottom edge
        for x in stride(from: CGFloat(0), through: 1920, by: 100) {
            let origin = WindowGeometry.clampedOrigin(
                panelSize: panelSize,
                anchor: CGPoint(x: x, y: 0),
                visibleFrame: mainScreenVisible
            )
            XCTAssertGreaterThanOrEqual(origin.x, 0 + defaultPadding - 0.01,
                "minX underflow at x=\(x)")
            XCTAssertLessThanOrEqual(origin.x + panelSize.width,
                1920 - defaultPadding + 0.01,
                "maxX overflow at x=\(x)")
            XCTAssertGreaterThanOrEqual(origin.y, 0 + defaultPadding - 0.01,
                "minY underflow at x=\(x)")
            XCTAssertLessThanOrEqual(origin.y + panelSize.height,
                1055 - defaultPadding + 0.01,
                "maxY overflow at x=\(x)")
        }
    }

    func testResultingFrameFitsAtAllFourCorners() {
        let corners: [CGPoint] = [
            CGPoint(x: 0, y: 0),
            CGPoint(x: 1920, y: 0),
            CGPoint(x: 0, y: 1055),
            CGPoint(x: 1920, y: 1055),
        ]
        for corner in corners {
            let origin = WindowGeometry.clampedOrigin(
                panelSize: panelSize,
                anchor: corner,
                visibleFrame: mainScreenVisible
            )
            let frame = CGRect(origin: origin, size: panelSize)
            XCTAssertTrue(mainScreenVisible.insetBy(dx: defaultPadding, dy: defaultPadding).contains(frame),
                "Frame at \(corner) extends beyond padded visible frame")
        }
    }

    // MARK: - clampedOrigin: off-screen anchor still clamps

    func testAnchorFarOffScreenLeftStillClampsToPadding() {
        let anchor = CGPoint(x: -500, y: 500)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, defaultPadding, accuracy: 0.01)
    }

    func testAnchorFarOffScreenRightStillClampsToMaxX() {
        let anchor = CGPoint(x: 5000, y: 500)
        let origin = WindowGeometry.clampedOrigin(
            panelSize: panelSize,
            anchor: anchor,
            visibleFrame: mainScreenVisible
        )
        XCTAssertEqual(origin.x, 1920 - 420 - defaultPadding, accuracy: 0.01)
    }

    // MARK: - screenFrame(containing:in:)

    func testScreenFrameContainingPointOnPrimary() {
        let screens = [mainScreen, CGRect(x: 1920, y: 0, width: 1280, height: 1080)]
        let result = WindowGeometry.screenFrame(
            containing: CGPoint(x: 500, y: 500),
            in: screens
        )
        XCTAssertEqual(result, mainScreen)
    }

    func testScreenFrameContainingPointOnSecondary() {
        let secondary = CGRect(x: 1920, y: 0, width: 1280, height: 1080)
        let screens = [mainScreen, secondary]
        let result = WindowGeometry.screenFrame(
            containing: CGPoint(x: 2500, y: 500),
            in: screens
        )
        XCTAssertEqual(result, secondary)
    }

    func testScreenFrameContainingPointInGapReturnsNil() {
        let screens = [
            CGRect(x: 0, y: 0, width: 1920, height: 1080),
            CGRect(x: 2000, y: 0, width: 1280, height: 1080)  // gap from 1920..2000
        ]
        let result = WindowGeometry.screenFrame(
            containing: CGPoint(x: 1960, y: 500),
            in: screens
        )
        XCTAssertNil(result)
    }

    func testScreenFrameContainingPointOnEdgeIsIncluded() {
        let screens = [mainScreen]
        // Point exactly at minX/minY corner
        let result = WindowGeometry.screenFrame(
            containing: CGPoint(x: 0, y: 0),
            in: screens
        )
        XCTAssertEqual(result, mainScreen)
    }

    func testScreenFrameContainingPointAtMaxEdgeIsIncluded() {
        let screens = [mainScreen]
        let result = WindowGeometry.screenFrame(
            containing: CGPoint(x: 1920, y: 1080),
            in: screens
        )
        XCTAssertEqual(result, mainScreen)
    }

    func testScreenFrameEmptyListReturnsNil() {
        let result = WindowGeometry.screenFrame(
            containing: CGPoint(x: 500, y: 500),
            in: []
        )
        XCTAssertNil(result)
    }

    func testScreenFrameReturnsFirstMatchWhenOverlapping() {
        // Two screens with the same area (edge-overlapping)
        let screenA = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let screenB = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let result = WindowGeometry.screenFrame(
            containing: CGPoint(x: 960, y: 540),
            in: [screenA, screenB]
        )
        XCTAssertEqual(result, screenA, "Should return the first matching screen")
    }

    // MARK: - defaultPadding

    func testDefaultPaddingIs16() {
        XCTAssertEqual(WindowGeometry.defaultPadding, 16)
    }

    // MARK: - resetState

    func testResetStateClearsSearchText() {
        let state = WindowGeometry.resetState(for: [])
        XCTAssertEqual(state.searchText, "")
    }

    func testResetStateFocusesSearchField() {
        let state = WindowGeometry.resetState(for: [])
        XCTAssertTrue(state.searchFieldFocused)
    }

    func testResetStateReturnsNilSelectionForEmptyEntries() {
        let state = WindowGeometry.resetState(for: [])
        XCTAssertNil(state.selectedEntryID)
    }

    func testResetStateReturnsFirstEntryIDForNonEmptyEntries() {
        let entries = [makeEntry("alpha"), makeEntry("beta"), makeEntry("gamma")]
        let state = WindowGeometry.resetState(for: entries)
        XCTAssertEqual(state.selectedEntryID, entries.first?.id)
    }

    func testResetStateIsEquatable() {
        let id = UUID()
        let s1 = WindowGeometry.ResetState(
            searchText: "", selectedEntryID: id, searchFieldFocused: true
        )
        let s2 = WindowGeometry.ResetState(
            searchText: "", selectedEntryID: id, searchFieldFocused: true
        )
        XCTAssertEqual(s1, s2)
    }

    // MARK: - Helpers

    private func makeEntry(_ text: String) -> ClipboardEntry {
        ClipboardEntry(
            source: .unknown,
            items: [ClipboardItem(preferredKind: .plainText, representations: [], searchableText: text)],
            contentHash: text,
            preview: ClipboardPreview(title: text, subtitle: nil, iconName: "doc", searchableText: text),
            metadata: ClipboardMetadata(
                representationCount: 1,
                totalByteCount: text.utf8.count,
                hadTransientMarker: false,
                hadConcealedMarker: false,
                hadAutoGeneratedMarker: false
            ),
            changeCount: 0
        )
    }
}
