import SwiftUI
import AppKit

public enum PetKind { case claude, codex }
public enum PetMood: Equatable { case idle, working, permission, happy, tired, sleeping }

/// Original pixel pets, animated by Core Animation so the app does no per-frame work.
/// Calm moods only move when `lively` is set (the AI tab); events always move.
public struct PetView: NSViewRepresentable {
    let kind: PetKind
    let mood: PetMood
    let lively: Bool
    
    public init(kind: PetKind, mood: PetMood, lively: Bool) {
        self.kind = kind
        self.mood = mood
        self.lively = lively
    }
    
    public func makeNSView(context: Context) -> PetLayerView { PetLayerView() }
    
    public func updateNSView(_ view: PetLayerView, context: Context) {
        view.configure(kind: kind, mood: mood, lively: lively)
    }
}

public final class PetLayerView: NSView {
    private typealias R = (CGFloat, CGFloat, CGFloat, CGFloat)
    private struct Setup: Equatable { let kind: PetKind; let mood: PetMood; let lively: Bool; let size: CGSize }
    
    private var wanted: (PetKind, PetMood, Bool) = (.claude, .idle, false)
    private var built: Setup?
    
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }
    
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    
    // Clicks go to the SwiftUI view underneath
    public override func hitTest(_ point: NSPoint) -> NSView? { nil }
    
    func configure(kind: PetKind, mood: PetMood, lively: Bool) {
        wanted = (kind, mood, lively)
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
        let (kind, mood, lively) = wanted
        let setup = Setup(kind: kind, mood: mood, lively: lively, size: bounds.size)
        guard setup != built, bounds.width > 0, let root = layer else { return }
        built = setup
        root.sublayers?.forEach { $0.removeFromSuperlayer() }
        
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
