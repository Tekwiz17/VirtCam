import AppKit

let folder = URL(fileURLWithPath: "build/VirtCam.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = size * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let t = NSAffineTransform(); t.scale(by: CGFloat(px)/256)
        t.concat()
        NSColor(srgbRed: 0.08, green: 0.14, blue: 0.15, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 15, y: 15, width: 226, height: 226), xRadius: 50, yRadius: 50).fill()
        NSColor(srgbRed: 0.77, green: 0.97, blue: 0.61, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 46, y: 83, width: 120, height: 90), xRadius: 22, yRadius: 22).fill()
        let lens = NSBezierPath()
        lens.move(to: NSPoint(x: 174,y: 145))
        lens.line(to: NSPoint(x: 208,y: 165))
        lens.line(to: NSPoint(x: 208,y: 91))
        lens.line(to: NSPoint(x: 174,y: 111))
        lens.close(); lens.fill()
        NSColor(srgbRed: 0.08, green: 0.14, blue: 0.15, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: 62, y: 143, width: 12, height: 12)).fill()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
    }
}
