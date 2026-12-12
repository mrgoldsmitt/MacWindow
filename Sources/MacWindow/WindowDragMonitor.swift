import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

protocol WindowDragMonitorDelegate: AnyObject {
    func windowDragMonitor(_ monitor: WindowDragMonitor, didStartDragging windowID: CGWindowID, ownerPID: pid_t, mouseLocation: NSPoint)
    func windowDragMonitor(_ monitor: WindowDragMonitor, didMoveDragTo mouseLocation: NSPoint)
    func windowDragMonitor(_ monitor: WindowDragMonitor, didEndDragging windowID: CGWindowID, ownerPID: pid_t, lastKnownCGFrame: CGRect?, mouseLocation: NSPoint)
}

/// Global window-drag state machine modeled on Mosaic:
/// uses `NSWindow.windowNumber(at:)` + live `CGWindowListCopyWindowInfo` compositor bounds
/// + `.defaultTap` `CGEventTap` + active mouse-button polling so native titlebar drags
/// are detected immediately across all apps and displays without stealing focus or requiring Input Monitoring.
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
    private var pollTimer: Timer?

    private var trackedWindowID: CGWindowID = 0
    private var trackedOwnerPID: pid_t = 0
    private var initialCGFrame: CGRect = .zero
    private var lastKnownCGFrame: CGRect = .zero
    private var mouseDownLocation: NSPoint = .zero
    private let ownPID: pid_t = ProcessInfo.processInfo.processIdentifier

    var isMonitoring: Bool {
        eventTap != nil || fallbackMonitor != nil
    }

    var isUsingEventTap: Bool {
        eventTap != nil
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
        // `.defaultTap` relies on Accessibility trust (not Input Monitoring) and passes events untouched.
        if let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else {
                    return Unmanaged.passUnretained(event)
                }
                let monitor = Unmanaged<WindowDragMonitor>.fromOpaque(refcon).takeUnretainedValue()
                monitor.handleTapEvent(type: type)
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

        // Graceful fallback when Accessibility is not yet granted.
        fallbackMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            self?.handleNSEvent(event)
        }
    }

    func restart() {
        start()
    }

    func stop() {
        stopPollTimer()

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

    private func handleTapEvent(type: CGEventType) {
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
        stopPollTimer()

        guard AccessibilityManager.isTrusted() else {
            resetState()
            return
        }

        let mouse = NSEvent.mouseLocation
        mouseDownLocation = mouse

        let winNum = NSWindow.windowNumber(at: mouse, belowWindowWithWindowNumber: 0)
        guard winNum > 0 else {
            resetState()
            return
        }

        let windowID = CGWindowID(winNum)
        guard let info = AccessibilityManager.liveWindowBounds(for: windowID),
              info.layer == 0,
              info.ownerPID != ownPID,
              info.bounds.width >= 50,
              info.bounds.height >= 24 else {
            resetState()
            return
        }

        trackedWindowID = windowID
        trackedOwnerPID = info.ownerPID
        initialCGFrame = info.bounds
        lastKnownCGFrame = info.bounds
        state = .trackingMouseDown

        // Poll lightly during mouse-down so native WindowServer titlebar drags
        // cannot slip past if drag events are throttled or suppressed.
        startPollTimer(interval: 0.025)
    }

    private func onMouseDragged() {
        pollDragState()
    }

    private func pollDragState() {
        guard state == .trackingMouseDown || state == .draggingWindow else {
            stopPollTimer()
            return
        }

        // Guarantee drag termination even if mouseUp was swallowed or occurred off-session.
        if !CGEventSource.buttonState(.combinedSessionState, button: .left) {
            onMouseUp()
            return
        }

        switch state {
        case .idle, .ignoredDrag:
            stopPollTimer()
            return

        case .trackingMouseDown:
            guard let info = AccessibilityManager.liveWindowBounds(for: trackedWindowID) else {
                state = .ignoredDrag
                stopPollTimer()
                return
            }

            let current = info.bounds
            lastKnownCGFrame = current

            let dx = abs(current.origin.x - initialCGFrame.origin.x)
            let dy = abs(current.origin.y - initialCGFrame.origin.y)
            let dw = abs(current.size.width - initialCGFrame.size.width)
            let dh = abs(current.size.height - initialCGFrame.size.height)

            if (dx >= 3.0 || dy >= 3.0) && dw <= 2.0 && dh <= 2.0 {
                state = .draggingWindow
                startPollTimer(interval: 0.016)
                delegate?.windowDragMonitor(
                    self,
                    didStartDragging: trackedWindowID,
                    ownerPID: trackedOwnerPID,
                    mouseLocation: NSEvent.mouseLocation
                )
            } else if dw > 2.0 || dh > 2.0 {
                // Edge/corner resize rather than window move.
                state = .ignoredDrag
                stopPollTimer()
            } else {
                let mouse = NSEvent.mouseLocation
                let cursorDist = hypot(mouse.x - mouseDownLocation.x, mouse.y - mouseDownLocation.y)
                if cursorDist > 45.0 {
                    // Cursor moved substantially without moving the window (text selection / canvas drag).
                    state = .ignoredDrag
                    stopPollTimer()
                }
            }

        case .draggingWindow:
            if let info = AccessibilityManager.liveWindowBounds(for: trackedWindowID) {
                lastKnownCGFrame = info.bounds
            }
            delegate?.windowDragMonitor(self, didMoveDragTo: NSEvent.mouseLocation)
        }
    }

    private func onMouseUp() {
        stopPollTimer()
        let wasDragging = (state == .draggingWindow)
        let windowID = trackedWindowID
        let ownerPID = trackedOwnerPID
        let finalFrame = lastKnownCGFrame

        resetState()

        if wasDragging, windowID != 0, ownerPID != 0 {
            delegate?.windowDragMonitor(
                self,
                didEndDragging: windowID,
                ownerPID: ownerPID,
                lastKnownCGFrame: finalFrame,
                mouseLocation: NSEvent.mouseLocation
            )
        }
    }

    private func startPollTimer(interval: TimeInterval) {
        stopPollTimer()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.pollDragState()
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    private func stopPollTimer() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private func resetState() {
        state = .idle
        trackedWindowID = 0
        trackedOwnerPID = 0
        initialCGFrame = .zero
        lastKnownCGFrame = .zero
        mouseDownLocation = .zero
    }
}
