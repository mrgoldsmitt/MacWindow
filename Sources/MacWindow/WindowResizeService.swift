import AppKit
import ApplicationServices
import Foundation
import MacWindowCore

/// Applies planned multi-step AX resize/move sequences cleanly to target windows.
final class WindowResizeService {
    private var pendingWorkItem: DispatchWorkItem?

    /// Applies `layout` on `screen` to `window`, optionally waiting `delay` seconds
    /// (useful after drag-drop mouseUp so the target app finishes its own mouse-tracking commit).
    func apply(
        layout: WindowLayout,
        to window: AXUIElement,
        app: AXUIElement,
        on screen: NSScreen,
        delay: TimeInterval = 0
    ) {
        pendingWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.performApply(layout: layout, to: window, app: app, on: screen)
        }
        pendingWorkItem = workItem

        if delay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
        } else {
            workItem.perform()
        }
    }

    private func performApply(
        layout: WindowLayout,
        to window: AXUIElement,
        app: AXUIElement,
        on screen: NSScreen
    ) {
        let metrics = screen.metrics
        let targetAXRect = LayoutGeometry.targetAccessibilityRect(for: layout, on: metrics)
        let screenAXVisible = LayoutGeometry.accessibilityVisibleFrame(on: metrics)
        let currentFrame = AccessibilityManager.frame(of: window) ?? targetAXRect

        let steps = LayoutGeometry.planResizeSteps(
            currentFrame: currentFrame,
            targetFrame: targetAXRect,
            targetScreenAXVisibleFrame: screenAXVisible
        )

        // Chromium / Electron apps animate or clamp poorly while AXEnhancedUserInterface is active.
        let hadEnhancedUI = AccessibilityManager.isEnhancedUIEnabled(on: app)
        if hadEnhancedUI {
            AccessibilityManager.setEnhancedUIEnabled(false, on: app)
        }
        defer {
            if hadEnhancedUI {
                AccessibilityManager.setEnhancedUIEnabled(true, on: app)
            }
        }

        for step in steps {
            switch step {
            case .move(let point):
                AccessibilityManager.setPosition(point, of: window)
            case .size(let size):
                AccessibilityManager.setSize(size, of: window)
            }
        }
    }
}
