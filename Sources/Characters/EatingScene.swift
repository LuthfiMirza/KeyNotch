import Cocoa
import SwiftUI

/// The detailed "eating with a matcha" scene for a hijab character, drawn on a 34 x 48 grid
/// in the character's own colors. Two frames, swapped by Core Animation.
enum EatingScene {
    static let width = 34
    static let height = 48

    static func frames(for profile: CharacterProfile) -> [CGImage] {
        [false, true].compactMap { frame(for: profile, biting: $0) }
    }

    private static func frame(for profile: CharacterProfile, biting: Bool) -> CGImage? {
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: NSColor) {
            context.setFillColor(color.cgColor)
            context.fill(CGRect(x: x, y: height - y - h, width: w, height: h))
        }
        func rgb(_ hex: Int) -> NSColor {
            NSColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }

        let palette = SpriteArt.smallPalette(for: profile)
        let hijab = palette["H"]?.nsColor ?? rgb(0x2E2A34)
        let fold = hijab.blended(withFraction: 0.12, of: .white) ?? hijab
        let skin = palette["F"]?.nsColor ?? rgb(0xD8A57C)
        let top = palette["B"]?.nsColor ?? rgb(0x26232B)
        let ink = rgb(0x222222)
        let gold = rgb(0xE8C35A)

        // Body, striped placket and silver buttons
        fill(9, 21, 16, 15, top)
        for y in stride(from: 27, to: 35, by: 2) { fill(15, y, 3, 1, rgb(0xE8E4DA)) }
        for y in [27, 30, 33] { fill(19, y, 1, 1, rgb(0xD5D8DE)) }

        // Hijab
        fill(11, 2, 12, 1, hijab); fill(9, 3, 16, 2, hijab); fill(8, 5, 18, 1, hijab)
        fill(7, 6, 20, 13, hijab); fill(8, 19, 18, 2, hijab)
        fill(9, 4, 3, 1, fold); fill(8, 7, 1, 8, fold)

        // Face, eyes looking down at the food
        fill(12, 7, 10, 1, skin); fill(11, 8, 12, 10, skin); fill(12, 18, 10, 1, skin); fill(14, 19, 6, 1, skin)
        fill(13, 10, 3, 1, rgb(0x4A342A)); fill(18, 10, 3, 1, rgb(0x4A342A))
        if profile.glasses {
            for x in [11, 18] {
                fill(x, 12, 6, 5, rgb(0xBDB4C6))
                fill(x + 1, 13, 4, 3, rgb(0xF0D3DC))
            }
            fill(17, 13, 1, 1, rgb(0xBDB4C6)); fill(11, 12, 1, 1, gold); fill(23, 12, 1, 1, gold)
        }
        fill(13, 15, 2, 1, ink); fill(20, 15, 2, 1, ink)
        if biting { fill(16, 17, 2, 2, rgb(0xB9525A)) } else { fill(16, 18, 2, 1, rgb(0xC0605A)) }

        // Drape falling sideways across the chest
        fill(9, 20, 16, 3, hijab); fill(11, 23, 16, 2, hijab); fill(15, 25, 11, 2, hijab)
        fill(10, 22, 10, 1, fold); fill(14, 24, 10, 1, fold)

        // Table, food box and matcha
        fill(0, 36, 34, 12, rgb(0xE9E5DE)); fill(0, 36, 34, 1, rgb(0xC9C3B8))
        fill(7, 37, 15, 7, .white); fill(8, 38, 13, 5, rgb(0xB98A4E))
        fill(9, 39, 4, 3, rgb(0x8A4F3A)); fill(15, 39, 4, 3, rgb(0xF6F0E4))
        fill(26, 29, 6, 13, rgb(0xDCEBE8)); fill(27, 36, 4, 5, rgb(0x9CBF5A))
        fill(29, 24, 1, 12, rgb(0xF4F4F4)); fill(26, 29, 6, 1, rgb(0xB8CDC9))

        // Spoon hand moves between the box and the mouth
        let hand = biting ? 21 : 35
        fill(6, 23, 3, biting ? 6 : 11, top)
        fill(8, biting ? 25 : 32, 4, 3, top)
        fill(11, hand, 3, 3, skin); fill(13, hand - 1, 3, 1, ink); fill(15, hand - 2, 2, 2, ink)

        // Other hand rests by the box, with a ring
        fill(25, 23, 3, 9, top); fill(21, 32, 5, 3, top); fill(19, 33, 3, 3, skin); fill(20, 34, 1, 1, gold)
        return context.makeImage()
    }

    static func view(for profile: CharacterProfile) -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: width * 2, height: height * 2))
        view.wantsLayer = true
        let images = frames(for: profile)
        guard let layer = view.layer, images.count == 2 else { return view }
        layer.contents = images[0]
        layer.magnificationFilter = .nearest
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let chew = CAKeyframeAnimation(keyPath: "contents")
            chew.values = images
            chew.calculationMode = .discrete
            chew.duration = 1.4
            chew.repeatCount = .infinity
            layer.add(chew, forKey: "chew")
        }
        return view
    }
}

/// Preview of the scene inside Settings
struct EatingPreview: NSViewRepresentable {
    let profile: CharacterProfile

    func makeNSView(context: Context) -> NSView {
        let holder = NSView()
        updateNSView(holder, context: context)
        return holder
    }

    func updateNSView(_ holder: NSView, context: Context) {
        holder.subviews.forEach { $0.removeFromSuperview() }
        holder.addSubview(EatingScene.view(for: profile))
    }
}

/// Shows the scene under the notch for a short while. Never takes clicks.
final class EatingScenePanel {
    static let shared = EatingScenePanel()
    private var panel: NSPanel?
    private var showing = 0

    func show(_ profile: CharacterProfile) {
        show(EatingScene.view(for: profile))
    }

    func show(_ content: NSView, seconds: Double = 30) {
        hide()
        guard let screen = NSScreen.main else { return }
        let size = content.frame.size
        let top = screen.frame.maxY - IslandState.shared.notchHeight
        let frame = NSRect(x: screen.frame.midX - size.width / 2, y: top - size.height,
                           width: size.width, height: size.height)

        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = NSWindow.Level(Int(CGWindowLevelForKey(.statusWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.contentView = content
        panel.orderFrontRegardless()
        self.panel = panel

        let current = showing
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            if self?.showing == current { self?.hide() }
        }
    }

    func hide() {
        showing += 1
        panel?.orderOut(nil)
        panel = nil
    }
}
