import AppKit
import CoreGraphics
import MacWindowCore

extension NSScreen {
    /// Height of the primary display (always `NSScreen.screens.first`, never `NSScreen.main`).
    static var primaryScreenHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 0
    }

    /// Menu bar height inferred from the primary display.
    static var primaryMenuBarHeight: CGFloat {
        guard let primary = NSScreen.screens.first else { return 0 }
        return max(0, primary.frame.maxY - primary.visibleFrame.maxY)
    }

    /// Visible frame adjusted for secondary-display menu bars when Spaces are separate.
    var effectiveVisibleFrame: CGRect {
        LayoutGeometry.effectiveVisibleFrame(
            frame: frame,
            visibleFrame: visibleFrame,
            primaryMenuBarHeight: Self.primaryMenuBarHeight,
            screensHaveSeparateSpaces: NSScreen.screensHaveSeparateSpaces
        )
    }

    /// Snapshot of screen dimensions in AppKit coordinates alongside the primary screen height.
    var metrics: ScreenMetrics {
        ScreenMetrics(
            frame: frame,
            visibleFrame: effectiveVisibleFrame,
            primaryScreenHeight: Self.primaryScreenHeight
        )
    }

    /// Returns the screen currently containing the mouse pointer.
    static func screenContainingMouse() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        if let exact = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) {
            return exact
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    /// Returns the screen that contains the given Accessibility rectangle (matched by center or largest overlap).
    static func screenContaining(axRect: CGRect) -> NSScreen? {
        let appKitRect = LayoutGeometry.accessibilityToAppKit(
            axRect,
            primaryScreenHeight: primaryScreenHeight
        )
        let center = CGPoint(x: appKitRect.midX, y: appKitRect.midY)
        if let containingCenter = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
            return containingCenter
        }

        var bestScreen: NSScreen?
        var bestArea: CGFloat = 0
        for screen in NSScreen.screens {
            let intersection = screen.frame.intersection(appKitRect)
            if !intersection.isNull {
                let area = intersection.width * intersection.height
                if area > bestArea {
                    bestArea = area
                    bestScreen = screen
                }
            }
        }
        return bestScreen ?? screenContainingMouse()
    }
}
