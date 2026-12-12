import CoreGraphics
import XCTest
@testable import MacWindowCore

final class LayoutGeometryTests: XCTestCase {
    private let standardScreens: [(String, ScreenMetrics)] = [
        (
            "FullHD 1920x1080 with MenuBar and Dock",
            ScreenMetrics(
                frame: CGRect(x: 0, y: 0, width: 1920, height: 1080),
                visibleFrame: CGRect(x: 0, y: 70, width: 1920, height: 985),
                primaryScreenHeight: 1080
            )
        ),
        (
            "MacBook Pro 14 Notch 1512x982",
            ScreenMetrics(
                frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
                visibleFrame: CGRect(x: 0, y: 65, width: 1512, height: 879),
                primaryScreenHeight: 982
            )
        ),
        (
            "Ultrawide 3440x1440",
            ScreenMetrics(
                frame: CGRect(x: 0, y: 0, width: 3440, height: 1440),
                visibleFrame: CGRect(x: 0, y: 0, width: 3440, height: 1415),
                primaryScreenHeight: 1440
            )
        ),
        (
            "Odd dimensions 1001x777 with left dock",
            ScreenMetrics(
                frame: CGRect(x: 0, y: 0, width: 1001, height: 777),
                visibleFrame: CGRect(x: 61, y: 0, width: 940, height: 752),
                primaryScreenHeight: 777
            )
        ),
        (
            "Secondary Display Right (2560x1440)",
            ScreenMetrics(
                frame: CGRect(x: 1512, y: -229, width: 2560, height: 1440),
                visibleFrame: CGRect(x: 1512, y: -229, width: 2560, height: 1415),
                primaryScreenHeight: 982
            )
        ),
        (
            "Secondary Display Left (negative X)",
            ScreenMetrics(
                frame: CGRect(x: -1920, y: 0, width: 1920, height: 1080),
                visibleFrame: CGRect(x: -1920, y: 0, width: 1920, height: 1055),
                primaryScreenHeight: 1080
            )
        )
    ]

    func testThreeThirdsTileScreenWithZeroGapAndZeroOverlap() {
        for (name, metrics) in standardScreens {
            let axVisible = LayoutGeometry.accessibilityVisibleFrame(on: metrics)
            let left = LayoutGeometry.targetAccessibilityRect(for: .leftThird, on: metrics)
            let center = LayoutGeometry.targetAccessibilityRect(for: .centerThird, on: metrics)
            let right = LayoutGeometry.targetAccessibilityRect(for: .rightThird, on: metrics)

            // No overlap
            XCTAssertFalse(left.intersects(center), "\(name): left and center overlap")
            XCTAssertFalse(center.intersects(right), "\(name): center and right overlap")
            XCTAssertFalse(left.intersects(right), "\(name): left and right overlap")

            // Exact edge-to-edge touch (0 px gap)
            XCTAssertEqual(left.minX, axVisible.minX, "\(name)")
            XCTAssertEqual(left.maxX, center.minX, "\(name)")
            XCTAssertEqual(center.maxX, right.minX, "\(name)")
            XCTAssertEqual(right.maxX, axVisible.maxX, "\(name)")

            // Full height and width sum matches exactly
            for r in [left, center, right] {
                XCTAssertEqual(r.minY, axVisible.minY, "\(name)")
                XCTAssertEqual(r.maxY, axVisible.maxY, "\(name)")
            }
            XCTAssertEqual(left.width + center.width + right.width, axVisible.width, "\(name)")

            // Equal parts within +/- 1 pt integer rounding
            XCTAssertLessThanOrEqual(abs(left.width - center.width), 1.0, "\(name)")
            XCTAssertLessThanOrEqual(abs(center.width - right.width), 1.0, "\(name)")
        }
    }

    func testFourQuadrantsTileScreenWithZeroGapAndZeroOverlap() {
        for (name, metrics) in standardScreens {
            let axVisible = LayoutGeometry.accessibilityVisibleFrame(on: metrics)
            let tl = LayoutGeometry.targetAccessibilityRect(for: .topLeft, on: metrics)
            let tr = LayoutGeometry.targetAccessibilityRect(for: .topRight, on: metrics)
            let bl = LayoutGeometry.targetAccessibilityRect(for: .bottomLeft, on: metrics)
            let br = LayoutGeometry.targetAccessibilityRect(for: .bottomRight, on: metrics)

            let quads = [tl, tr, bl, br]
            for i in quads.indices {
                for j in (i + 1)..<quads.count {
                    XCTAssertFalse(quads[i].intersects(quads[j]), "\(name): quadrants \(i) and \(j) overlap")
                }
            }

            // Touching boundaries
            XCTAssertEqual(tl.minX, axVisible.minX, "\(name)")
            XCTAssertEqual(tl.maxX, tr.minX, "\(name)")
            XCTAssertEqual(tr.maxX, axVisible.maxX, "\(name)")
            XCTAssertEqual(bl.minX, axVisible.minX, "\(name)")
            XCTAssertEqual(bl.maxX, br.minX, "\(name)")
            XCTAssertEqual(br.maxX, axVisible.maxX, "\(name)")

            XCTAssertEqual(tl.minY, axVisible.minY, "\(name)")
            XCTAssertEqual(tl.maxY, bl.minY, "\(name)")
            XCTAssertEqual(bl.maxY, axVisible.maxY, "\(name)")
            XCTAssertEqual(tr.minY, axVisible.minY, "\(name)")
            XCTAssertEqual(tr.maxY, br.minY, "\(name)")
            XCTAssertEqual(br.maxY, axVisible.maxY, "\(name)")

            let totalArea = quads.reduce(0) { $0 + $1.width * $1.height }
            XCTAssertEqual(totalArea, axVisible.width * axVisible.height, "\(name)")
        }
    }

