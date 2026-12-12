import CoreGraphics
import Foundation

/// Screen geometry snapshot in AppKit coordinates (`NSScreen`), decoupled from AppKit for testing.
public struct ScreenMetrics: Equatable, Sendable {
    public let frame: CGRect
    public let visibleFrame: CGRect
    public let primaryScreenHeight: CGFloat

    public init(frame: CGRect, visibleFrame: CGRect, primaryScreenHeight: CGFloat) {
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.primaryScreenHeight = primaryScreenHeight
    }
}

/// Ordered resize/move operations to reliably place windows across apps and monitors.
public enum ResizeStep: Equatable, Sendable {
    case move(CGPoint)
    case size(CGSize)
}

/// Pure, deterministic window geometry and coordinate conversion helpers.
public enum LayoutGeometry {
    /// Converts a rectangle from AppKit coordinates (bottom-left of primary screen)
    /// to Accessibility / CoreGraphics coordinates (top-left of primary screen).
    public static func appKitToAccessibility(_ rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(
            x: rect.origin.x,
            y: primaryScreenHeight - (rect.origin.y + rect.size.height),
            width: rect.size.width,
            height: rect.size.height
        )
    }

    /// Converts a rectangle from Accessibility / CoreGraphics coordinates (top-left of primary screen)
    /// back to AppKit coordinates (bottom-left of primary screen).
    public static func accessibilityToAppKit(_ rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(
            x: rect.origin.x,
            y: primaryScreenHeight - (rect.origin.y + rect.size.height),
            width: rect.size.width,
            height: rect.size.height
        )
    }

    /// Returns the integer-snapped Accessibility visible frame for a screen.
    public static func accessibilityVisibleFrame(on metrics: ScreenMetrics) -> CGRect {
        let ax = appKitToAccessibility(metrics.visibleFrame, primaryScreenHeight: metrics.primaryScreenHeight)
        let minX = Int(ax.minX.rounded())
        let minY = Int(ax.minY.rounded())
        let maxX = Int(ax.maxX.rounded())
        let maxY = Int(ax.maxY.rounded())
        return CGRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
    }

    /// Computes the exact Accessibility target frame (`0 px` gap, `0 px` overlap) for `layout` on `metrics`.
    /// Adjacent regions share exact integer boundaries so neighboring windows touch immediately.
    public static func targetAccessibilityRect(for layout: WindowLayout, on metrics: ScreenMetrics) -> CGRect {
        let ax = appKitToAccessibility(metrics.visibleFrame, primaryScreenHeight: metrics.primaryScreenHeight)
        let minX = Int(ax.minX.rounded())
        let minY = Int(ax.minY.rounded())
        let maxX = Int(ax.maxX.rounded())
        let maxY = Int(ax.maxY.rounded())

        let totalW = max(0, maxX - minX)
        let totalH = max(0, maxY - minY)

        // Exact integer partition boundaries for thirds, halves, and quadrants.
        let x0 = minX
        let x1 = minX + totalW / 3
        let x2 = minX + (totalW * 2) / 3
        let x3 = maxX

        let midX = minX + totalW / 2
        let midY = minY + totalH / 2

        switch layout {
        case .leftThird:
            return CGRect(x: x0, y: minY, width: x1 - x0, height: totalH)
        case .centerThird:
            return CGRect(x: x1, y: minY, width: x2 - x1, height: totalH)
        case .rightThird:
            return CGRect(x: x2, y: minY, width: x3 - x2, height: totalH)
        case .topLeft:
            return CGRect(x: minX, y: minY, width: midX - minX, height: midY - minY)
        case .topRight:
            return CGRect(x: midX, y: minY, width: maxX - midX, height: midY - minY)
        case .bottomLeft:
            return CGRect(x: minX, y: midY, width: midX - minX, height: maxY - midY)
        case .bottomRight:
            return CGRect(x: midX, y: midY, width: maxX - midX, height: maxY - midY)
        case .fullScreen:
            return CGRect(x: minX, y: minY, width: totalW, height: totalH)
        case .topHalf:
            return CGRect(x: minX, y: minY, width: totalW, height: midY - minY)
        case .bottomHalf:
            return CGRect(x: minX, y: midY, width: totalW, height: maxY - midY)
        case .leftHalf:
            return CGRect(x: minX, y: minY, width: midX - minX, height: totalH)
        case .rightHalf:
            return CGRect(x: midX, y: minY, width: maxX - midX, height: totalH)
        }
    }

