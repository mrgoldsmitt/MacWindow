import AppKit
import MacWindowCore

/// Non-activating docked frosted-glass layout bar attached cleanly to the top edge (below menu bar)
/// during window drags, matching Mosaic's `PanelViewModeDocked`.
final class OverlayBarWindow {
    private let panel: NSPanel
    private let visualEffectView: NSVisualEffectView
    private let tilesContainer = NSView()
    private var tileViews: [OverlayTileView] = []

    private var layouts: [WindowLayout] = []
    private var showLabels: Bool = true
    private(set) var currentScreen: NSScreen?
    private(set) var hoveredLayout: WindowLayout?

    private let tileWidth: CGFloat = 72
    private let tileHeight: CGFloat = 58
    private let tileSpacing: CGFloat = 6
    private let containerPaddingX: CGFloat = 12
    private let containerPaddingY: CGFloat = 8

    init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 74),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        // Sit just above standard menu bar level (25) so the docked drawer is always visible during drags.
        panel.level = NSWindow.Level(rawValue: 26)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.alphaValue = 0

        visualEffectView = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 600, height: 74))
        visualEffectView.material = .hudWindow
        visualEffectView.blendingMode = .behindWindow
        visualEffectView.state = .active
        visualEffectView.wantsLayer = true
        visualEffectView.autoresizingMask = [.width, .height]

        tilesContainer.autoresizingMask = [.width, .height]
        visualEffectView.addSubview(tilesContainer)
        panel.contentView = visualEffectView
    }

    func show(layouts: [WindowLayout], showLabels: Bool, on screen: NSScreen) {
        self.layouts = layouts
        self.showLabels = showLabels
        self.hoveredLayout = nil
        rebuildTiles(on: screen)
        positionPanel(on: screen)

        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1.0
        }
    }

    func updateScreenIfNeeded(to screen: NSScreen) {
        guard panel.isVisible, currentScreen != screen else { return }
        rebuildTiles(on: screen)
        positionPanel(on: screen)
    }

    /// Hit-tests `mouseLocation` (AppKit global coordinates) against all visible layout tiles.
    /// Includes Fitts's-Law infinite top-edge reachability all the way to `screen.frame.maxY`.
    func updateHover(mouseLocation: NSPoint) -> WindowLayout? {
        guard panel.isVisible else {
            hoveredLayout = nil
            return nil
        }

        let topBound = max(panel.frame.maxY + 12, (currentScreen?.frame.maxY ?? panel.frame.maxY) + 4)
        let minHitX = panel.frame.minX - 8
        let maxHitX = panel.frame.maxX + 8
        let minHitY = panel.frame.minY - 16

        guard mouseLocation.x >= minHitX,
              mouseLocation.x <= maxHitX,
              mouseLocation.y >= minHitY,
              mouseLocation.y <= topBound else {
            setHovered(nil)
            return nil
        }

        let localX = mouseLocation.x - panel.frame.origin.x
        let rawLocalY = mouseLocation.y - panel.frame.origin.y
        // Clamp cursor positions above the docked bar (inside menu bar) into the top tile row.
        let clampedLocalY = min(rawLocalY, panel.frame.height - containerPaddingY - 1)
        let localPoint = NSPoint(x: localX, y: clampedLocalY)

        var matched: WindowLayout?
        for tile in tileViews {
            let expanded = tile.frame.insetBy(dx: -tileSpacing / 2.0, dy: -16)
            if expanded.contains(localPoint) {
                matched = tile.layout
                break
            }
        }

        setHovered(matched)
        return matched
    }

    func hide() {
        hoveredLayout = nil
        currentScreen = nil
        for tile in tileViews {
            tile.isHighlighted = false
        }
        guard panel.isVisible else { return }

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            guard let self, self.currentScreen == nil else { return }
            self.panel.orderOut(nil)
        })
    }

    private func setHovered(_ layout: WindowLayout?) {
        guard hoveredLayout != layout else { return }
        hoveredLayout = layout
        for tile in tileViews {
            tile.isHighlighted = (tile.layout == layout)
        }
    }

    private func rebuildTiles(on screen: NSScreen) {
        currentScreen = screen
        tileViews.forEach { $0.removeFromSuperview() }
        tileViews.removeAll()

        guard !layouts.isEmpty else { return }

        let maxPanelWidth = max(320, screen.effectiveVisibleFrame.width - 32)
        let maxColumnsPerRow = max(
            1,
            Int((maxPanelWidth - 2 * containerPaddingX + tileSpacing) / (tileWidth + tileSpacing))
        )
        let columns = min(layouts.count, maxColumnsPerRow)
        let rows = Int(ceil(Double(layouts.count) / Double(columns)))

        let panelWidth = containerPaddingX * 2 + CGFloat(columns) * tileWidth + CGFloat(max(0, columns - 1)) * tileSpacing
        let panelHeight = containerPaddingY * 2 + CGFloat(rows) * tileHeight + CGFloat(max(0, rows - 1)) * tileSpacing

        panel.setContentSize(NSSize(width: panelWidth, height: panelHeight))
        visualEffectView.frame = NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight)
        tilesContainer.frame = visualEffectView.bounds
        applyDockedMask(width: panelWidth, height: panelHeight)

        for (index, layout) in layouts.enumerated() {
            let row = index / columns
            let col = index % columns

            // AppKit view coordinates have y = 0 at bottom; first row sits at top.
            let x = containerPaddingX + CGFloat(col) * (tileWidth + tileSpacing)
            let y = panelHeight - containerPaddingY - CGFloat(row + 1) * tileHeight - CGFloat(row) * tileSpacing

            let tile = OverlayTileView(
                frame: NSRect(x: x, y: y, width: tileWidth, height: tileHeight),
                layout: layout,
                showLabel: showLabels
            )
            tilesContainer.addSubview(tile)
            tileViews.append(tile)
        }
    }

    private func positionPanel(on screen: NSScreen) {
        let visible = screen.effectiveVisibleFrame
        let size = panel.frame.size
        let x = visible.midX - size.width / 2.0
        // Dock flush against the top of the usable screen area (directly beneath the menu bar).
        let y = visible.maxY - size.height
        panel.setFrameOrigin(NSPoint(x: round(x), y: round(y)))
    }

    /// Rounds only the bottom corners (`radius = 16`) so the top edge sits flush beneath the menu bar.
    private func applyDockedMask(width: CGFloat, height: CGFloat) {
        let radius: CGFloat = 16
        let path = CGMutablePath()
        // In non-flipped CALayer coordinates: y = 0 is bottom, y = height is top.
        path.move(to: CGPoint(x: 0, y: height))
        path.addLine(to: CGPoint(x: width, y: height))
        path.addLine(to: CGPoint(x: width, y: radius))
        path.addArc(
            center: CGPoint(x: width - radius, y: radius),
            radius: radius,
            startAngle: 0,
            endAngle: -.pi / 2,
            clockwise: true
        )
        path.addLine(to: CGPoint(x: radius, y: 0))
        path.addArc(
            center: CGPoint(x: radius, y: radius),
            radius: radius,
            startAngle: -.pi / 2,
            endAngle: -.pi,
            clockwise: true
        )
        path.closeSubpath()

        let maskLayer = CAShapeLayer()
        maskLayer.path = path
        visualEffectView.layer?.cornerRadius = 0
        visualEffectView.layer?.mask = maskLayer
    }
}

