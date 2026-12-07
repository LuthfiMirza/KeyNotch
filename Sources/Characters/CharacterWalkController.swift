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
    private var screenAsleep = false
    private var screenLocked = false

    private let speed: CGFloat = 28   // points per second

    func start() {
        toggle = IslandState.shared.$characterWalk
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] on in on ? self?.attach() : self?.detach() }
    }

    private func attach() {
        let state = IslandState.shared
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        func notice(_ center: NotificationCenter, _ name: Notification.Name, _ apply: @escaping () -> Void = {}) {
            center.publisher(for: name).receive(on: DispatchQueue.main)
                .sink { [weak self] _ in apply(); self?.refresh() }
                .store(in: &cancellables)
        }
        func changes<P: Publisher>(_ publisher: P) where P.Failure == Never {
            // @Published fires before the value changes, so refresh on the next run loop turn
            publisher.dropFirst().receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.refresh() }
                .store(in: &cancellables)
        }

        changes(state.$characterRoster)
        changes(state.$characterWalkMascot)
        changes(state.$isExpanded)
        changes(state.$activeHUD.map { $0 != nil }.removeDuplicates())
        changes(state.$activeCall.map { $0 != nil }.removeDuplicates())
        changes(state.$isHidden)
        changes(state.$isFullScreenAppActive.removeDuplicates())
        changes(ProfileService.shared.$stored)
        changes(PrivacyGuardService.shared.$isCameraInUse.removeDuplicates())
        notice(.default, NSApplication.didChangeScreenParametersNotification)
        notice(.default, Notification.Name.NSProcessInfoPowerStateDidChange)
        notice(workspace, NSWorkspace.screensDidSleepNotification) { [weak self] in self?.screenAsleep = true }
        notice(workspace, NSWorkspace.screensDidWakeNotification) { [weak self] in self?.screenAsleep = false }
        notice(distributed, Notification.Name("com.apple.screenIsLocked")) { [weak self] in self?.screenLocked = true }
        notice(distributed, Notification.Name("com.apple.screenIsUnlocked")) { [weak self] in self?.screenLocked = false }
        refresh()
    }

    private func detach() {
        cancellables.removeAll()
        remove()
        screenAsleep = false
        screenLocked = false
    }

    private var shouldHide: Bool {
        let state = IslandState.shared
        let profile = ProfileService.shared.active
        return screenAsleep || screenLocked || state.isHidden || state.isExpanded
            || state.activeHUD != nil || state.activeCall != nil || state.isFullScreenAppActive
            || profile == .meeting || profile == .presentation
            || PrivacyGuardService.shared.isCameraInUse
            || ProcessInfo.processInfo.isLowPowerModeEnabled
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private func remove() {
        panel?.orderOut(nil)
        panel = nil
    }

    private func refresh() {
        remove()
        let walkers = IslandState.shared.characterRoster.characters.filter { $0.onDesktop }
        guard !shouldHide, !walkers.isEmpty, let screen = NSScreen.main else { return }

        let size = NSSize(width: CGFloat(SpriteArt.smallWidth) / 2, height: CGFloat(SpriteArt.smallHeight) / 2)
        let height = max(screen.frame.maxY - screen.visibleFrame.maxY, size.height + 2)
        let frame = NSRect(x: screen.frame.minX, y: screen.frame.maxY - height, width: screen.frame.width, height: height)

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
            let frames = SpriteArt.walkFrames(for: profile, mascot: IslandState.shared.characterWalkMascot)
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
