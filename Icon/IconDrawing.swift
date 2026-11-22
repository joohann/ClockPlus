import AppKit

/// Draws the app icon at any size (macOS icon grid: 1024 canvas, 824 body, radius 185):
/// a white clock at ten past ten on a dark squircle, with a blue plus badge.
enum IconDrawing {
    static func image(size: CGFloat) -> NSBitmapImageRep {
        let px = Int(size)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.scaleBy(x: size / 1024, y: size / 1024)
        draw(ctx)
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    private static let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    private static let top = NSColor(red: 0.16, green: 0.17, blue: 0.22, alpha: 1)
    private static let bottom = NSColor(red: 0.07, green: 0.07, blue: 0.10, alpha: 1)
    private static let accent = NSColor(red: 0.04, green: 0.52, blue: 1.0, alpha: 1)
    private static let ink = NSColor(white: 0.12, alpha: 1)

    private static func draw(_ ctx: CGContext) {
        squircle(ctx)

        // Clock face with hour ticks and hands at ten past ten.
        let center = CGPoint(x: 512, y: 512), radius: CGFloat = 300
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: circle(center, radius))
        ticks(ctx, center, radius - 40)
        hands(ctx, center, radius - 40)

        // Plus badge, cut out of the face by a ring in the background colour.
        let badge = CGPoint(x: 730, y: 300), badgeRadius: CGFloat = 125
        ctx.setFillColor(bottom.cgColor)
        ctx.fillEllipse(in: circle(badge, badgeRadius + 22))
        ctx.setFillColor(accent.cgColor)
        ctx.fillEllipse(in: circle(badge, badgeRadius))
        ctx.setStrokeColor(NSColor.white.cgColor)
        ctx.setLineWidth(38)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: badge.x - 60, y: badge.y))
        ctx.addLine(to: CGPoint(x: badge.x + 60, y: badge.y))
        ctx.move(to: CGPoint(x: badge.x, y: badge.y - 60))
        ctx.addLine(to: CGPoint(x: badge.x, y: badge.y + 60))
        ctx.strokePath()
    }

    private static func squircle(_ ctx: CGContext) {
        let path = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: NSColor.black.withAlphaComponent(0.3).cgColor)
        ctx.addPath(path)
        ctx.setFillColor(top.cgColor)
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                  colors: [top.cgColor, bottom.cgColor] as CFArray, locations: nil)!
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
        ctx.restoreGState()
    }

    private static func ticks(_ ctx: CGContext, _ center: CGPoint, _ radius: CGFloat) {
        ctx.setStrokeColor(NSColor(white: 0.2, alpha: 1).cgColor)
        ctx.setLineCap(.round)
        ctx.setLineWidth(16)
        for hour in 0..<12 {
            let angle = CGFloat(hour) * .pi / 6
            let inner = radius * (hour % 3 == 0 ? 0.84 : 0.91)
            ctx.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
            ctx.addLine(to: CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius))
            ctx.strokePath()
        }
    }

    private static func hands(_ ctx: CGContext, _ center: CGPoint, _ radius: CGFloat) {
        ctx.setStrokeColor(ink.cgColor)
        ctx.setLineCap(.round)
        // (position on the dial 0…1, length, width): hour hand at 10, minute hand at 2.
        for (turn, length, width) in [(10.0 / 12, radius * 0.50, 30.0), (10.0 / 60, radius * 0.74, 22.5)] as [(CGFloat, CGFloat, CGFloat)] {
            let angle = .pi / 2 - turn * 2 * .pi
            ctx.setLineWidth(width)
            ctx.move(to: center)
            ctx.addLine(to: CGPoint(x: center.x + cos(angle) * length, y: center.y + sin(angle) * length))
            ctx.strokePath()
        }
        ctx.setFillColor(ink.cgColor)
        ctx.fillEllipse(in: circle(center, 24))
    }

    private static func circle(_ center: CGPoint, _ radius: CGFloat) -> CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }
}
