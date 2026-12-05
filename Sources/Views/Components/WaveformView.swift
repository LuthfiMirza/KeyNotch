import SwiftUI
import AppKit

/// Equalizer glyph animated by Core Animation. The animation runs in the system
/// render server, so the app does no per-frame layout work while music plays.
public struct WaveformView: View {
    let isPlaying: Bool
    let color: Color
    let barCount: Int
    let maxHeight: CGFloat
    
    public init(
        isPlaying: Bool,
        color: Color = .white,
        barCount: Int = 4,
        maxHeight: CGFloat = 15
    ) {
        self.isPlaying = isPlaying
        self.color = color
        self.barCount = barCount
        self.maxHeight = maxHeight
    }
    
    public var body: some View {
        WaveformLayerRepresentable(
            isPlaying: isPlaying,
            color: NSColor(color),
            barCount: barCount,
            maxHeight: maxHeight
        )
        .frame(width: WaveformLayerView.width(for: barCount), height: maxHeight)
    }
}

private struct WaveformLayerRepresentable: NSViewRepresentable {
    let isPlaying: Bool
    let color: NSColor
    let barCount: Int
    let maxHeight: CGFloat
    
    func makeNSView(context: Context) -> WaveformLayerView {
        WaveformLayerView()
    }
    
    func updateNSView(_ view: WaveformLayerView, context: Context) {
        view.configure(isPlaying: isPlaying, color: color, barCount: barCount, maxHeight: maxHeight)
    }
}

private final class WaveformLayerView: NSView {
    private static let barWidth: CGFloat = 3.0
    private static let spacing: CGFloat = 2.8
    private static let animationKey = "waveform"
    
    // Resting heights matching authentic Apple Music equalizer glyph
    private let restingHeights: [CGFloat] = [0.38, 0.75, 1.0, 0.6]
    // Distinct target heights for organic non-uniform audio spectrum feel
    private let targetHeights: [CGFloat] = [0.95, 0.35, 0.85, 0.45]
    // Non-harmonic cycle durations so bars never pulse in robotic lockstep
    private let cycleDurations: [Double] = [0.45, 0.34, 0.52, 0.39]
    private let delays: [Double] = [0.0, 0.08, 0.04, 0.12]
    
    private var bars: [CALayer] = []
    private var isPlaying = false
    private var maxHeight: CGFloat = 15
    
    static func width(for count: Int) -> CGFloat {
        CGFloat(count) * barWidth + CGFloat(max(0, count - 1)) * spacing
    }
    
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // Let clicks fall through to the SwiftUI tap gesture underneath
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    
    func configure(isPlaying: Bool, color: NSColor, barCount: Int, maxHeight: CGFloat) {
        let needsRebuild = bars.count != barCount || self.maxHeight != maxHeight
        let stateChanged = self.isPlaying != isPlaying
        self.isPlaying = isPlaying
        self.maxHeight = maxHeight
        
        if needsRebuild {
            bars.forEach { $0.removeFromSuperlayer() }
            bars = (0..<barCount).map { _ in
                let bar = CALayer()
                bar.cornerRadius = Self.barWidth / 2
                layer?.addSublayer(bar)
                return bar
            }
        }
        
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bars.forEach { $0.backgroundColor = color.cgColor }
        CATransaction.commit()
        
        if needsRebuild || stateChanged {
            applyState()
        }
    }
    
    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, bar) in bars.enumerated() {
            let x = CGFloat(index) * (Self.barWidth + Self.spacing) + Self.barWidth / 2
            bar.position = CGPoint(x: x, y: bounds.midY)
        }
        CATransaction.commit()
    }
    
    // Core Animation drops animations when a layer leaves the window
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { applyState() }
    }
    
    private func height(_ values: [CGFloat], _ index: Int) -> CGFloat {
        max(3.5, values[index % values.count] * maxHeight)
    }
    
    private func applyState() {
        for (index, bar) in bars.enumerated() {
            let current = bar.presentation()?.bounds.height ?? bar.bounds.height
            bar.removeAnimation(forKey: Self.animationKey)
            
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            bar.bounds = CGRect(x: 0, y: 0, width: Self.barWidth, height: height(restingHeights, index))
            CATransaction.commit()
            
            let animation = CABasicAnimation(keyPath: "bounds.size.height")
            if isPlaying {
                animation.fromValue = height(restingHeights, index)
                animation.toValue = height(targetHeights, index)
                animation.duration = cycleDurations[index % cycleDurations.count]
                animation.autoreverses = true
                animation.repeatCount = .infinity
                animation.beginTime = CACurrentMediaTime() + delays[index % delays.count]
                animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            } else {
                guard current > 0 else { continue }
                animation.fromValue = current
                animation.duration = 0.25
                animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
            }
            bar.add(animation, forKey: Self.animationKey)
        }
        needsLayout = true
    }
}