private final class OverlayTileView: NSView {
    let layout: WindowLayout
    let showLabel: Bool
    var isHighlighted: Bool = false {
        didSet {
            if oldValue != isHighlighted {
                needsDisplay = true
            }
        }
    }

    init(frame: NSRect, layout: WindowLayout, showLabel: Bool) {
        self.layout = layout
        self.showLabel = showLabel
        super.init(frame: frame)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let cardRect = bounds.insetBy(dx: 1, dy: 1)
        let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: 10, yRadius: 10)

        if isHighlighted {
            NSColor.controlAccentColor.withAlphaComponent(0.30).setFill()
            cardPath.fill()
            NSColor.controlAccentColor.withAlphaComponent(0.95).setStroke()
            cardPath.lineWidth = 2.0
            cardPath.stroke()
        } else {
            NSColor.labelColor.withAlphaComponent(0.06).setFill()
            cardPath.fill()
            NSColor.separatorColor.withAlphaComponent(0.28).setStroke()
            cardPath.lineWidth = 1.0
            cardPath.stroke()
        }

        // Schematic screen wireframe: larger & centered when labels are hidden
        let screenWidth: CGFloat = showLabel ? 40 : 54
        let screenHeight: CGFloat = showLabel ? 26 : 36
        let screenY: CGFloat = showLabel ? 7 : (bounds.height - screenHeight) / 2.0
        let screenRect = NSRect(
            x: (bounds.width - screenWidth) / 2.0,
            y: screenY,
            width: screenWidth,
            height: screenHeight
        )
        let screenRadius: CGFloat = showLabel ? 3.5 : 4.5
        let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: screenRadius, yRadius: screenRadius)
        NSColor.labelColor.withAlphaComponent(isHighlighted ? 0.14 : 0.08).setFill()
        screenPath.fill()
        NSColor.labelColor.withAlphaComponent(isHighlighted ? 0.65 : 0.35).setStroke()
        screenPath.lineWidth = showLabel ? 1.1 : 1.3
        screenPath.stroke()

        // Active window zone
        let insetAmount: CGFloat = showLabel ? 2.5 : 3.0
        let inner = screenRect.insetBy(dx: insetAmount, dy: insetAmount)
        let norm = layout.normalizedTopLeftRect
        let zoneRect = NSRect(
            x: inner.minX + norm.origin.x * inner.width,
            y: inner.minY + norm.origin.y * inner.height,
            width: norm.size.width * inner.width,
            height: norm.size.height * inner.height
        )
        let zonePath = NSBezierPath(
            roundedRect: zoneRect,
            xRadius: showLabel ? 1.5 : 2.0,
            yRadius: showLabel ? 1.5 : 2.0
        )
        (isHighlighted ? NSColor.controlAccentColor : NSColor.labelColor.withAlphaComponent(0.72)).setFill()
        zonePath.fill()

        if showLabel {
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            paragraph.lineBreakMode = .byTruncatingTail

            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 9.5, weight: isHighlighted ? .semibold : .medium),
                .foregroundColor: isHighlighted ? NSColor.labelColor : NSColor.secondaryLabelColor,
                .paragraphStyle: paragraph
            ]
            let labelRect = NSRect(x: 2, y: 38, width: bounds.width - 4, height: 15)
            NSString(string: layout.shortLabel).draw(in: labelRect, withAttributes: attributes)
        }
    }
}
