import Cocoa
import Combine

/// Characters, by default wearing the mascot head, walk along the menu bar and pass behind the notch.
/// The panel never takes clicks and Core Animation does all the movement, so the app does no
/// per-frame work. While the toggle is off there is no panel and no observer besides the toggle.
final class CharacterWalkController {
    static let shared = CharacterWalkController()

    private var toggle: AnyCancellable?
    private var cancellables = Set<AnyCancellable>()
    private var panel: NSPanel?
    private var visibility: CharacterVisibility?
    private var setup: Setup?

    private struct Setup: Equatable {
        let appearances: [CharacterProfile.Appearance]
        let mascot: Bool
        let displayID: NSNumber?
        let frame: NSRect
        let scale: CGFloat
    }

    private let speed: CGFloat = 28   // points per second

    func start() {
        toggle = IslandState.shared.$characterWalk
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] on in on ? self?.attach() : self?.detach() }
    }

    private func attach() {
        let state = IslandState.shared
        visibility = CharacterVisibility { [weak self] in self?.refresh() }
        state.$characterRoster.map { $0.characters.filter(\.onDesktop).map(\.appearance) }
            .removeDuplicates().dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
        ScenePanel.shared.$isShowing.removeDuplicates().dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
        state.$characterWalkMascot.removeDuplicates().dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
        refresh()
    }

    private func detach() {
        cancellables.removeAll()
        visibility = nil
        remove()
    }

    private func remove() {
        panel?.orderOut(nil)
        panel = nil
        setup = nil
    }

    private func refresh() {
        guard let visibility = visibility else { return }
        if visibility.shouldHide || ScenePanel.shared.isShowing {
            if let panel = panel, panel.isVisible, let layer = panel.contentView?.layer {
                let elapsed = layer.convertTime(CACurrentMediaTime(), from: nil)
                layer.speed = 0
                layer.timeOffset = elapsed
                panel.orderOut(nil)
            }
            return
        }

        let state = IslandState.shared
        let walkers = state.characterRoster.characters.filter(\.onDesktop)
        guard !walkers.isEmpty, let screen = NotchScreen.shared.current else { remove(); return }
        let size = NSSize(width: CGFloat(SpriteArt.smallWidth) / 2, height: CGFloat(SpriteArt.smallHeight) / 2)
        let height = max(screen.frame.maxY - screen.visibleFrame.maxY, size.height + 2)
        let frame = NSRect(x: screen.frame.minX, y: screen.frame.maxY - height, width: screen.frame.width, height: height)
        let current = Setup(appearances: walkers.map(\.appearance), mascot: state.characterWalkMascot,
                            displayID: screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                            frame: frame, scale: screen.backingScaleFactor)
        if setup == current, let panel = panel {
            if !panel.isVisible, let layer = panel.contentView?.layer {
                let elapsed = layer.timeOffset
                layer.speed = 1
                layer.timeOffset = 0
                layer.beginTime = 0
                layer.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) - elapsed
                panel.orderFrontRegardless()
            }
            return
        }
        remove()
        setup = current

        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        // One level below the notch panel, so walkers pass behind the notch
        panel.level = NSWindow.Level(Int(CGWindowLevelForKey(.statusWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        let content = NSView(frame: NSRect(origin: .zero, size: frame.size))
        content.wantsLayer = true
        panel.contentView = content

        let travel = frame.width - size.width
        let duration = Double(travel / speed)
        for (index, profile) in walkers.enumerated() {
            let frames = SpriteArt.walkFrames(for: profile, mascot: current.mascot)
                .compactMap { image($0, profile: profile) }
            guard frames.count == 4 else { continue }
            let layer = CALayer()
            layer.frame = NSRect(origin: NSPoint(x: 0, y: (height - size.height) / 2), size: size)
            layer.contents = frames[0]
            layer.magnificationFilter = .nearest
            layer.contentsScale = screen.backingScaleFactor
            content.layer?.addSublayer(layer)

            let steps = CAKeyframeAnimation(keyPath: "contents")
            steps.values = frames
            steps.calculationMode = .discrete
            steps.duration = 0.72
            steps.repeatCount = .infinity
            layer.add(steps, forKey: "steps")

            let walk = CABasicAnimation(keyPath: "position.x")
            walk.fromValue = size.width / 2
            walk.toValue = size.width / 2 + travel
            walk.duration = duration
            walk.autoreverses = true
            walk.repeatCount = .infinity
            // Neighbours walk side by side, spaced one and a half bodies apart
            walk.timeOffset = Double(CGFloat(index) * size.width * 1.5 / speed)
            layer.add(walk, forKey: "walk")
        }

        panel.orderFrontRegardless()
        self.panel = panel
    }

    private func image(_ rows: [String], profile: CharacterProfile) -> CGImage? {
        let palette = SpriteArt.smallPalette(for: profile)
        guard let context = CGContext(data: nil, width: SpriteArt.smallWidth, height: SpriteArt.smallHeight,
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() {
                guard let color = palette[ch] else { continue }
                context.setFillColor(color.nsColor.cgColor)
                context.fill(CGRect(x: x, y: SpriteArt.smallHeight - y - 1, width: 1, height: 1))
            }
        }
        return context.makeImage()
    }
}
