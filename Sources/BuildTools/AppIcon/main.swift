import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

for (name, size) in [("icon-small", 64), ("icon", 1024)] {
    guard let image = NSImage(contentsOfFile: "docs/brand/\(name).svg"),
          let bitmap = NSBitmapImageRep(
              bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
              colorSpaceName: .deviceRGB,
              bytesPerRow: 0, bitsPerPixel: 0
          ),
          let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        fatalError("Cannot prepare artwork for \(name)")
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    let bounds = NSRect(x: 0, y: 0, width: size, height: size)
    context.cgContext.clear(bounds)
    image.draw(in: bounds, from: .zero, operation: .copy, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()

    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("Cannot encode artwork for \(name)")
    }
    try png.write(to: output.appendingPathComponent("\(name).png"))
}
