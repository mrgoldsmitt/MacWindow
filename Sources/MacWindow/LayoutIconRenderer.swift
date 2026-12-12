import AppKit
import MacWindowCore

/// Renders clean, crisp template icons for the menu bar status item and layout menu rows.
enum LayoutIconRenderer {
    /// Monochrome template icon for the macOS menu bar (3 vertical segments inside a rounded window frame).
    static func menuBarIcon() -> NSImage {
        let size = NSSize(width: 18, height: 14)
        let image = NSImage(size: size, flipped: true) { _ in
            let outerRect = NSRect(x: 1.5, y: 1.5, width: 15, height: 11)
            let outerPath = NSBezierPath(roundedRect: outerRect, xRadius: 2.2, yRadius: 2.2)
            outerPath.lineWidth = 1.4
            NSColor.black.setStroke()
            outerPath.stroke()

            // Two vertical dividers representing 3 equal vertical columns
            let div1X = outerRect.minX + outerRect.width / 3.0
            let div2X = outerRect.minX + (outerRect.width * 2.0) / 3.0

            let dividers = NSBezierPath()
            dividers.lineWidth = 1.1
            dividers.move(to: NSPoint(x: div1X, y: outerRect.minY + 0.5))
            dividers.line(to: NSPoint(x: div1X, y: outerRect.maxY - 0.5))
            dividers.move(to: NSPoint(x: div2X, y: outerRect.minY + 0.5))
            dividers.line(to: NSPoint(x: div2X, y: outerRect.maxY - 0.5))
            dividers.stroke()

            // Solid highlight on the first third for visual clarity
            let leftFillRect = NSRect(
                x: outerRect.minX + 1.2,
                y: outerRect.minY + 1.2,
                width: (outerRect.width / 3.0) - 1.8,
                height: outerRect.height - 2.4
            )
            let fillPath = NSBezierPath(roundedRect: leftFillRect, xRadius: 0.8, yRadius: 0.8)
            NSColor.black.setFill()
            fillPath.fill()

            return true
        }
        image.isTemplate = true
        return image
    }

    /// Miniature template icon for a specific `WindowLayout` in the status menu.
    static func menuItemIcon(for layout: WindowLayout) -> NSImage {
        let size = NSSize(width: 22, height: 15)
        let image = NSImage(size: size, flipped: true) { _ in
            let outer = NSRect(x: 1, y: 1, width: 20, height: 13)
            let outerPath = NSBezierPath(roundedRect: outer, xRadius: 2.2, yRadius: 2.2)
            outerPath.lineWidth = 1.2
            NSColor.black.withAlphaComponent(0.7).setStroke()
            outerPath.stroke()

            let innerBounds = outer.insetBy(dx: 1.6, dy: 1.6)
            let norm = layout.normalizedTopLeftRect
            let activeRect = NSRect(
                x: innerBounds.minX + norm.origin.x * innerBounds.width,
                y: innerBounds.minY + norm.origin.y * innerBounds.height,
                width: norm.size.width * innerBounds.width,
                height: norm.size.height * innerBounds.height
            )
            let fillPath = NSBezierPath(roundedRect: activeRect, xRadius: 1.0, yRadius: 1.0)
            NSColor.black.setFill()
            fillPath.fill()

            return true
        }
        image.isTemplate = true
        return image
    }
}
