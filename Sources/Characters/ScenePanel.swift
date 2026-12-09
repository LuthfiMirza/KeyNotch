import Cocoa
import Combine

/// Transient scene under the notch. Always lets clicks reach the window underneath.
final class ScenePanel {
    static let shared = ScenePanel()

    /// Walkers step aside while a scene is up, so nobody appears twice
    @Published private(set) var isShowing = false

    private var panel: NSPanel?
    private var visibility: CharacterVisibility?
    private var onObscured: (() -> Void)?

    /// Returns nil once the scene is on screen, otherwise why it cannot be shown
    func show(_ content: @autoclosure () -> NSView, onObscured: @escaping () -> Void) -> String? {
        hide()
        let visibility = CharacterVisibility { [weak self] in self?.refresh() }
        if let reason = visibility.hideReason { return reason }
        guard let screen = NotchScreen.shared.current else { return "Layar tidak tersedia." }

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
        self.onObscured = onObscured
        panel.orderFrontRegardless()
        isShowing = true
        return nil
    }

    private func frame(on screen: NSScreen, size: NSSize) -> NSRect {
        let top = screen.frame.maxY - IslandState.shared.notchHeight
        return NSRect(x: screen.frame.midX - size.width / 2, y: top - size.height, width: size.width, height: size.height)
    }

    private func refresh() {
        guard let panel = panel else { return }
        guard visibility?.shouldHide == false, let screen = NotchScreen.shared.current else {
            let notify = onObscured
            hide()
            notify?()
            return
        }
        let target = frame(on: screen, size: panel.frame.size)
        if panel.frame != target { panel.setFrame(target, display: true) }
    }

    func hide() {
        onObscured = nil
        visibility = nil
        panel?.orderOut(nil)
        panel = nil
        isShowing = false
    }
}
