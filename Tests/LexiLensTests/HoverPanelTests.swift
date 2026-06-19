import XCTest
@testable import LexiLens

final class HoverPanelTests: XCTestCase {
    func testClampingToScreenKeepPanelFullyVisible() {
        let visibleFrame = NSRect(x: 0, y: 0, width: 1920, height: 1040) // 40pt menu bar at top
        
        let panelSize = NSSize(width: 340, height: 200)
        
        // Test case 1: Center position (no clamping needed)
        let pos1 = HoverPanelPositioner.calculateFrame(
            mouseLocation: NSPoint(x: 960, y: 540),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        XCTAssertEqual(pos1.width, 340)
        XCTAssertEqual(pos1.height, 200)
        XCTAssertEqual(pos1.midX, 960)
        XCTAssertEqual(pos1.maxY, 540 - 12) // Displays below cursor by default
        
        // Test case 2: Near bottom edge (should flip to display above cursor)
        let pos2 = HoverPanelPositioner.calculateFrame(
            mouseLocation: NSPoint(x: 960, y: 80),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        XCTAssertEqual(pos2.minY, 80 + 12) // Displays above cursor
        
        // Test case 3: Near right edge (should clamp to right margin)
        let pos3 = HoverPanelPositioner.calculateFrame(
            mouseLocation: NSPoint(x: 1900, y: 500),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        XCTAssertEqual(pos3.maxX, 1920)
        
        // Test case 4: Near left edge (should clamp to left margin)
        let pos4 = HoverPanelPositioner.calculateFrame(
            mouseLocation: NSPoint(x: 20, y: 500),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        XCTAssertEqual(pos4.minX, 0)
    }
}
