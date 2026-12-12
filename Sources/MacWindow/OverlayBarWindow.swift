import AppKit
import MacWindowCore

/// Non-activating frosted-glass floating layout bar shown at the top of the screen during window drags.
final class OverlayBarWindow {
    private let panel: NSPanel
    private let visualEffectView: NSVisualEffectView
    private let tilesContainer = NSView()
    private var tileViews: [OverlayTileView] = []

    private var layouts: [WindowLayout] = []
    private(set) var currentScreen: NSScreen?
    private(set) var hoveredLayout: WindowLayout?

    private let tileWidth: CGFloat = 76
    private let tileHeight: CGFloat = 60
    private let tileSpacing: CGFloat = 8
    private let containerPaddingX: CGFloat = 14
    private let containerPaddingY: CGFloat = 10

    init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 80),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        // Match Mosaic's elevated overlay level (25) so the bar sits above normal windows and docks cleanly.
        panel.level = NSWindow.Level(rawValue: 25)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.alphaValue = 0

        visualEffectView = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 600, height: 80))
        visualEffectView.material = .hudWindow
        visualEffectView.blendingMode = .behindWindow
        visualEffectView.state = .active
        visualEffectView.wantsLayer = true
        visualEffectView.layer?.cornerRadius = 16
        visualEffectView.layer?.masksToBounds = true
        visualEffectView.layer?.borderWidth = 1
        visualEffectView.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.35).cgColor
        visualEffectView.autoresizingMask = [.width, .height]

        tilesContainer.autoresizingMask = [.width, .height]
        visualEffectView.addSubview(tilesContainer)
        panel.contentView = visualEffectView
    }

    func show(layouts: [WindowLayout], on screen: NSScreen) {
        self.layouts = layouts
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
    func updateHover(mouseLocation: NSPoint) -> WindowLayout? {
        guard panel.isVisible else {
            hoveredLayout = nil
            return nil
        }

        // Generous vertical tolerance around the bar makes dropping effortless.
        let panelHitRect = panel.frame.insetBy(dx: -8, dy: -14)
        guard panelHitRect.contains(mouseLocation) else {
            setHovered(nil)
            return nil
        }

        let localPoint = NSPoint(
            x: mouseLocation.x - panel.frame.origin.x,
            y: mouseLocation.y - panel.frame.origin.y
        )

        var matched: WindowLayout?
        for tile in tileViews {
            let expanded = tile.frame.insetBy(dx: -tileSpacing / 2.0, dy: -14)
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

        let maxPanelWidth = max(320, screen.visibleFrame.width - 40)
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

        for (index, layout) in layouts.enumerated() {
            let row = index / columns
            let col = index % columns

            // AppKit view coordinates have y = 0 at bottom; first row sits at top.
            let x = containerPaddingX + CGFloat(col) * (tileWidth + tileSpacing)
            let y = panelHeight - containerPaddingY - CGFloat(row + 1) * tileHeight - CGFloat(row) * tileSpacing

            let tile = OverlayTileView(
                frame: NSRect(x: x, y: y, width: tileWidth, height: tileHeight),
                layout: layout
            )
            tilesContainer.addSubview(tile)
            tileViews.append(tile)
        }
    }

    private func positionPanel(on screen: NSScreen) {
        let visible = screen.visibleFrame
        let size = panel.frame.size
        let x = visible.midX - size.width / 2.0
        let y = visible.maxY - size.height - 12.0
        panel.setFrameOrigin(NSPoint(x: round(x), y: round(y)))
    }
}

private final class OverlayTileView: NSView {
    let layout: WindowLayout
    var isHighlighted: Bool = false {
        didSet {
            if oldValue != isHighlighted {
                needsDisplay = true
            }
        }
    }

    init(frame: NSRect, layout: WindowLayout) {
        self.layout = layout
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
            NSColor.controlAccentColor.withAlphaComponent(0.28).setFill()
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

        // Schematic screen wireframe inside top portion of tile
        let screenRect = NSRect(x: (bounds.width - 42) / 2.0, y: 8, width: 42, height: 28)
        let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: 3.5, yRadius: 3.5)
        NSColor.labelColor.withAlphaComponent(isHighlighted ? 0.14 : 0.08).setFill()
        screenPath.fill()
        NSColor.labelColor.withAlphaComponent(isHighlighted ? 0.65 : 0.35).setStroke()
        screenPath.lineWidth = 1.1
        screenPath.stroke()

        // Active window zone
        let inner = screenRect.insetBy(dx: 2.5, dy: 2.5)
        let norm = layout.normalizedTopLeftRect
        let zoneRect = NSRect(
            x: inner.minX + norm.origin.x * inner.width,
            y: inner.minY + norm.origin.y * inner.height,
            width: norm.size.width * inner.width,
            height: norm.size.height * inner.height
        )
        let zonePath = NSBezierPath(roundedRect: zoneRect, xRadius: 1.5, yRadius: 1.5)
        (isHighlighted ? NSColor.controlAccentColor : NSColor.labelColor.withAlphaComponent(0.72)).setFill()
        zonePath.fill()

        // Short German label at bottom
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingTail

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10, weight: isHighlighted ? .semibold : .medium),
            .foregroundColor: isHighlighted ? NSColor.labelColor : NSColor.secondaryLabelColor,
            .paragraphStyle: paragraph
        ]
        let labelRect = NSRect(x: 3, y: 40, width: bounds.width - 6, height: 15)
        NSString(string: layout.shortLabel).draw(in: labelRect, withAttributes: attributes)
    }
}
