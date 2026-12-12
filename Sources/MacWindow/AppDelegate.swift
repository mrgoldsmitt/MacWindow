import AppKit
import ApplicationServices
import Combine
import MacWindowCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, WindowDragMonitorDelegate {
    private let profileStore = ProfileStore()
    private let launchAtLogin = LaunchAtLoginManager()
    private let dragMonitor = WindowDragMonitor()
    private let overlayBar = OverlayBarWindow()
    private let snapPreview = SnapPreviewWindow()
    private let resizeService = WindowResizeService()

    private var statusItem: NSStatusItem?
    private var profileWindow: NSWindow?
    private var aboutWindow: NSWindow?
    private var profileCancellable: AnyCancellable?
    private var workspaceObserver: NSObjectProtocol?
    private var trustPollTimer: Timer?

    private let ownPID: pid_t = ProcessInfo.processInfo.processIdentifier
    private var lastExternalAppPID: pid_t?
    private var lastTrustedState: Bool = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        observeExternalApps()
        observeProfileChanges()

        dragMonitor.delegate = self
        lastTrustedState = AccessibilityManager.isTrusted(promptIfNeeded: true)
        if lastTrustedState {
            dragMonitor.start()
        }

        // Poll lightly so drag monitoring starts immediately once the user grants Accessibility access.
        trustPollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.refreshTrustStatus()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        trustPollTimer?.invalidate()
        dragMonitor.stop()
        if let observer = workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    // MARK: - Status Bar Menu

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = LayoutIconRenderer.menuBarIcon()
        item.button?.toolTip = "\(AppMetadata.appName) \(AppMetadata.version)"
        statusItem = item
        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        let trusted = AccessibilityManager.isTrusted()

        if !trusted {
            let warningItem = NSMenuItem(
                title: "Bedienungshilfen freigeben…",
                action: #selector(openAccessibilitySettingsAction),
                keyEquivalent: ""
            )
            warningItem.target = self
            warningItem.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: nil)
            menu.addItem(warningItem)
            menu.addItem(.separator())
        }

        for layout in profileStore.configuration.enabledLayouts {
            let item = NSMenuItem(
                title: layout.displayName,
                action: #selector(applyLayoutFromMenu(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = layout.rawValue
            item.image = LayoutIconRenderer.menuItemIcon(for: layout)
            item.isEnabled = trusted
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let profileItem = NSMenuItem(
            title: "Profil einrichten…",
            action: #selector(openProfileWindowAction),
            keyEquivalent: ""
        )
        profileItem.target = self
        menu.addItem(profileItem)

        let aboutItem = NSMenuItem(
            title: "Über \(AppMetadata.appName) & Impressum…",
            action: #selector(openAboutWindowAction),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "\(AppMetadata.appName) beenden",
            action: #selector(quitAction),
            keyEquivalent: ""
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    @objc private func applyLayoutFromMenu(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let layout = WindowLayout(rawValue: raw) else {
            return
        }
        guard AccessibilityManager.isTrusted(promptIfNeeded: true) else {
            AccessibilityManager.openAccessibilitySettings()
            return
        }
        guard let target = AccessibilityManager.focusedWindow(
            excludingPID: ownPID,
            fallbackPID: lastExternalAppPID
        ) else {
            NSSound.beep()
            return
        }

        let targetScreen = NSScreen.screenContaining(axRect: target.frame) ?? NSScreen.main ?? NSScreen.screens.first
        guard let screen = targetScreen else { return }

        resizeService.apply(layout: layout, to: target.window, app: target.app, on: screen, delay: 0)
    }

    @objc private func openAccessibilitySettingsAction() {
        _ = AccessibilityManager.isTrusted(promptIfNeeded: true)
        AccessibilityManager.openAccessibilitySettings()
    }

    @objc private func openProfileWindowAction() {
        showProfileWindow()
    }

    @objc private func openAboutWindowAction() {
        showAboutWindow(tab: .about)
    }

    @objc private func quitAction() {
        NSApp.terminate(nil)
    }

    // MARK: - Windows

    private func showProfileWindow() {
        launchAtLogin.refresh()
        let contentView = ProfileWindowView(
            store: profileStore,
            launchAtLogin: launchAtLogin,
            isAccessibilityTrusted: AccessibilityManager.isTrusted(),
            onOpenAccessibilitySettings: { [weak self] in
                self?.openAccessibilitySettingsAction()
            },
            onClose: { [weak self] in
                self?.profileWindow?.close()
            }
        )

        if let window = profileWindow {
            window.contentViewController = NSHostingController(rootView: contentView)
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 600),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "MacWindow – Profil einrichten"
        window.isReleasedWhenClosed = false
        window.center()
        window.contentViewController = NSHostingController(rootView: contentView)
        profileWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func showAboutWindow(tab: AboutWindowView.Tab) {
        let contentView = AboutWindowView(initialTab: tab)

        if let window = aboutWindow {
            window.contentViewController = NSHostingController(rootView: contentView)
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 490, height: 450),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Über MacWindow & Impressum"
        window.isReleasedWhenClosed = false
        window.center()
        window.contentViewController = NSHostingController(rootView: contentView)
        aboutWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    // MARK: - Observers

    private func observeExternalApps() {
        if let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != ownPID {
            lastExternalAppPID = front.processIdentifier
        }
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self,
                  let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.processIdentifier != self.ownPID else {
                return
            }
            self.lastExternalAppPID = app.processIdentifier
        }
    }

    private func observeProfileChanges() {
        profileCancellable = profileStore.$configuration
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.rebuildMenu()
            }
    }

    private func refreshTrustStatus() {
        let trusted = AccessibilityManager.isTrusted()
        if trusted && (!dragMonitor.isMonitoring || !dragMonitor.isUsingEventTap) {
            dragMonitor.restart()
        }
        if trusted != lastTrustedState {
            lastTrustedState = trusted
            rebuildMenu()
            if profileWindow?.isVisible == true {
                showProfileWindow()
            }
        }
    }

    // MARK: - WindowDragMonitorDelegate

    func windowDragMonitor(
        _ monitor: WindowDragMonitor,
        didStartDragging windowID: CGWindowID,
        ownerPID: pid_t,
        mouseLocation: NSPoint
    ) {
        let layouts = profileStore.configuration.enabledLayouts
        guard !layouts.isEmpty,
              let screen = NSScreen.screenContainingMouse() else {
            return
        }
        overlayBar.show(
            layouts: layouts,
            showLabels: profileStore.configuration.showOverlayLabels,
            on: screen
        )
        updateHover(at: mouseLocation)
    }

    func windowDragMonitor(_ monitor: WindowDragMonitor, didMoveDragTo mouseLocation: NSPoint) {
        if let screen = NSScreen.screenContainingMouse() {
            overlayBar.updateScreenIfNeeded(to: screen)
        }
        updateHover(at: mouseLocation)
    }

    func windowDragMonitor(
        _ monitor: WindowDragMonitor,
        didEndDragging windowID: CGWindowID,
        ownerPID: pid_t,
        lastKnownCGFrame: CGRect?,
        mouseLocation: NSPoint
    ) {
        let chosenLayout = overlayBar.updateHover(mouseLocation: mouseLocation)
        let targetScreen = overlayBar.currentScreen ?? NSScreen.screenContainingMouse()

        overlayBar.hide()
        snapPreview.hide()

        guard let layout = chosenLayout,
              let screen = targetScreen,
              let target = AccessibilityManager.windowElement(forPID: ownerPID, matchingCGFrame: lastKnownCGFrame) else {
            return
        }

        // Short commit delay allows the dragged app to finalize its own drag session before AX resize.
        resizeService.apply(layout: layout, to: target.window, app: target.app, on: screen, delay: 0.08)
    }

    private func updateHover(at mouseLocation: NSPoint) {
        if let layout = overlayBar.updateHover(mouseLocation: mouseLocation),
           let screen = overlayBar.currentScreen {
            snapPreview.showPreview(for: layout, on: screen)
        } else {
            snapPreview.hide()
        }
    }
}