    func testHalvesAndFullScreenTileScreenWithZeroGapAndZeroOverlap() {
        for (name, metrics) in standardScreens {
            let axVisible = LayoutGeometry.accessibilityVisibleFrame(on: metrics)
            let top = LayoutGeometry.targetAccessibilityRect(for: .topHalf, on: metrics)
            let bottom = LayoutGeometry.targetAccessibilityRect(for: .bottomHalf, on: metrics)
            let full = LayoutGeometry.targetAccessibilityRect(for: .fullScreen, on: metrics)

            XCTAssertFalse(top.intersects(bottom), "\(name): topHalf and bottomHalf overlap")
            XCTAssertEqual(top.minX, axVisible.minX, "\(name)")
            XCTAssertEqual(top.maxX, axVisible.maxX, "\(name)")
            XCTAssertEqual(bottom.minX, axVisible.minX, "\(name)")
            XCTAssertEqual(bottom.maxX, axVisible.maxX, "\(name)")
            XCTAssertEqual(top.minY, axVisible.minY, "\(name)")
            XCTAssertEqual(top.maxY, bottom.minY, "\(name)")
            XCTAssertEqual(bottom.maxY, axVisible.maxY, "\(name)")
            XCTAssertEqual(full, axVisible, "\(name)")
        }
    }

    func testLeftAndRightHalvesTileScreenWithZeroGapAndZeroOverlap() {
        for (name, metrics) in standardScreens {
            let axVisible = LayoutGeometry.accessibilityVisibleFrame(on: metrics)
            let left = LayoutGeometry.targetAccessibilityRect(for: .leftHalf, on: metrics)
            let right = LayoutGeometry.targetAccessibilityRect(for: .rightHalf, on: metrics)

            XCTAssertFalse(left.intersects(right), "\(name): leftHalf and rightHalf overlap")
            XCTAssertEqual(left.minX, axVisible.minX, "\(name)")
            XCTAssertEqual(left.maxX, right.minX, "\(name)")
            XCTAssertEqual(right.maxX, axVisible.maxX, "\(name)")
            XCTAssertEqual(left.minY, axVisible.minY, "\(name)")
            XCTAssertEqual(left.maxY, axVisible.maxY, "\(name)")
            XCTAssertEqual(right.minY, axVisible.minY, "\(name)")
            XCTAssertEqual(right.maxY, axVisible.maxY, "\(name)")
            XCTAssertEqual(left.width + right.width, axVisible.width, "\(name)")
        }
    }

    func testAppKitAccessibilityRoundTripForAllScreens() {
        for (name, metrics) in standardScreens {
            for layout in WindowLayout.allCases {
                let ax = LayoutGeometry.targetAccessibilityRect(for: layout, on: metrics)
                let appKit = LayoutGeometry.targetAppKitRect(for: layout, on: metrics)
                let roundTrip = LayoutGeometry.appKitToAccessibility(
                    appKit,
                    primaryScreenHeight: metrics.primaryScreenHeight
                )
                XCTAssertEqual(roundTrip.origin.x, ax.origin.x, accuracy: 0.001, "\(name) \(layout)")
                XCTAssertEqual(roundTrip.origin.y, ax.origin.y, accuracy: 0.001, "\(name) \(layout)")
                XCTAssertEqual(roundTrip.width, ax.width, accuracy: 0.001, "\(name) \(layout)")
                XCTAssertEqual(roundTrip.height, ax.height, accuracy: 0.001, "\(name) \(layout)")
            }
        }
    }

