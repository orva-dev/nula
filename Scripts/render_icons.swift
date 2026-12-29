#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

func savePNG(_ image: CGImage, to url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "NulaIcons", code: 1)
    }
    try data.write(to: url, options: .atomic)
}

func squirclePath(in rect: CGRect, cornerRadius r: CGFloat) -> CGPath {
    NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).cgPath
}

/// Nula's signature single-shape "Eclipse Zero" mark (0...1024 coordinate space).
/// One pure continuous geometric shape: zero layers, zero clutter, razor-sharp from 16px to 1024px.
func drawNulaMark(in ctx: CGContext, color: CGColor, scale: CGFloat = 1.0) {
    let cx: CGFloat = 512
    let cy: CGFloat = 512
    let outerR: CGFloat = 266 * scale
    let innerR: CGFloat = 158 * scale
    // Subtle optical shift down-right creates a serene crescent zero (min wall ~46px -> never breaks at 16px!)
    let dx: CGFloat = 46 * scale
    let dy: CGFloat = 42 * scale

    let path = CGMutablePath()
    path.addEllipse(in: CGRect(x: cx - outerR, y: cy - outerR, width: outerR * 2, height: outerR * 2))
    path.addEllipse(in: CGRect(x: cx + dx - innerR, y: cy + dy - innerR, width: innerR * 2, height: innerR * 2))

    ctx.saveGState()
    ctx.addPath(path)
    ctx.setFillColor(color)
    ctx.fillPath(using: .evenOdd)
    ctx.restoreGState()
}

func renderAppIcon(size: Int) -> CGImage {
    let s = CGFloat(size)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil, width: size, height: size,
        bitsPerComponent: 8, bytesPerRow: 0,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: s / 1024.0, y: -s / 1024.0)

    let plateRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let platePath = squirclePath(in: plateRect, cornerRadius: 185)

    // Grounded soft macOS icon shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -16),
        blur: 28,
        color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.16)
    )
    ctx.addPath(platePath)
    ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // Pure luminous white squircle plate
    ctx.saveGState()
    ctx.addPath(platePath)
    ctx.clip()

    let plateGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(srgbRed: 1.000, green: 1.000, blue: 1.000, alpha: 1.0),
            CGColor(srgbRed: 0.980, green: 0.982, blue: 0.986, alpha: 1.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(plateGrad, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])

    // Single sculptural matte-black Nula Eclipse Zero emblem
    let ink = CGColor(srgbRed: 0.045, green: 0.047, blue: 0.055, alpha: 1.0)
    drawNulaMark(in: ctx, color: ink, scale: 1.0)

    // Hairline border so the white squircle reads cleanly on light backgrounds
    ctx.addPath(squirclePath(in: plateRect.insetBy(dx: 2, dy: 2), cornerRadius: 183))
    ctx.setStrokeColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.065))
    ctx.setLineWidth(4)
    ctx.strokePath()

    ctx.restoreGState()
    return ctx.makeImage()!
}

func renderMark(size: Int) -> CGImage {
    let s = CGFloat(size)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil, width: size, height: size,
        bitsPerComponent: 8, bytesPerRow: 0,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: s / 1024.0, y: -s / 1024.0)

    let black = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
    drawNulaMark(in: ctx, color: black, scale: 1.56)
    return ctx.makeImage()!
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let brandDir = root.appendingPathComponent("Brand")
let resDir = root.appendingPathComponent("Resources")
let iconsetDir = brandDir.appendingPathComponent("AppIcon.iconset")

try FileManager.default.createDirectory(at: brandDir, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: resDir, withIntermediateDirectories: true)
try? FileManager.default.removeItem(at: iconsetDir)
try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

let master = renderAppIcon(size: 1024)
try savePNG(master, to: brandDir.appendingPathComponent("NulaIcon-1024.png"))

let sizes: [(String, Int)] = [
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
for (name, px) in sizes {
    try savePNG(renderAppIcon(size: px), to: iconsetDir.appendingPathComponent(name))
}

try savePNG(renderMark(size: 256), to: resDir.appendingPathComponent("Mark.png"))

// Clean SVG exports for Brand & GitHub README
let iconSVG = """
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024" fill="none">
  <rect x="100" y="100" width="824" height="824" rx="185" fill="#FFFFFF" stroke="#000000" stroke-opacity="0.065" stroke-width="4"/>
  <path fill-rule="evenodd" clip-rule="evenodd" d="M512 246C365.092 246 246 365.092 246 512C246 658.908 365.092 778 512 778C658.908 778 778 658.908 778 512C778 365.092 658.908 246 512 246ZM558 396C470.739 396 400 466.739 400 554C400 641.261 470.739 712 558 712C645.261 712 716 641.261 716 554C716 466.739 645.261 396 558 396Z" fill="#0B0C0E"/>
</svg>
"""
let markSVG = """
<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256" fill="none">
  <path fill-rule="evenodd" clip-rule="evenodd" d="M128 24C70.562 24 24 70.562 24 128C24 185.438 70.562 232 128 232C185.438 232 232 185.438 232 128C232 70.562 185.438 24 128 24ZM146 82.6C111.88 82.6 84.2 110.28 84.2 144.4C84.2 178.52 111.88 206.2 146 206.2C180.12 206.2 207.8 178.52 207.8 144.4C207.8 110.28 180.12 82.6 146 82.6Z" fill="currentColor"/>
</svg>
"""
try iconSVG.write(to: brandDir.appendingPathComponent("NulaIcon.svg"), atomically: true, encoding: .utf8)
try markSVG.write(to: brandDir.appendingPathComponent("NulaMark.svg"), atomically: true, encoding: .utf8)
print("Rendered Nula Eclipse Zero iconset, Mark.png, and SVGs.")
