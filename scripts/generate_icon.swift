#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: generate_icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data? {
    let size = CGFloat(pixelSize)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        return nil
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        return nil
    }

    // Clear canvas
    ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))

    // macOS icon padding & continuous rounded squircle
    let margin = size * 0.085
    let iconRect = CGRect(x: margin, y: margin, width: size - 2 * margin, height: size - 2 * margin)
    let cornerRadius = iconRect.width * 0.225
    let bgPath = CGPath(roundedRect: iconRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    // Deep slate gradient background
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        CGColor(red: 0.11, green: 0.13, blue: 0.18, alpha: 1.0),
        CGColor(red: 0.18, green: 0.21, blue: 0.28, alpha: 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: iconRect.midX, y: iconRect.minY),
            end: CGPoint(x: iconRect.midX, y: iconRect.maxY),
            options: []
        )
    }
    ctx.restoreGState()

    // Subtle rim highlight
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.16))
    ctx.setLineWidth(max(1.0, size * 0.012))
    ctx.strokePath()
    ctx.restoreGState()

    // Inner display grid frame representing 3 equal seamless columns (zero gap)
    let gridRect = iconRect.insetBy(dx: iconRect.width * 0.17, dy: iconRect.height * 0.21)
    let gridRadius = gridRect.width * 0.10
    let gridPath = CGPath(roundedRect: gridRect, cornerWidth: gridRadius, cornerHeight: gridRadius, transform: nil)

    ctx.saveGState()
    ctx.addPath(gridPath)
    ctx.clip()

    let colWidth = gridRect.width / 3.0

    // Left third: MrGoldsmitt signature warm orange (#D35400 -> #E67E22)
    let leftCol = CGRect(x: gridRect.minX, y: gridRect.minY, width: colWidth, height: gridRect.height)
    let accentColors = [
        CGColor(red: 0.827, green: 0.329, blue: 0.0, alpha: 1.0),
        CGColor(red: 0.92, green: 0.49, blue: 0.14, alpha: 1.0)
    ] as CFArray
    if let accentGrad = CGGradient(colorsSpace: colorSpace, colors: accentColors, locations: [0.0, 1.0]) {
        ctx.saveGState()
        ctx.clip(to: leftCol)
        ctx.drawLinearGradient(
            accentGrad,
            start: CGPoint(x: leftCol.midX, y: leftCol.minY),
            end: CGPoint(x: leftCol.midX, y: leftCol.maxY),
            options: []
        )
        ctx.restoreGState()
    }

    // Center third: crisp light frosted pane
    let centerCol = CGRect(x: gridRect.minX + colWidth, y: gridRect.minY, width: colWidth, height: gridRect.height)
    ctx.setFillColor(CGColor(red: 0.94, green: 0.96, blue: 0.99, alpha: 0.88))
    ctx.fill(centerCol)

    // Right third: subtle secondary pane
    let rightCol = CGRect(x: gridRect.minX + colWidth * 2.0, y: gridRect.minY, width: colWidth, height: gridRect.height)
    ctx.setFillColor(CGColor(red: 0.85, green: 0.89, blue: 0.95, alpha: 0.45))
    ctx.fill(rightCol)

    // Crisp hairlines at column boundaries
    ctx.setStrokeColor(CGColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 0.45))
    ctx.setLineWidth(max(1.0, size * 0.010))
    ctx.move(to: CGPoint(x: centerCol.minX, y: gridRect.minY))
    ctx.addLine(to: CGPoint(x: centerCol.minX, y: gridRect.maxY))
    ctx.move(to: CGPoint(x: rightCol.minX, y: gridRect.minY))
    ctx.addLine(to: CGPoint(x: rightCol.minX, y: gridRect.maxY))
    ctx.strokePath()

    ctx.restoreGState()

    // Outer frame border around the 3-column grid
    ctx.saveGState()
    ctx.addPath(gridPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.45))
    ctx.setLineWidth(max(1.0, size * 0.016))
    ctx.strokePath()
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let variants: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, pixels) in variants {
    guard let png = renderIcon(pixelSize: pixels) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    try png.write(to: outputDir.appendingPathComponent(filename))
}
