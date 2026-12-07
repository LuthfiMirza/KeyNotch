import Cocoa

/// The activities from the approved mockup, drawn on a 44 x 40 grid for up to two characters
enum Activity: String, CaseIterable, Identifiable {
    case walk, coffee, typing, call, celebrate, sleep, dance, eat, highFive, holdHands, umbrella, lowBattery

    var id: String { rawValue }

    var title: String {
        switch self {
        case .walk: return "Jalan"
        case .coffee: return "Ngopi"
        case .typing: return "Ngetik"
        case .call: return "Manggil kamu"
        case .celebrate: return "Selebrasi"
        case .sleep: return "Tidur"
        case .dance: return "Joget"
        case .eat: return "Makan bareng"
        case .highFive: return "Tos"
        case .holdHands: return "Gandengan"
        case .umbrella: return "Payungan"
        case .lowBattery: return "Lemas"
        }
    }

    var needsTwo: Bool { self == .highFive || self == .holdHands }
}

enum ActivityScene {
    static let width = 44
    static let height = 40
    /// Every motion below repeats within this many frames, so the loop has no jump
    static let frameCount = 48
    static let frameDuration = 0.18

    static func frames(_ activity: Activity, profiles: [CharacterProfile]) -> [CGImage] {
        (0..<frameCount).compactMap { image(activity, profiles: Array(profiles.prefix(2)), t: $0) }
    }

