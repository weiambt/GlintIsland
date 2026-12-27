import AppKit

// Match the little monitor in the notch, on a graphite glass tile.
let pixels = ["000010000", "010111010", "111111111", "110111011",
              "110111011", "011111110", "001000100"]
for scale in [1, 2] {
    for pt in [16, 32, 128, 256, 512] {
        let side = pt * scale
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        let unit = CGFloat(side)/1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: unit, y: unit)
        let outer = NSBezierPath(roundedRect: NSRect(x: 84,y: 84,width: 856,height: 856),
                                 xRadius: 198, yRadius: 198)
        NSGradient(starting: NSColor(white: 0.21,alpha: 1), ending: NSColor(white: 0.02,alpha: 1))!
            .draw(in: outer,angle: -90)
        NSColor(white: 0.4, alpha: 0.55).setStroke()
        outer.lineWidth = 5
        outer.stroke()
        let mint = NSColor(srgbRed: 0.42, green: 1, blue: 0.76, alpha: 1)
        let glow = NSShadow()
        glow.shadowBlurRadius = 36 * unit
        glow.shadowColor = mint.withAlphaComponent(0.35)
        glow.set()
        mint.setFill()
        for (row,line) in pixels.enumerated() {
            for (column, value) in line.enumerated() where value == "1" {
                NSRect(x: 224 + column*64,y: 672-row*64,width: 64,height: 64).fill()
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let file = ".build/AppIcon.iconset/icon_\(pt)x\(pt)\(suffix).png"
        try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
    }
}
