import SwiftUI
import AppKit

public enum PetKind { case claude, codex, couple }
public enum PetMood: Equatable { case idle, working, permission, happy, tired, sleeping }


/// Look of the couple characters. Values index into the palettes below so they persist as small integers.
public struct CoupleStyle: Codable, Equatable {
    public var hijab = 0, girlSkin = 0, top = 0, glasses = true
    public var hair = 0, boySkin = 0, shirt = 0, watch = true
    public init() {}
    
    public static let skins: [NSColor] = [
        NSColor(red: 0.922, green: 0.749, blue: 0.620, alpha: 1), NSColor(red: 0.960, green: 0.800, blue: 0.680, alpha: 1),
        NSColor(red: 0.851, green: 0.635, blue: 0.478, alpha: 1), NSColor(red: 0.620, green: 0.430, blue: 0.320, alpha: 1)]
    public static let hijabs: [NSColor] = [
        NSColor(red: 0.847, green: 0.706, blue: 0.737, alpha: 1), NSColor(red: 0.930, green: 0.890, blue: 0.810, alpha: 1),
        NSColor(white: 0.16, alpha: 1), NSColor(red: 0.16, green: 0.21, blue: 0.40, alpha: 1),
        NSColor(red: 0.55, green: 0.70, blue: 0.58, alpha: 1), NSColor(red: 0.66, green: 0.52, blue: 0.70, alpha: 1)]
    /// Base color and stripe or pattern color
    public static let tops: [(NSColor, NSColor)] = [
        (NSColor(red: 0.612, green: 0.765, blue: 0.910, alpha: 1), NSColor(red: 0.910, green: 0.604, blue: 0.627, alpha: 1)),
        (NSColor(red: 0.940, green: 0.600, blue: 0.480, alpha: 1), NSColor(red: 0.176, green: 0.294, blue: 0.231, alpha: 1)),
        (NSColor(red: 0.690, green: 0.800, blue: 0.650, alpha: 1), NSColor(red: 0.930, green: 0.930, blue: 0.900, alpha: 1)),
        (NSColor(red: 0.760, green: 0.700, blue: 0.880, alpha: 1), NSColor(red: 0.950, green: 0.800, blue: 0.850, alpha: 1))]
    public static let hairs: [NSColor] = [
        NSColor(red: 0.106, green: 0.106, blue: 0.122, alpha: 1), NSColor(red: 0.260, green: 0.170, blue: 0.110, alpha: 1),
        NSColor(red: 0.520, green: 0.320, blue: 0.170, alpha: 1), NSColor(red: 0.650, green: 0.650, blue: 0.670, alpha: 1)]
    public static let shirts: [NSColor] = [
        NSColor(red: 0.165, green: 0.208, blue: 0.400, alpha: 1), NSColor(red: 0.140, green: 0.300, blue: 0.220, alpha: 1),
        NSColor(white: 0.12, alpha: 1), NSColor(red: 0.480, green: 0.150, blue: 0.180, alpha: 1),
        NSColor(white: 0.88, alpha: 1)]
    
    func clamped(_ i: Int, _ count: Int) -> Int { min(max(i, 0), count - 1) }
    
    var girlPalette: [Character: NSColor] {
        let skin = Self.skins[clamped(girlSkin, Self.skins.count)]
        let top = Self.tops[clamped(self.top, Self.tops.count)]
        return ["H": Self.hijabs[clamped(hijab, Self.hijabs.count)], "F": skin,
                "G": glasses ? NSColor(red: 0.478, green: 0.353, blue: 0.290, alpha: 1) : skin,
                "B": top.0, "s": top.1, "J": NSColor(red: 0.435, green: 0.608, blue: 0.788, alpha: 1), "S": NSColor(white: 0.95, alpha: 1)]
    }
    
    var boyPalette: [Character: NSColor] {
        let skin = Self.skins[clamped(boySkin, Self.skins.count)]
        return ["K": Self.hairs[clamped(hair, Self.hairs.count)], "F": skin, "k": NSColor(white: 0.13, alpha: 1),
                "N": Self.shirts[clamped(shirt, Self.shirts.count)],
                "w": watch ? NSColor(red: 0.753, green: 0.769, blue: 0.800, alpha: 1) : skin,
                "P": NSColor(white: 0.15, alpha: 1), "Z": NSColor(white: 0.33, alpha: 1)]
    }
}