    static func view(_ activity: Activity, profiles: [CharacterProfile], scale: Int) -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: width * scale, height: height * scale))
        view.wantsLayer = true
        let images = frames(activity, profiles: profiles)
        guard let layer = view.layer, let first = images.first else { return view }
        layer.contents = first
        layer.magnificationFilter = .nearest
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let loop = CAKeyframeAnimation(keyPath: "contents")
            loop.values = images
            loop.calculationMode = .discrete
            loop.duration = Double(images.count) * frameDuration
            loop.repeatCount = .infinity
            layer.add(loop, forKey: "activity")
        }
        return view
    }

    private enum Arm { case down, up, hold, out }
    private enum Eyes { case open, closed, happy, sad }
    private struct Pose {
        var left = Arm.down
        var right = Arm.down
        var eyes = Eyes.open
        var walk: Int? = nil
        var sit = false
    }

    private static func rgb(_ hex: Int) -> NSColor {
        NSColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    private static func image(_ activity: Activity, profiles: [CharacterProfile], t: Int) -> CGImage? {
        guard !profiles.isEmpty,
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: NSColor) {
            context.setFillColor(color.cgColor)
            context.fill(CGRect(x: x, y: height - y - h, width: w, height: h))
        }
        let pair = profiles.count > 1
        /// Draws the first or second character; a lone character stands in the middle
        func person(_ index: Int, _ x: Int, _ y: Int, _ pose: Pose) {
            guard index < profiles.count else { return }
            draw(profiles[index], x: pair ? x : 11, y: y, pose: pose, fill: fill)
        }

        func mug(_ x: Int, _ y: Int, _ step: Int) {
            fill(x, y, 4, 4, rgb(0xF4F4F4)); fill(x, y, 4, 1, rgb(0x7A4A2A)); fill(x + 4, y + 1, 1, 2, rgb(0xF4F4F4))
            fill(x + 1, y - 2 - step % 3, 1, 1, rgb(0xAAAAAA)); fill(x + 2, y - 4 + step % 2, 1, 1, rgb(0xBBBBBB))
        }
        func heart(_ x: Int, _ y: Int) {
            let red = rgb(0xE2557A)
            fill(x, y, 2, 1, red); fill(x + 3, y, 2, 1, red); fill(x, y + 1, 5, 1, red)
            fill(x + 1, y + 2, 3, 1, red); fill(x + 2, y + 3, 1, 1, red)
        }
        func zed(_ x: Int, _ y: Int) {
            let blue = rgb(0x4A90D9)
            fill(x, y, 4, 1, blue); fill(x + 2, y + 1, 1, 1, blue); fill(x + 1, y + 2, 1, 1, blue); fill(x, y + 3, 4, 1, blue)
        }

        switch activity {
        case .walk:
            person(0, 1, 7 - t % 2, Pose(walk: t))
            person(1, 25, 7 - t % 2, Pose(walk: t + 2))
        case .coffee:
            let sip = (t >> 3) % 2 == 1
            person(0, 1, 7, Pose(right: .hold, eyes: sip ? .happy : .open))
            person(1, 25, 7, Pose(left: .hold, eyes: sip ? .open : .happy))
            mug(pair ? 13 : 23, sip ? 18 : 26, t)
            if pair { mug(28, sip ? 26 : 18, t + 1) }
        case .typing:
            person(0, 1, 7, Pose(left: .hold, right: .hold, sit: true))
            person(1, 25, 7, Pose(left: .hold, right: .hold, sit: true))
            let desks: [Int] = pair ? [6, 30] : [16]
            for i in desks.indices {
                let x = desks[i]
                fill(x, 29, 12, 6, rgb(0x8A8F99)); fill(x + 5, 31, 2, 2, .white); fill(x - 1, 35, 14, 2, rgb(0x5E636D))
                fill(x + ((t + i) % 2 == 1 ? 1 : 9), 28, 2, 1, .white)
            }
        case .call:
            let jump = [0, 3, 5, 3, 0, 0][t % 6]
            person(0, 1, 7 - jump, Pose(right: t % 2 == 1 ? .up : .out))
            person(1, 25, 7, Pose(left: .up))
            if t % 4 < 3 {
                let x = pair ? 21 : 33
                fill(x, 1, 3, 6, rgb(0xEF8A17)); fill(x, 8, 3, 2, rgb(0xEF8A17))
            }
        case .celebrate:
            let jump = [0, 3, 5, 3][t % 4]
            person(0, 1, 7 - jump, Pose(left: .up, right: .up, eyes: .happy))
            person(1, 25, 7 - jump, Pose(left: .up, right: .up, eyes: .happy))
            heart(20, 8 - t % 6); heart(2 + t % 3, 1); heart(38, 2 + t % 4)
        case .sleep:
            person(0, 5, 7, Pose(eyes: .closed, sit: true))
            person(1, 21, 7 + (t >> 3) % 2, Pose(eyes: .closed, sit: true))
            zed(38, 10 - (t >> 1) % 6); zed(2, 6 - (t >> 2) % 4)
        case .dance:
            let beat = (t >> 1) % 2
            person(0, 1 + beat * 2, 7 - beat, Pose(left: beat == 1 ? .up : .down, right: beat == 1 ? .down : .up, eyes: .happy))
            person(1, 25 - beat * 2, 6 + beat, Pose(left: beat == 1 ? .down : .up, right: beat == 1 ? .up : .down, eyes: .happy))
            let y = 8 - t % 6
            let note = rgb(0x7F77DD)
            fill(22, y, 2, 2, note); fill(23, y - 5, 1, 5, note); fill(24, y - 5, 2, 2, note)
        case .eat:
            let bite = (t >> 2) % 2 == 1
            person(0, 1, 7, Pose(right: .hold, eyes: bite ? .happy : .open, sit: true))
            person(1, 25, 7, Pose(left: .hold, eyes: bite ? .open : .happy, sit: true))
            for x in pair ? [9, 28] : [19] {
                fill(x, 31, 7, 3, rgb(0xD85A30)); fill(x + 1, 30, 5, 1, rgb(0xF4E3B0))
            }
            fill(pair ? (bite ? 12 : 13) : 23, bite ? 20 : 28, 1, 3, rgb(0xAAAAAA))
            if pair { fill(bite ? 30 : 31, bite ? 28 : 20, 1, 3, rgb(0xAAAAAA)) }
        case .highFive:
            let hit = (t >> 2) % 2 == 1
            person(0, hit ? 4 : 1, 7, Pose(right: hit ? .out : .up, eyes: hit ? .happy : .open))
            person(1, hit ? 22 : 25, 7, Pose(left: hit ? .out : .up, eyes: hit ? .happy : .open))
            if hit && pair {
                let spark = rgb(0xEF9F27)
                fill(21, 18, 2, 2, spark); fill(21, 13, 2, 3, spark); fill(21, 27, 2, 3, spark)
            }
        case .holdHands:
            person(0, 5, 7 - t % 2, Pose(right: .out, eyes: .happy, walk: t))
            person(1, 22, 7 - t % 2, Pose(left: .out, eyes: .happy, walk: t))
            heart(20, 2 + (t >> 1) % 3)
        case .umbrella:
            person(0, 5, 8, Pose(right: .hold))
            person(1, 21, 8, Pose(left: .up))
            let pink = rgb(0xD4537E)
            fill(8, 3, 28, 3, pink); fill(11, 1, 22, 2, pink); fill(18, 0, 8, 1, pink); fill(22, 6, 1, 14, rgb(0x888888))
            for i in 0..<7 {
                let x = (i * 7 + 1) % 44
                let y = (t * 4 + i * 11) % 48
                if x < 8 || x > 35 || y > 8 { fill(x, y, 1, 2, rgb(0x378ADD)) }
            }
        case .lowBattery:
            person(0, 1, 8, Pose(eyes: .sad))
            person(1, 25, 8, Pose(eyes: .sad))
            fill(17, 1, 11, 6, rgb(0x888888)); fill(18, 2, 9, 4, rgb(0x222222)); fill(28, 3, 1, 2, rgb(0x888888))
            if t % 6 < 4 { fill(19, 3, 2, 2, rgb(0xE24B4A)) }
        }
        return context.makeImage()
    }

    private static func draw(_ profile: CharacterProfile, x: Int, y: Int, pose: Pose,
                             fill: (Int, Int, Int, Int, NSColor) -> Void) {
        let palette = SpriteArt.smallPalette(for: profile)
        let hair = palette["H"]?.nsColor ?? .black
        let cat = profile.kind == .cat
        let skin = (cat ? palette["H"] : palette["F"])?.nsColor ?? .white
        let top = palette["B"]?.nsColor ?? .gray
        let accent = palette["s"]?.nsColor ?? top
        let pants = cat ? hair : (palette[profile.kind == .shortHair ? "P" : "J"]?.nsColor ?? .darkGray)
        let shoe = cat ? hair : rgb(profile.kind == .shortHair ? 0x777777 : 0xF4F4F4)
        let ink = rgb(0x222222)

        let left = x + 3
        let head = y + 1 + (pose.sit ? 3 : 0)
        func part(_ px: Int, _ py: Int, _ w: Int, _ h: Int, _ color: NSColor) { fill(left + px, head + py, w, h, color) }
        func leg(_ px: Int, _ py: Int, _ w: Int, _ h: Int, _ color: NSColor) { fill(left + px, y + py, w, h, color) }

        // Legs
        if pose.sit {
            leg(2, 26, 12, 3, pants); leg(0, 27, 3, 3, shoe); leg(13, 27, 3, 3, shoe)
        } else {
            let step = pose.walk.map { $0 % 4 }
            let liftLeft = step == 1 ? 1 : 0, liftRight = step == 3 ? 1 : 0
            let shift = step == 1 ? -1 : (step == 3 ? 1 : 0)
            leg(4 + shift, 23, 3, 7 - liftLeft, pants); leg(9 - shift, 23, 3, 7 - liftRight, pants)
            leg(3 + shift, 30 - liftLeft, 4, 2, shoe); leg(9 - shift, 30 - liftRight, 4, 2, shoe)
        }

        // Torso
        part(3, 13, 10, 10, top)
        if profile.kind == .shortHair { part(7, 13, 2, 4, accent) } else { part(3, 17, 10, 1, accent); part(3, 20, 10, 1, accent) }

        // Head
        switch profile.kind {
        case .hijab:
            part(4, -1, 8, 1, hair); part(2, 0, 12, 2, hair); part(1, 2, 14, 10, hair)
            part(3, 12, 10, 3, hair); part(5, 15, 6, 1, hair); part(4, 3, 8, 8, skin)
        case .shortHair, .longHair:
            part(4, -1, 7, 1, hair); part(2, 0, 12, 4, hair); part(2, 4, 1, 3, hair); part(13, 4, 1, 3, hair)
            part(3, 3, 10, 8, skin); part(3, 3, 4, 1, hair); part(6, 11, 4, 2, skin)
            if profile.kind == .longHair { part(1, 2, 2, 15, hair); part(13, 2, 2, 15, hair) }
        case .cat:
            part(2, -1, 3, 4, hair); part(11, -1, 3, 4, hair); part(2, 2, 12, 11, hair)
        }

        // Face
        if profile.glasses {
            // Thin light frames around the eyes; solid lenses read as a mask at this size
            let frame = rgb(0xCFC6DA)
            part(5, 5, 2, 1, frame); part(9, 5, 2, 1, frame); part(4, 6, 1, 2, frame); part(11, 6, 1, 2, frame)
            part(5, 8, 2, 1, frame); part(9, 8, 2, 1, frame); part(7, 6, 2, 1, frame)
        }
        switch pose.eyes {
        case .open: part(5, 6, 2, 2, ink); part(9, 6, 2, 2, ink)
        case .closed: part(5, 7, 2, 1, ink); part(9, 7, 2, 1, ink)
        case .happy:
            for px in [5, 9] { part(px, 6, 2, 1, ink); part(px - 1, 7, 1, 1, ink); part(px + 2, 7, 1, 1, ink) }
        case .sad: part(5, 7, 2, 1, ink); part(9, 7, 2, 1, ink); part(6, 6, 1, 1, ink); part(9, 6, 1, 1, ink)
        }
        part(7, 9, 2, 1, pose.eyes == .sad ? ink : rgb(0xC0605A))

        // Arms
        for (side, arm) in [(-1, pose.left), (1, pose.right)] {
            let isLeft = side < 0
            let edge = isLeft ? 1 : 13
            switch arm {
            case .up: part(edge, 9, 2, 7, top); part(edge, 7, 2, 2, skin)
            case .hold: part(edge, 14, 2, 5, top); part(isLeft ? 3 : 10, 18, 3, 2, top); part(isLeft ? 5 : 9, 18, 2, 2, skin)
            case .out: part(isLeft ? -2 : 13, 15, 5, 2, top); part(isLeft ? -3 : 17, 15, 2, 2, skin)
            case .down: part(edge, 14, 2, 7, top); part(edge, 21, 2, 2, skin)
            }
        }
        if profile.watch { part(1, pose.left == .down ? 20 : 18, 2, 1, rgb(0xC0C4CC)) }
    }
}
