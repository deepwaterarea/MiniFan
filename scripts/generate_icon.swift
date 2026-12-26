import AppKit

// Generates MiniFan.icns: dark rounded tile with a white fan glyph.
// Usage: swift generate_icon.swift <output-dir>

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources"
let fm = FileManager.default
let iconset = (outDir as NSString).appendingPathComponent("AppIcon.iconset")
try? fm.createDirectory(atPath: iconset, withIntermediateDirectories: true)

func render(size: CGFloat) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else { img.unlockFocus(); return img }

    let s = size
    let margin = s * 0.075
    let rect = NSRect(x: margin, y: margin, width: s - margin * 2, height: s - margin * 2)
    let radius = (s - margin * 2) * 0.225

    let tile = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    let colors = [
        NSColor(calibratedRed: 0.11, green: 0.16, blue: 0.24, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.20, green: 0.29, blue: 0.40, alpha: 1).cgColor
    ] as CFArray
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0])!
    ctx.saveGState()
    tile.addClip()
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])
    ctx.restoreGState()

    // fan glyph
    let glyphSize = (s - margin * 2) * 0.62
    if let base = NSImage(systemSymbolName: "fan.fill", accessibilityDescription: nil) {
        let config = NSImage.SymbolConfiguration(pointSize: glyphSize, weight: .medium)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
        if let glyph = base.withSymbolConfiguration(config) {
            let gw = glyph.size.width, gh = glyph.size.height
            glyph.draw(in: NSRect(x: (s - gw) / 2, y: (s - gh) / 2, width: gw, height: gh))
        }
    }
    img.unlockFocus()
    return img
}

func pngData(_ image: NSImage, pixel: Int) -> Data? {
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixel, pixelsHigh: pixel,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
    rep.size = NSSize(width: pixel, height: pixel)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: pixel, height: pixel))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let variants: [(String, CGFloat)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024)
]
for (name, px) in variants {
    let img = render(size: px)
    if let data = pngData(img, pixel: Int(px)) {
        try? data.write(to: URL(fileURLWithPath: iconset + "/" + name + ".png"))
    }
}
let icnsPath = (outDir as NSString).appendingPathComponent("AppIcon.icns")
let p = Process()
p.launchPath = "/usr/bin/iconutil"
p.arguments = ["-c", "icns", iconset, "-o", icnsPath]
try? p.run()
p.waitUntilExit()
// big preview for visual check
if let data = pngData(render(size: 1024), pixel: 1024) {
    try? data.write(to: URL(fileURLWithPath: outDir + "/icon_preview_1024.png"))
}
print("iconutil exit:", p.terminationStatus)