/// Original pixel pets, animated by Core Animation so the app does no per-frame work.
/// Calm moods only move when `lively` is set (the AI tab); events always move.
public struct PetView: NSViewRepresentable {
    let kind: PetKind
    let mood: PetMood
    let lively: Bool
    let style: CoupleStyle
    
    public init(kind: PetKind, mood: PetMood, lively: Bool, style: CoupleStyle = CoupleStyle()) {
        self.kind = kind
        self.mood = mood
        self.lively = lively
        self.style = style
    }
    
    public func makeNSView(context: Context) -> PetLayerView { PetLayerView() }
    
    public func updateNSView(_ view: PetLayerView, context: Context) {
        view.configure(kind: kind, mood: mood, lively: lively, style: style)
    }
}

public final class PetLayerView: NSView {
    private typealias R = (CGFloat, CGFloat, CGFloat, CGFloat)
    private struct Setup: Equatable { let kind: PetKind; let mood: PetMood; let lively: Bool; let size: CGSize; let style: CoupleStyle }
    
    private var wanted: (PetKind, PetMood, Bool, CoupleStyle) = (.claude, .idle, false, CoupleStyle())
    private var built: Setup?
    
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }
    
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    
    // Clicks go to the SwiftUI view underneath
    public override func hitTest(_ point: NSPoint) -> NSView? { nil }
    
    func configure(kind: PetKind, mood: PetMood, lively: Bool, style: CoupleStyle) {
        wanted = (kind, mood, lively, style)
        needsLayout = true
    }
    
    public override func layout() {
        super.layout()
        rebuild()
    }
    
    // Core Animation drops animations when a layer leaves the window
    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        built = nil
        needsLayout = true
    }
    
    private func rebuild() {
        let (kind, mood, lively, style) = wanted
        let setup = Setup(kind: kind, mood: mood, lively: lively, size: bounds.size, style: style)
        guard setup != built, bounds.width > 0, let root = layer else { return }
        built = setup
        root.sublayers?.forEach { $0.removeFromSuperlayer() }
        if kind == .couple { rebuildCouple(root: root, mood: mood, lively: lively, style: style); return }
        
        let body = CALayer()
        body.frame = bounds
        root.addSublayer(body)
        
        let coral = NSColor(red: 0.94, green: 0.60, blue: 0.48, alpha: 1)
        let teal = NSColor(red: 0.36, green: 0.79, blue: 0.65, alpha: 1)
        var skin = kind == .claude ? coral : teal
        if mood == .sleeping { skin = skin.blended(withFraction: 0.45, of: .darkGray) ?? skin }
        let eyeColor = kind == .claude ? NSColor.black : NSColor(red: 0.62, green: 0.88, blue: 0.80, alpha: 1)
        
        if kind == .claude {
            add([(4, 3, 16, 12), (4, 0, 4, 3), (16, 0, 4, 3), (1, 8, 3, 4), (20, 8, 3, 4), (6, 15, 3, 3), (15, 15, 3, 3)], skin, to: body)
        } else {
            add([(6, 2, 12, 2), (4, 4, 16, 10), (6, 14, 12, 2), (11, 0, 2, 2), (7, 16, 3, 2), (14, 16, 3, 2)], skin, to: body)
            add([(6, 5, 12, 8)], NSColor(red: 0.02, green: 0.20, blue: 0.17, alpha: 1), to: body)
        }
        
        let eyes: [R]
        switch mood {
        case .tired, .sleeping: eyes = [(7, 9, 4, 1), (13, 9, 4, 1)]
        case .happy: eyes = [(7, 8, 1, 2), (8, 7, 2, 1), (10, 8, 1, 2), (13, 8, 1, 2), (14, 7, 2, 1), (16, 8, 1, 2)]
        case .permission: eyes = [(8, 6, 2, 4), (14, 6, 2, 4), (11, 11, 2, 2)]
        case .working: eyes = [(8, 8, 2, 2), (14, 8, 2, 2)]
        case .idle: eyes = [(8, 7, 2, 3), (14, 7, 2, 3)]
        }
        let eyeLayer = add(eyes, eyeColor, to: body)
        
        let weekday = Calendar.current.component(.weekday, from: Date())
        if weekday == 1 || weekday == 7 {
            add([(9, 0, 6, 2), (8, 2, 8, 1)], NSColor.systemPurple, to: body)
        }
        
        let calm = mood == .idle || mood == .tired || mood == .sleeping
        if calm && !lively { return }
        let unit = bounds.height / 18
        
        switch mood {
        case .idle:
            loop(body, "transform.translation.y", [0, unit * 1.2, 0], 1.6)
            let blink = CAKeyframeAnimation(keyPath: "opacity")
            blink.values = [1, 1, 0, 1]
            blink.keyTimes = [0, 0.92, 0.95, 1]
            blink.duration = 3.5
            blink.repeatCount = .infinity
            eyeLayer.add(blink, forKey: "blink")
        case .working:
            add([(3, 15, 18, 3)], .gray, to: body)
            let left = add([(6, 13, 3, 2)], .white, to: body)
            let right = add([(15, 13, 3, 2)], .white, to: body)
            loop(left, "transform.translation.y", [0, -unit * 1.5, 0], 0.32)
            loop(right, "transform.translation.y", [-unit * 1.5, 0, -unit * 1.5], 0.32)
        case .permission:
            add([(22, 0, 2, 5), (22, 6, 2, 2)], .systemOrange, to: body)
            loop(body, "transform.translation.y", [0, unit * 4, 0, 0], 0.7)
        case .happy:
            loop(body, "transform.translation.y", [0, unit * 3, 0], 0.5)
        case .tired:
            let drop = add([(21, 2, 2, 3)], .systemBlue, to: body)
            loop(drop, "transform.translation.y", [0, -unit * 7], 1.4)
            loop(drop, "opacity", [1, 0], 1.4)
        case .sleeping:
            let z = add([(19, 0, 4, 1), (21, 1, 1, 1), (20, 2, 1, 1), (19, 3, 4, 1)], .systemBlue, to: body)
            loop(z, "transform.translation.y", [0, unit * 4], 2.0)
            loop(z, "opacity", [1, 0], 2.0)
        }
    }
    

    // MARK: - Couple (two 12 x 20 chibi sprites side by side, 26 x 20 grid)
    private static let girlRows = [
        "....HHHH....", "...HHHHHH...", "..HHHHHHHH..", "..HHFFFFHH..", "..HGGFFGGH..", "..HHFFFFHH..",
        "..HHHHHHHH..", ".HHHHHHHHHH.", ".HHBBBBBBHH.", "..BBsBBsBB..", ".FBBBBBBBBF.", "..BBsBBsBB..",
        "..JJJJJJJJ..", "..JJJJJJJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..",
        "..SSS..SSS..", "..SSS..SSS.."]
    private static let boyRows = [
        "...KKKKKK...", "..KKKKKKKK..", "..KKKKKKKK..", "..KFFFFFFK..", "..FFkFFkFF..", "..FFFFFFFF..",
        "...FFFFFF...", "....FFFF....", "..NNNNNNNN..", ".NNNNNNNNNN.", ".NNNNNNNNNN.", ".FNNNNNNNNF.",
        ".wNNNNNNNNF.", "..PPPPPPPP..", "..PPPPPPPP..", "..PPP..PPP..", "..PPP..PPP..", "..PPP..PPP..",
        "..ZZZ..ZZZ..", "..ZZZ..ZZZ.."]
    
    private func character(_ rows: [String], _ palette: [Character: NSColor], column: Int, cell: CGFloat, in root: CALayer) -> CALayer {
        let holder = CALayer()
        holder.frame = bounds
        root.addSublayer(holder)
        var paths: [Character: CGMutablePath] = [:]
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where palette[ch] != nil {
                let path = paths[ch] ?? CGMutablePath()
                path.addRect(CGRect(x: CGFloat(column + x) * cell, y: bounds.height - CGFloat(y + 1) * cell, width: cell, height: cell))
                paths[ch] = path
            }
        }
        for (ch, path) in paths {
            let shape = CAShapeLayer()
            shape.frame = bounds
            shape.path = path
            shape.fillColor = palette[ch]?.cgColor
            holder.addSublayer(shape)
        }
        return holder
    }
    
    private func rebuildCouple(root: CALayer, mood: PetMood, lively: Bool, style: CoupleStyle) {
        let cell = min(bounds.width / 26, bounds.height / 20)
        let girl = character(Self.girlRows, style.girlPalette, column: 0, cell: cell, in: root)
        let boy = character(Self.boyRows, style.boyPalette, column: 14, cell: cell, in: root)
        let sleepy = mood == .sleeping || mood == .tired
        if sleepy { girl.opacity = 0.6; boy.opacity = 0.6 }
        
        let calm = mood == .idle || mood == .tired || mood == .sleeping
        if calm && !lively { return }
        
        switch mood {
        case .idle:
            loop(girl, "transform.translation.y", [0, cell, 0], 1.6)
            let boyBob = CAKeyframeAnimation(keyPath: "transform.translation.y")
            boyBob.values = [0, cell, 0]
            boyBob.duration = 1.6
            boyBob.beginTime = CACurrentMediaTime() + 0.5
            boyBob.fillMode = .backwards
            boyBob.repeatCount = .infinity
            boy.add(boyBob, forKey: "bob")
        case .working:
            loop(girl, "transform.translation.y", [0, cell * 0.8, 0], 0.32)
            loop(boy, "transform.translation.y", [cell * 0.8, 0, cell * 0.8], 0.32)
        case .permission:
            let mark = CAShapeLayer()
            let path = CGMutablePath()
            path.addRect(CGRect(x: 12 * cell, y: bounds.height - 6 * cell, width: 2 * cell, height: 5 * cell))
            path.addRect(CGRect(x: 12 * cell, y: bounds.height - 9 * cell, width: 2 * cell, height: 2 * cell))
            mark.path = path
            mark.fillColor = NSColor.systemOrange.cgColor
            root.addSublayer(mark)
            loop(girl, "transform.translation.y", [0, cell * 3, 0, 0], 0.7)
            loop(mark, "opacity", [1, 0.2, 1], 0.7)
        case .happy:
            loop(girl, "transform.translation.y", [0, cell * 3, 0], 0.5)
            loop(boy, "transform.translation.y", [cell * 3, 0, cell * 3], 0.5)
        case .tired, .sleeping:
            let z = CAShapeLayer()
            let path = CGMutablePath()
            path.addRect(CGRect(x: 11 * cell, y: bounds.height - 3 * cell, width: 4 * cell, height: cell))
            path.addRect(CGRect(x: 13 * cell, y: bounds.height - 4 * cell, width: cell, height: cell))
            path.addRect(CGRect(x: 12 * cell, y: bounds.height - 5 * cell, width: cell, height: cell))
            path.addRect(CGRect(x: 11 * cell, y: bounds.height - 6 * cell, width: 4 * cell, height: cell))
            z.path = path
            z.fillColor = NSColor.systemBlue.cgColor
            root.addSublayer(z)
            loop(z, "transform.translation.y", [0, cell * 4], 2.0)
            loop(z, "opacity", [1, 0], 2.0)
        }
    }
    
    /// Rectangles use a 24 x 18 grid with the origin at the top left
    @discardableResult
    private func add(_ rects: [R], _ color: NSColor, to parent: CALayer) -> CAShapeLayer {
        let sx = bounds.width / 24, sy = bounds.height / 18
        let path = CGMutablePath()
        for r in rects {
            path.addRect(CGRect(x: r.0 * sx, y: bounds.height - (r.1 + r.3) * sy, width: r.2 * sx, height: r.3 * sy))
        }
        let shape = CAShapeLayer()
        shape.frame = bounds
        shape.path = path
        shape.fillColor = color.cgColor
        parent.addSublayer(shape)
        return shape
    }
    
    private func loop(_ target: CALayer, _ keyPath: String, _ values: [CGFloat], _ duration: Double) {
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        animation.duration = duration
        animation.repeatCount = .infinity
        target.add(animation, forKey: keyPath)
    }
}