    /// Computes the exact AppKit target frame (for overlay preview rendering) matching `targetAccessibilityRect`.
    public static func targetAppKitRect(for layout: WindowLayout, on metrics: ScreenMetrics) -> CGRect {
        let axRect = targetAccessibilityRect(for: layout, on: metrics)
        return accessibilityToAppKit(axRect, primaryScreenHeight: metrics.primaryScreenHeight)
    }

    /// Computes an effective visible frame that always accounts for the top menu bar on secondary
    /// displays when "Displays have separate Spaces" is active (macOS occasionally omits menu bar
    /// height from `NSScreen.visibleFrame` on secondary displays).
    public static func effectiveVisibleFrame(
        frame: CGRect,
        visibleFrame: CGRect,
        primaryMenuBarHeight: CGFloat,
        screensHaveSeparateSpaces: Bool
    ) -> CGRect {
        guard screensHaveSeparateSpaces,
              primaryMenuBarHeight > 0,
              (frame.maxY - visibleFrame.maxY) < 1.0 else {
            return visibleFrame
        }
        return CGRect(
            x: visibleFrame.origin.x,
            y: visibleFrame.origin.y,
            width: visibleFrame.size.width,
            height: max(0, visibleFrame.size.height - primaryMenuBarHeight)
        )
    }

    /// Adjusts a window's target AX origin when the target app enforces a minimum width or height
    /// larger than the requested layout size so right/bottom-anchored windows never spill off-screen.
    public static func adjustedOriginForMinimumSize(
        layout: WindowLayout,
        targetFrame: CGRect,
        actualSize: CGSize,
        screenAXVisibleFrame: CGRect
    ) -> CGPoint {
        var x = targetFrame.origin.x
        var y = targetFrame.origin.y

        if actualSize.width > targetFrame.width + 1.0 {
            switch layout {
            case .rightThird, .rightHalf, .topRight, .bottomRight:
                x = max(screenAXVisibleFrame.minX, screenAXVisibleFrame.maxX - actualSize.width)
            default:
                x = max(screenAXVisibleFrame.minX, min(x, screenAXVisibleFrame.maxX - actualSize.width))
            }
        }

        if actualSize.height > targetFrame.height + 1.0 {
            switch layout {
            case .bottomHalf, .bottomLeft, .bottomRight:
                y = max(screenAXVisibleFrame.minY, screenAXVisibleFrame.maxY - actualSize.height)
            default:
                y = max(screenAXVisibleFrame.minY, min(y, screenAXVisibleFrame.maxY - actualSize.height))
            }
        }

        return CGPoint(x: round(x), y: round(y))
    }

    /// Plans a safe sequence of AX position and size mutations so windows moving across displays
    /// or constrained by macOS screen-edge clamping always end at the target rect.
    public static func planResizeSteps(
        currentFrame: CGRect,
        targetFrame: CGRect,
        targetScreenAXVisibleFrame screenFrame: CGRect
    ) -> [ResizeStep] {
        let movedFirst = CGRect(origin: targetFrame.origin, size: currentFrame.size)
        if isFrame(movedFirst, containedIn: screenFrame) {
            return [
                .move(targetFrame.origin),
                .size(targetFrame.size),
                .move(targetFrame.origin),
                .size(targetFrame.size)
            ]
        }

        let resizedFirst = CGRect(origin: currentFrame.origin, size: targetFrame.size)
        if isFrame(resizedFirst, containedIn: screenFrame) {
            return [
                .size(targetFrame.size),
                .move(targetFrame.origin),
                .size(targetFrame.size),
                .move(targetFrame.origin)
            ]
        }

        // Fallback when neither origin-first nor size-first fits cleanly (e.g., cross-monitor move
        // of a large window onto a smaller display): jump to target screen origin, shrink, then place.
        return [
            .move(screenFrame.origin),
            .size(targetFrame.size),
            .move(targetFrame.origin),
            .size(targetFrame.size),
            .move(targetFrame.origin)
        ]
    }

    private static func isFrame(_ candidate: CGRect, containedIn bounds: CGRect) -> Bool {
        let tolerance: CGFloat = 2.0
        return candidate.minX >= bounds.minX - tolerance &&
            candidate.minY >= bounds.minY - tolerance &&
            candidate.maxX <= bounds.maxX + tolerance &&
            candidate.maxY <= bounds.maxY + tolerance
    }
}
