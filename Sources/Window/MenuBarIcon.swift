import Cocoa

/// The notch silhouette from docs/brand/icon-small.svg, as a template image so the menu bar tints it.
enum MenuBarIcon {
    static let image: NSImage = {
        // Source artwork bounds inside the 96x96 SVG: x 12...84, y 36...60
        let size = NSSize(width: 24, height: 8)
        let image = NSImage(size: size, flipped: true) { _ in
            let path = NSBezierPath()
            func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
                NSPoint(x: (x - 12) / 72 * size.width, y: (y - 36) / 24 * size.height)
            }
            func quad(to end: NSPoint, control: NSPoint) {
                let start = path.currentPoint
                path.curve(to: end,
                           controlPoint1: NSPoint(x: start.x + (control.x - start.x) * 2 / 3, y: start.y + (control.y - start.y) * 2 / 3),
                           controlPoint2: NSPoint(x: end.x + (control.x - end.x) * 2 / 3, y: end.y + (control.y - end.y) * 2 / 3))
            }
            path.move(to: point(12, 36))
            path.line(to: point(84, 36))
            path.curve(to: point(80, 41), controlPoint1: point(81, 36), controlPoint2: point(80, 38))
            path.line(to: point(80, 54))
            quad(to: point(74, 60), control: point(80, 60))
            path.line(to: point(22, 60))
            quad(to: point(16, 54), control: point(16, 60))
            path.line(to: point(16, 41))
            path.curve(to: point(12, 36), controlPoint1: point(16, 38), controlPoint2: point(15, 36))
            path.close()
            NSColor.black.setFill()
            path.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "KeyNotch"
        return image
    }()
}
