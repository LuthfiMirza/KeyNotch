import Cocoa

/// Transient scene under the notch. Always lets clicks reach the window underneath.
final class ScenePanel {
    static let shared = ScenePanel()

    private var panel: NSPanel?
    private var visibility: CharacterVisibility?
    private var expiration: Timer?

    func show(_ profile: CharacterProfile) {
        show(EatingScene.view(for: profile))
    }

    func show(_ content: @autoclosure () -> NSView, seconds: TimeInterval = 30) {
        hide()
        let visibility = CharacterVisibility { [weak self] in self?.refresh() }
        guard !visibility.shouldHide, let screen = NSScreen.main else { return }

        let content = content()
        let panel = NSPanel(contentRect: frame(on: screen, size: content.frame.size),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = NSWindow.Level(Int(CGWindowLevelForKey(.statusWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.contentView = content
        self.panel = panel
        self.visibility = visibility
        panel.orderFrontRegardless()
        expiration = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in self?.hide() }
    }

    private func frame(on screen: NSScreen, size: NSSize) -> NSRect {
        let top = screen.frame.maxY - IslandState.shared.notchHeight
        return NSRect(x: screen.frame.midX - size.width / 2, y: top - size.height, width: size.width, height: size.height)
    }

    private func refresh() {
        guard let panel = panel else { return }
        guard visibility?.shouldHide == false, let screen = NSScreen.main else { hide(); return }
        let target = frame(on: screen, size: panel.frame.size)
        if panel.frame != target { panel.setFrame(target, display: true) }
    }

    func hide() {
        expiration?.invalidate()
        expiration = nil
        visibility = nil
        panel?.orderOut(nil)
        panel = nil
    }
}