    func testResizeStrategyForSameScreenAndCrossScreen() {
        let primaryVisibleAX = CGRect(x: 0, y: 25, width: 1512, height: 879)
        let smallWindow = CGRect(x: 100, y: 100, width: 400, height: 300)
        let rightThird = CGRect(x: 1008, y: 25, width: 504, height: 879)

        let moveFirstSteps = LayoutGeometry.planResizeSteps(
            currentFrame: smallWindow,
            targetFrame: rightThird,
            targetScreenAXVisibleFrame: primaryVisibleAX
        )
        XCTAssertEqual(
            moveFirstSteps,
            [
                .move(rightThird.origin),
                .size(rightThird.size),
                .move(rightThird.origin),
                .size(rightThird.size)
            ]
        )

        // Large window near left side moving to right third: move-first would overflow right edge,
        // so resize-first is valid because current origin + target size fits on screen.
        let wideLeftWindow = CGRect(x: 40, y: 25, width: 1200, height: 700)
        let sizeFirstSteps = LayoutGeometry.planResizeSteps(
            currentFrame: wideLeftWindow,
            targetFrame: rightThird,
            targetScreenAXVisibleFrame: primaryVisibleAX
        )
        XCTAssertEqual(
            sizeFirstSteps,
            [
                .size(rightThird.size),
                .move(rightThird.origin),
                .size(rightThird.size),
                .move(rightThird.origin)
            ]
        )

        // Cross-monitor oversized window: neither move-first nor size-first fits on target screen.
        let oversizedOtherScreenWindow = CGRect(x: 1800, y: 100, width: 1800, height: 1000)
        let leftThird = CGRect(x: 0, y: 25, width: 504, height: 879)
        let fallbackSteps = LayoutGeometry.planResizeSteps(
            currentFrame: oversizedOtherScreenWindow,
            targetFrame: leftThird,
            targetScreenAXVisibleFrame: primaryVisibleAX
        )
        XCTAssertEqual(
            fallbackSteps,
            [
                .move(primaryVisibleAX.origin),
                .size(leftThird.size),
                .move(leftThird.origin),
                .size(leftThird.size),
                .move(leftThird.origin)
            ]
        )
    }

    func testEffectiveVisibleFrameSubtractsMenuBarOnSecondaryDisplayWithSeparateSpaces() {
        let frame = CGRect(x: -4640, y: 187, width: 3440, height: 1440)
        // Secondary display where macOS reported visibleFrame == frame despite separate Spaces
        let rawVisible = frame
        let effective = LayoutGeometry.effectiveVisibleFrame(
            frame: frame,
            visibleFrame: rawVisible,
            primaryMenuBarHeight: 30,
            screensHaveSeparateSpaces: true
        )
        XCTAssertEqual(effective, CGRect(x: -4640, y: 187, width: 3440, height: 1410))

        // Verify topHalf + bottomHalf stay strictly below menu bar (y = -697) and do not overlap
        let metrics = ScreenMetrics(frame: frame, visibleFrame: effective, primaryScreenHeight: 900)
        let top = LayoutGeometry.targetAccessibilityRect(for: .topHalf, on: metrics)
        let bottom = LayoutGeometry.targetAccessibilityRect(for: .bottomHalf, on: metrics)
        XCTAssertEqual(top.minY, -697)
        XCTAssertEqual(top.maxY, bottom.minY)
        XCTAssertFalse(top.intersects(bottom))
    }

    func testAdjustedOriginForMinimumSizePreventsOverflowOnRightAndBottomLayouts() {
        let screenAX = CGRect(x: -4640, y: -697, width: 3440, height: 1410)
        let metrics = ScreenMetrics(
            frame: CGRect(x: -4640, y: 187, width: 3440, height: 1440),
            visibleFrame: CGRect(x: -4640, y: 187, width: 3440, height: 1410),
            primaryScreenHeight: 900
        )

        let rightThird = LayoutGeometry.targetAccessibilityRect(for: .rightThird, on: metrics)
        // App enforces a minimum width of 1300px (larger than 3440/3 = 1147px)
        let clampedRight = LayoutGeometry.adjustedOriginForMinimumSize(
            layout: .rightThird,
            targetFrame: rightThird,
            actualSize: CGSize(width: 1300, height: 1410),
            screenAXVisibleFrame: screenAX
        )
        XCTAssertEqual(clampedRight.x + 1300, screenAX.maxX)
        XCTAssertEqual(clampedRight.y, screenAX.minY)

        let bottomRight = LayoutGeometry.targetAccessibilityRect(for: .bottomRight, on: metrics)
        let clampedBottomRight = LayoutGeometry.adjustedOriginForMinimumSize(
            layout: .bottomRight,
            targetFrame: bottomRight,
            actualSize: CGSize(width: 1800, height: 800),
            screenAXVisibleFrame: screenAX
        )
        XCTAssertEqual(clampedBottomRight.x + 1800, screenAX.maxX)
        XCTAssertEqual(clampedBottomRight.y + 800, screenAX.maxY)
    }
}
