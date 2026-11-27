import CoreGraphics
import XCTest
@testable import SimCardCore

/// 0.4.1: the bigger view of a guide picture. All sizes are invented.
final class Round4Tests: XCTestCase {
    func testGuideZoomIsOneAndAHalfWithRoomAndShrinksToFitButNotUnderHalf() {
        // A wide picture 608 x 457 points on a roomy screen: 1.5 times, lines under it.
        XCTAssertEqual(GuideZoom.forScreen(natural: CGSize(width: 608, height: 457), lines: 5, screen: CGSize(width: 1728, height: 1080)), 1.5)
        // The same picture on a lower screen: smaller, so it and its 5 lines fit in height.
        let low = GuideZoom.forScreen(natural: CGSize(width: 608, height: 457), lines: 5, screen: CGSize(width: 1312, height: 815))
        XCTAssertEqual(low, (815 - 150 - 5 * 24) / 457, accuracy: 0.001)
        // A tall picture (the panel) has its lines beside it, so only the window's own room counts in height.
        XCTAssertTrue(GuideZoom.linesBeside(CGSize(width: 320, height: 475)))
        XCTAssertEqual(GuideZoom.forScreen(natural: CGSize(width: 320, height: 475), lines: 5, screen: CGSize(width: 1312, height: 815)),
                       (815 - 150) / 475, accuracy: 0.001)
        // A tiny screen: never under half.
        XCTAssertEqual(GuideZoom.forScreen(natural: CGSize(width: 608, height: 457), lines: 6, screen: CGSize(width: 300, height: 300)), 0.5)
    }
}
