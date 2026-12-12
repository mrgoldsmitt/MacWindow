import AppKit
import ApplicationServices
import Foundation

/// Wrapper around macOS Accessibility (`AXUIElement`) queries and mutations.
enum AccessibilityManager {
    struct TargetWindow {
        let window: AXUIElement
        let app: AXUIElement
        let pid: pid_t
        let frame: CGRect
    }

    /// Returns true if the process is currently granted Accessibility access.
    static func isTrusted(promptIfNeeded: Bool = false) -> Bool {
        if promptIfNeeded {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            let options = [key: true] as CFDictionary
            return AXIsProcessTrustedWithOptions(options)
        }
        return AXIsProcessTrusted()
    }

    /// Opens macOS System Settings directly at Privacy & Security -> Accessibility.
    static func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    /// Resolves the active external window (ignoring MacWindow's own PID).
    static func focusedWindow(excludingPID: pid_t, fallbackPID: pid_t?) -> TargetWindow? {
        let candidatePID: pid_t?
        if let frontmost = NSWorkspace.shared.frontmostApplication,
           frontmost.processIdentifier != excludingPID {
            candidatePID = frontmost.processIdentifier
        } else {
            candidatePID = fallbackPID
        }

        guard let pid = candidatePID, pid != excludingPID else {
            return nil
        }

        let appElement = AXUIElementCreateApplication(pid)
        var focusedValue: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(
            appElement,
            kAXFocusedWindowAttribute as CFString,
            &focusedValue
        )

        var windowElement: AXUIElement?
        if result == .success,
           let value = focusedValue,
           CFGetTypeID(value) == AXUIElementGetTypeID() {
            windowElement = unsafeBitCast(value, to: AXUIElement.self)
        } else {
            // Fallback: check kAXMainWindowAttribute if kAXFocusedWindowAttribute is unavailable.
            var mainValue: CFTypeRef?
            let mainResult = AXUIElementCopyAttributeValue(
                appElement,
                kAXMainWindowAttribute as CFString,
                &mainValue
            )
            if mainResult == .success,
               let value = mainValue,
               CFGetTypeID(value) == AXUIElementGetTypeID() {
                windowElement = unsafeBitCast(value, to: AXUIElement.self)
            }
        }

        guard let window = windowElement,
              isManageableWindow(window),
              let frame = frame(of: window),
              frame.width >= 50,
              frame.height >= 24 else {
            return nil
        }

        return TargetWindow(window: window, app: appElement, pid: pid, frame: frame)
    }

    /// Reads the current Accessibility frame `(position, size)` of `window`.
    static func frame(of window: AXUIElement) -> CGRect? {
        guard let position = position(of: window),
              let size = size(of: window) else {
            return nil
        }
        return CGRect(origin: position, size: size)
    }

    static func position(of window: AXUIElement) -> CGPoint? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &value) == .success,
              let axValue = value,
              CFGetTypeID(axValue) == AXValueGetTypeID() else {
            return nil
        }
        var point = CGPoint.zero
        let typed = unsafeBitCast(axValue, to: AXValue.self)
        guard AXValueGetValue(typed, .cgPoint, &point) else {
            return nil
        }
        return point
    }

    static func size(of window: AXUIElement) -> CGSize? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &value) == .success,
              let axValue = value,
              CFGetTypeID(axValue) == AXValueGetTypeID() else {
            return nil
        }
        var size = CGSize.zero
        let typed = unsafeBitCast(axValue, to: AXValue.self)
        guard AXValueGetValue(typed, .cgSize, &size) else {
            return nil
        }
        return size
    }

    @discardableResult
    static func setPosition(_ point: CGPoint, of window: AXUIElement) -> Bool {
        var mutablePoint = point
        guard let axValue = AXValueCreate(.cgPoint, &mutablePoint) else {
            return false
        }
        return AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, axValue) == .success
    }

    @discardableResult
    static func setSize(_ size: CGSize, of window: AXUIElement) -> Bool {
        var mutableSize = size
        guard let axValue = AXValueCreate(.cgSize, &mutableSize) else {
            return false
        }
        return AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, axValue) == .success
    }

    /// Reads `AXEnhancedUserInterface` from an application element (used by Chromium/Electron apps).
    static func isEnhancedUIEnabled(on app: AXUIElement) -> Bool {
        var value: CFTypeRef?
        let attribute = "AXEnhancedUserInterface" as CFString
        guard AXUIElementCopyAttributeValue(app, attribute, &value) == .success,
              let boolVal = value as? Bool else {
            return false
        }
        return boolVal
    }

    static func setEnhancedUIEnabled(_ enabled: Bool, on app: AXUIElement) {
        let attribute = "AXEnhancedUserInterface" as CFString
        AXUIElementSetAttributeValue(app, attribute, enabled ? kCFBooleanTrue : kCFBooleanFalse)
    }

    private static func isManageableWindow(_ window: AXUIElement) -> Bool {
        var roleRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXRoleAttribute as CFString, &roleRef) == .success,
           let role = roleRef as? String,
           role != (kAXWindowRole as String) {
            return false
        }

        var subroleRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXSubroleAttribute as CFString, &subroleRef) == .success,
           let subrole = subroleRef as? String {
            let allowed: Set<String> = [
                kAXStandardWindowSubrole as String,
                kAXDialogSubrole as String
            ]
            if !allowed.contains(subrole) {
                return false
            }
        }

        // Skip fullscreen native macOS spaces windows where size/position are locked by macOS.
        var fullScreenRef: CFTypeRef?
        let fullScreenAttr = "AXFullScreen" as CFString
        if AXUIElementCopyAttributeValue(window, fullScreenAttr, &fullScreenRef) == .success,
           let isNativeFullScreen = fullScreenRef as? Bool,
           isNativeFullScreen {
            return false
        }

        return true
    }
}
