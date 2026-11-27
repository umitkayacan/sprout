import AppKit

/// Draws the 1024×1024 app icon: a white page with a green sprout on a fresh green tile, plus a "+" badge.
enum IconRenderer {
    static func write(to url: URL) {
        let size = 1024
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        draw()
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }

    private static func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    private static func draw() {
        // Tile (macOS icon grid: 824pt square, centered)
        let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
        let tilePath = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)
        NSGraphicsContext.saveGraphicsState()
        let drop = NSShadow()
        drop.shadowColor = color(0x000000, 0.28)
        drop.shadowOffset = NSSize(width: 0, height: -12)
        drop.shadowBlurRadius = 28
        drop.set()
        color(0x16A06A).setFill()
        tilePath.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: color(0x4FD68E), ending: color(0x0B8F5E))?.draw(in: tilePath, angle: -90)

        // Page with folded corner
        let page = NSRect(x: 292, y: 210, width: 420, height: 560)
        let fold: CGFloat = 120
        let pagePath = NSBezierPath()
        pagePath.move(to: NSPoint(x: page.minX + 36, y: page.minY))
        pagePath.line(to: NSPoint(x: page.maxX - 36, y: page.minY))
        pagePath.curve(to: NSPoint(x: page.maxX, y: page.minY + 36),
                       controlPoint1: NSPoint(x: page.maxX - 16, y: page.minY),
                       controlPoint2: NSPoint(x: page.maxX, y: page.minY + 16))
        pagePath.line(to: NSPoint(x: page.maxX, y: page.maxY - fold))
        pagePath.line(to: NSPoint(x: page.maxX - fold, y: page.maxY))
        pagePath.line(to: NSPoint(x: page.minX + 36, y: page.maxY))
        pagePath.curve(to: NSPoint(x: page.minX, y: page.maxY - 36),
                       controlPoint1: NSPoint(x: page.minX + 16, y: page.maxY),
                       controlPoint2: NSPoint(x: page.minX, y: page.maxY - 16))
        pagePath.line(to: NSPoint(x: page.minX, y: page.minY + 36))
        pagePath.curve(to: NSPoint(x: page.minX + 36, y: page.minY),
                       controlPoint1: NSPoint(x: page.minX, y: page.minY + 16),
                       controlPoint2: NSPoint(x: page.minX + 16, y: page.minY))
        pagePath.close()
        NSGraphicsContext.saveGraphicsState()
        let pageShadow = NSShadow()
        pageShadow.shadowColor = color(0x04402A, 0.35)
        pageShadow.shadowOffset = NSSize(width: 0, height: -14)
        pageShadow.shadowBlurRadius = 30
        pageShadow.set()
        color(0xFFFFFF).setFill()
        pagePath.fill()
        NSGraphicsContext.restoreGraphicsState()

        let foldPath = NSBezierPath()
        foldPath.move(to: NSPoint(x: page.maxX - fold, y: page.maxY))
        foldPath.line(to: NSPoint(x: page.maxX - fold, y: page.maxY - fold + 24))
        foldPath.curve(to: NSPoint(x: page.maxX - fold + 24, y: page.maxY - fold),
                       controlPoint1: NSPoint(x: page.maxX - fold, y: page.maxY - fold + 10),
                       controlPoint2: NSPoint(x: page.maxX - fold + 10, y: page.maxY - fold))
        foldPath.line(to: NSPoint(x: page.maxX, y: page.maxY - fold))
        foldPath.close()
        color(0xD5EFE2).setFill()
        foldPath.fill()

        // Sprout: stem and two leaves
        let green = color(0x18A86B)
        let stem = NSBezierPath()
        stem.move(to: NSPoint(x: 502, y: 330))
        stem.curve(to: NSPoint(x: 502, y: 520), controlPoint1: NSPoint(x: 498, y: 400), controlPoint2: NSPoint(x: 508, y: 470))
        stem.lineWidth = 26
        stem.lineCapStyle = .round
        green.setStroke()
        stem.stroke()

        func leaf(from base: NSPoint, to tip: NSPoint, bulge: CGFloat) -> NSBezierPath {
            let dx = tip.x - base.x, dy = tip.y - base.y
            let len = hypot(dx, dy)
            let nx = -dy / len * bulge, ny = dx / len * bulge
            let p = NSBezierPath()
            p.move(to: base)
            p.curve(to: tip, controlPoint1: NSPoint(x: base.x + dx * 0.25 + nx, y: base.y + dy * 0.25 + ny),
                    controlPoint2: NSPoint(x: base.x + dx * 0.8 + nx * 0.6, y: base.y + dy * 0.8 + ny * 0.6))
            p.curve(to: base, controlPoint1: NSPoint(x: base.x + dx * 0.8 - nx * 0.6, y: base.y + dy * 0.8 - ny * 0.6),
                    controlPoint2: NSPoint(x: base.x + dx * 0.25 - nx, y: base.y + dy * 0.25 - ny))
            p.close()
            return p
        }
        NSGradient(starting: color(0x5BDB98), ending: color(0x14A066))?
            .draw(in: leaf(from: NSPoint(x: 504, y: 505), to: NSPoint(x: 640, y: 610), bulge: 62), angle: -60)
        NSGradient(starting: color(0x7BE5AE), ending: color(0x22B073))?
            .draw(in: leaf(from: NSPoint(x: 500, y: 470), to: NSPoint(x: 380, y: 560), bulge: 52), angle: -120)

        // Soil line
        let soil = NSBezierPath(roundedRect: NSRect(x: 420, y: 300, width: 170, height: 34), xRadius: 17, yRadius: 17)
        color(0xBFE8D2).setFill()
        soil.fill()

        // "+" badge
        let badge = NSRect(x: 600, y: 170, width: 230, height: 230)
        NSGraphicsContext.saveGraphicsState()
        let badgeShadow = NSShadow()
        badgeShadow.shadowColor = color(0x000000, 0.3)
        badgeShadow.shadowOffset = NSSize(width: 0, height: -8)
        badgeShadow.shadowBlurRadius = 20
        badgeShadow.set()
        let badgePath = NSBezierPath(ovalIn: badge)
        color(0x0A7A50).setFill()
        badgePath.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: color(0x15935F), ending: color(0x066B45))?.draw(in: NSBezierPath(ovalIn: badge), angle: -90)
        color(0xFFFFFF).setStroke()
        let plus = NSBezierPath()
        plus.move(to: NSPoint(x: badge.midX, y: badge.minY + 62))
        plus.line(to: NSPoint(x: badge.midX, y: badge.maxY - 62))
        plus.move(to: NSPoint(x: badge.minX + 62, y: badge.midY))
        plus.line(to: NSPoint(x: badge.maxX - 62, y: badge.midY))
        plus.lineWidth = 30
        plus.lineCapStyle = .round
        plus.stroke()
        let ring = NSBezierPath(ovalIn: badge.insetBy(dx: 6, dy: 6))
        ring.lineWidth = 12
        color(0xFFFFFF, 0.9).setStroke()
        ring.stroke()
    }
}
