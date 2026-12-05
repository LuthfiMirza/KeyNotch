import Cocoa
import SwiftUI

public enum SettingsSection: String, CaseIterable, Identifiable {
    case general = "General"
    case notchHUD = "Notch & HUD"
    case whatsapp = "WhatsApp & Calls"
    case aiPets = "AI & Pets"
    case clipboard = "Clipboard & Tools"
    case shortcuts = "Shortcuts"
    case permissions = "Permissions & About"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .general: return "gearshape.fill"
        case .notchHUD: return "rectangle.topthird.inset.filled"
        case .whatsapp: return "message.fill"
        case .aiPets: return "sparkles"
        case .clipboard: return "doc.on.clipboard.fill"
        case .shortcuts: return "command"
        case .permissions: return "hand.raised.fill"
        }
    }
    
    public var badgeColor: Color {
        switch self {
        case .general: return Color(red: 0.48, green: 0.50, blue: 0.54)
        case .notchHUD: return Color(red: 0.36, green: 0.38, blue: 0.92)
        case .whatsapp: return Color(red: 0.16, green: 0.78, blue: 0.42)
        case .aiPets: return Color(red: 0.95, green: 0.52, blue: 0.24)
        case .clipboard: return Color(red: 0.14, green: 0.58, blue: 0.98)
        case .shortcuts: return Color(red: 0.92, green: 0.28, blue: 0.48)
        case .permissions: return Color(red: 0.15, green: 0.72, blue: 0.74)
        }
    }
    
    public var subtitle: String {
        switch self {
        case .general: return "Startup, notch display behavior, and system utilities"
        case .notchHUD: return "Compact notch widgets, ticker selection, and live HUD previews"
        case .whatsapp: return "Message notifications, call alerts, and privacy controls"
        case .aiPets: return "Claude Code quota hooks, 9router Codex login, and notch pets"
        case .clipboard: return "Plain-text sanitizer, sequential paste queue, and quick tools"
        case .shortcuts: return "Global keyboard shortcuts for instant access"
        case .permissions: return "macOS system permissions and application information"
        }
    }
}

public final class SettingsNavigationState: ObservableObject {
    public static let shared = SettingsNavigationState()
    @Published public var selectedSection: SettingsSection = .general
    private init() {}
}

private final class KeyNotchSettingsWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command) {
            let key = event.charactersIgnoringModifiers?.lowercased()
            if key == "w" {
                performClose(nil)
                return true
            } else if key == "q" {
                NSApplication.shared.terminate(nil)
                return true
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

public final class SettingsWindowController: NSObject, NSWindowDelegate {
    public static let shared = SettingsWindowController()
    
    private var window: NSWindow?
    
    private override init() {
        super.init()
    }
    
    public func show(section: SettingsSection? = nil) {
        if let section = section {
            SettingsNavigationState.shared.selectedSection = section
        }
        
        // Collapse the Dynamic Island so it never overlaps or steals focus from Settings
        if IslandState.shared.isExpanded {
            IslandState.shared.collapse()
        }
        
        // Refresh live status checks whenever Settings opens
        LaunchAtLoginService.shared.refreshAllStatuses()
        
        if let existing = window {
            if existing.contentView == nil {
                existing.contentView = makeHostingView()
            }
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        
        let win = KeyNotchSettingsWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 510),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "KeyNotch Settings"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = true
        win.isReleasedWhenClosed = false
        win.appearance = NSAppearance(named: .darkAqua)
        win.backgroundColor = NSColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1.0)
        win.minSize = NSSize(width: 680, height: 470)
        win.maxSize = NSSize(width: 860, height: 680)
        win.delegate = self
        win.contentView = makeHostingView()
        win.center()
        
        self.window = win
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    public func close() {
        window?.close()
    }
    
    private func makeHostingView() -> NSHostingView<SettingsRootView> {
        let view = NSHostingView(rootView: SettingsRootView())
        view.autoresizingMask = [.width, .height]
        return view
    }
    
    public func windowWillClose(_ notification: Notification) {
        // Detach SwiftUI view hierarchy when closed to maintain ~0.0% idle CPU & minimal memory
        window?.contentView = nil
    }
}
