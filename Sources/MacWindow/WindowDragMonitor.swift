import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

protocol WindowDragMonitorDelegate: AnyObject {
    func windowDragMonitor(_ monitor: WindowDragMonitor, didStartDragging window: AXUIElement, app: AXUIElement, mouseLocation: NSPoint)
    func windowDragMonitor(_ monitor: WindowDragMonitor, didMoveDragTo mouseLocation: NSPoint)
    func windowDragMonitor(_ monitor: WindowDragMonitor, didEndDragging window: AXUIElement, app: AXUIElement, mouseLocation: NSPoint)
}

/// Passive global mouse-drag state machine detecting real window titlebar drags
/// without interfering with text selection, scrolling, or edge resizing.
final class WindowDragMonitor {
    private enum State {
        case idle
        case trackingMouseDown
        case draggingWindow
        case ignoredDrag
    }

    weak var delegate: WindowDragMonitorDelegate?

    private var state: State = .idle
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var fallbackMonitor: Any?

    private var trackedTarget: AccessibilityManager.TargetWindow?
    private var initialWindowFrame: CGRect = .zero
    private var dragCheckCounter: Int = 0
    private let maxDragChecks = 12
    private let ownPID: pid_t = ProcessInfo.processInfo.processIdentifier

    var isMonitoring: Bool {
        eventTap != nil || fallbackMonitor != nil
    }

    deinit {
        stop()
    }

    func start() {
        stop()

        let mask: CGEventMask =
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.leftMouseUp.rawValue) |
            (1 << CGEventType.leftMouseDragged.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        if let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else {
                    return Unmanaged.passUnretained(event)
                }
                let monitor = Unmanaged<WindowDragMonitor>.fromOpaque(refcon).takeUnretainedValue()
                monitor.handleTapEvent(type: type, event: event)
                return Unmanaged.passUnretained(event)
            },
            userInfo: userInfo
        ) {
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            self.eventTap = tap
            self.runLoopSource = source
            return
        }

        // Graceful fallback if CGEventTap isn't permitted yet.
        fallbackMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            self?.handleNSEvent(event)
        }
    }

    func stop() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        runLoopSource = nil
        eventTap = nil

        if let monitor = fallbackMonitor {
            NSEvent.removeMonitor(monitor)
            fallbackMonitor = nil
        }
        resetState()
    }

    private func handleTapEvent(type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return
        }

        switch type {
        case .leftMouseDown:
            DispatchQueue.main.async { [weak self] in
                self?.onMouseDown()
            }
        case .leftMouseDragged:
            DispatchQueue.main.async { [weak self] in
                self?.onMouseDragged()
            }
        case .leftMouseUp:
            DispatchQueue.main.async { [weak self] in
                self?.onMouseUp()
            }
        default:
            break
        }
    }

    private func handleNSEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            onMouseDown()
        case .leftMouseDragged:
            onMouseDragged()
        case .leftMouseUp:
            onMouseUp()
        default:
            break
        }
    }

    private func onMouseDown() {
        guard AccessibilityManager.isTrusted() else {
            resetState()
            return
        }
        dragCheckCounter = 0
        trackedTarget = AccessibilityManager.focusedWindow(excludingPID: ownPID, fallbackPID: nil)
        initialWindowFrame = trackedTarget?.frame ?? .zero
        state = .trackingMouseDown
    }

    private func onMouseDragged() {
        switch state {
        case .idle, .ignoredDrag:
            return

        case .trackingMouseDown:
            guard AccessibilityManager.isTrusted() else {
                resetState()
                return
            }

            if dragCheckCounter >= maxDragChecks {
                state = .ignoredDrag
                return
            }
            dragCheckCounter += 1

            // Clicking an inactive window activates it shortly after mouseDown; re-capture on early frames.
            if dragCheckCounter <= 3 {
                if let current = AccessibilityManager.focusedWindow(excludingPID: ownPID, fallbackPID: nil) {
                    if trackedTarget == nil || current.pid != trackedTarget?.pid {
                        trackedTarget = current
                        initialWindowFrame = current.frame
                        return
                    }
                }
            }

            guard let target = trackedTarget,
                  let currentFrame = AccessibilityManager.frame(of: target.window) else {
                return
            }

            let dx = abs(currentFrame.origin.x - initialWindowFrame.origin.x)
            let dy = abs(currentFrame.origin.y - initialWindowFrame.origin.y)
            let dw = abs(currentFrame.size.width - initialWindowFrame.size.width)
            let dh = abs(currentFrame.size.height - initialWindowFrame.size.height)

            // Confirm it is a window move (origin changed >= 3pt) and NOT a resize (size unchanged <= 1.5pt).
            if (dx >= 3.0 || dy >= 3.0) && dw <= 1.5 && dh <= 1.5 {
                state = .draggingWindow
                let mouse = NSEvent.mouseLocation
                delegate?.windowDragMonitor(
                    self,
                    didStartDragging: target.window,
                    app: target.app,
                    mouseLocation: mouse
                )
            } else if dw > 1.5 || dh > 1.5 {
                // User is resizing the window edge/corner -> ignore for layout bar.
                state = .ignoredDrag
            }

        case .draggingWindow:
            delegate?.windowDragMonitor(self, didMoveDragTo: NSEvent.mouseLocation)
        }
    }

    private func onMouseUp() {
        defer { resetState() }
        guard state == .draggingWindow, let target = trackedTarget else {
            return
        }
        delegate?.windowDragMonitor(
            self,
            didEndDragging: target.window,
            app: target.app,
            mouseLocation: NSEvent.mouseLocation
        )
    }

    private func resetState() {
        state = .idle
        trackedTarget = nil
        initialWindowFrame = .zero
        dragCheckCounter = 0
    }
}
