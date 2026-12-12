import AppKit
import MacWindowCore

/// Non-activating translucent overlay showing the exact target frame of a hovered layout.
final class SnapPreviewWindow {
    private let panel: NSPanel
    private let borderLayer = CALayer()
    private var currentScreen: NSScreen?
    private var currentLayout: WindowLayout?

    init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 200),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = NSWindow.Level(rawValue: 25)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.alphaValue = 0

        let rootView = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        rootView.wantsLayer = true
        rootView.autoresizingMask = [.width, .height]

        borderLayer.cornerRadius = 10
        borderLayer.borderWidth = 2.5
        borderLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        rootView.layer?.addSublayer(borderLayer)

        panel.contentView = rootView
        updateColors()
    }

    func showPreview(for layout: WindowLayout, on screen: NSScreen) {
        if currentLayout == layout && currentScreen == screen && panel.isVisible {
            return
        }
        currentLayout = layout
        currentScreen = screen
        updateColors()

        let targetRect = LayoutGeometry.targetAppKitRect(for: layout, on: screen.metrics)
        let wasVisible = panel.isVisible && panel.alphaValue > 0.05

        if !wasVisible {
            panel.setFrame(targetRect, display: true)
            borderLayer.frame = panel.contentView?.bounds ?? .zero
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.12
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1.0
            }
        } else {
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.12
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(targetRect, display: true)
                panel.animator().alphaValue = 1.0
            }
        }
    }

    func hide() {
        currentLayout = nil
        currentScreen = nil
        guard panel.isVisible else { return }

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.10
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            guard let self, self.currentLayout == nil else { return }
            self.panel.orderOut(nil)
        })
    }

    private func updateColors() {
        let accent = NSColor.controlAccentColor
        borderLayer.backgroundColor = accent.withAlphaComponent(0.16).cgColor
        borderLayer.borderColor = accent.withAlphaComponent(0.92).cgColor
    }
}
