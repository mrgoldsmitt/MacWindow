import AppKit
import ApplicationServices
import Foundation
import MacWindowCore

/// Applies planned multi-step AX resize/move sequences cleanly to target windows,
/// including a short verification pass to handle async layout reflow and minimum-size constraints.
final class WindowResizeService {
    private var pendingWorkItem: DispatchWorkItem?
    private var verifyWorkItem: DispatchWorkItem?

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
        verifyWorkItem?.cancel()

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

        // Chromium / Electron / Office apps animate or clamp poorly while AXEnhancedUserInterface is active.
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

        scheduleVerificationPass(
            layout: layout,
            window: window,
            app: app,
            targetAXRect: targetAXRect,
            screenAXVisible: screenAXVisible
        )
    }

    private func scheduleVerificationPass(
        layout: WindowLayout,
        window: AXUIElement,
        app: AXUIElement,
        targetAXRect: CGRect,
        screenAXVisible: CGRect
    ) {
        let verify = DispatchWorkItem {
            guard let actual = AccessibilityManager.frame(of: window) else {
                return
            }

            let needsCorrection =
                abs(actual.origin.x - targetAXRect.origin.x) > 1.5 ||
                abs(actual.origin.y - targetAXRect.origin.y) > 1.5 ||
                abs(actual.size.width - targetAXRect.size.width) > 1.5 ||
                abs(actual.size.height - targetAXRect.size.height) > 1.5

            guard needsCorrection else { return }

            let hadEnhancedUI = AccessibilityManager.isEnhancedUIEnabled(on: app)
            if hadEnhancedUI {
                AccessibilityManager.setEnhancedUIEnabled(false, on: app)
            }
            defer {
                if hadEnhancedUI {
                    AccessibilityManager.setEnhancedUIEnabled(true, on: app)
                }
            }

            AccessibilityManager.setSize(targetAXRect.size, of: window)
            AccessibilityManager.setPosition(targetAXRect.origin, of: window)

            // If the app enforces a hard minimum size larger than targetAXRect.size, keep it
            // cleanly clamped inside screen bounds for right- and bottom-anchored layouts.
            if let finalFrame = AccessibilityManager.frame(of: window),
               (finalFrame.size.width > targetAXRect.size.width + 1.0 ||
                finalFrame.size.height > targetAXRect.size.height + 1.0) {
                let clampedOrigin = LayoutGeometry.adjustedOriginForMinimumSize(
                    layout: layout,
                    targetFrame: targetAXRect,
                    actualSize: finalFrame.size,
                    screenAXVisibleFrame: screenAXVisible
                )
                if abs(clampedOrigin.x - finalFrame.origin.x) > 1.0 ||
                    abs(clampedOrigin.y - finalFrame.origin.y) > 1.0 {
                    AccessibilityManager.setPosition(clampedOrigin, of: window)
                }
            }
        }
        verifyWorkItem = verify
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.055, execute: verify)
    }
}
