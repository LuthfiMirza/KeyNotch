import Cocoa
import SwiftUI

public enum SettingsSection: String, CaseIterable, Identifiable {
    case general = "General"
    case dailyInfo = "Daily Info"
    case notchHUD = "Notch & HUD"
    case productivity = "Productivity"
    case whatsapp = "WhatsApp & Calls"
    case aiDev = "AI & Dev"
    case shortcuts = "Shortcuts"
    case permissions = "Permissions & About"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .general: return "gearshape.fill"
        case .dailyInfo: return "moon.stars.fill"
        case .notchHUD: return "rectangle.topthird.inset.filled"
        case .productivity: return "timer"
        case .whatsapp: return "message.fill"
        case .aiDev: return "sparkles"
        case .shortcuts: return "command"
        case .permissions: return "hand.raised.fill"
        }
    }
    
    public var badgeColor: Color {
        switch self {
        case .general: return Color(red: 0.48, green: 0.50, blue: 0.54)
        case .dailyInfo: return Color(red: 0.14, green: 0.76, blue: 0.68)
        case .notchHUD: return Color(red: 0.36, green: 0.38, blue: 0.92)
        case .productivity: return Color(red: 0.14, green: 0.58, blue: 0.98)
        case .whatsapp: return Color(red: 0.16, green: 0.78, blue: 0.42)
        case .aiDev: return Color(red: 0.95, green: 0.52, blue: 0.24)
        case .shortcuts: return Color(red: 0.92, green: 0.28, blue: 0.48)
        case .permissions: return Color(red: 0.54, green: 0.44, blue: 0.88)
        }
    }
    
    public var subtitle: String {
        switch self {
        case .general: return "Startup, notch size, visible tabs, default tab, and utilities"
        case .dailyInfo: return "Jadwal Sholat, pengingat adzan, kota custom, dan mini cuaca"
        case .notchHUD: return "Compact notch widgets, audio & Bluetooth HUD, and live previews"
        case .productivity: return "Timer presets, Screen OCR accuracy, clipboard, and color picker"
        case .whatsapp: return "Message notifications, call alerts, and privacy controls"
        case .aiDev: return "Claude Code, 9router, Localhost Port Radar, and terminal hooks"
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
        
        if IslandState.shared.isExpanded {
            IslandState.shared.collapse()
        }
        
        LaunchAtLoginService.shared.refreshAllStatuses()
        AudioDeviceService.shared.refreshDevices()
        
        if let existing = window {
            if existing.contentView == nil {
                existing.contentView = makeHostingView()
            }
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        
        let win = KeyNotchSettingsWindow(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 550),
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
        win.minSize = NSSize(width: 700, height: 490)
        win.maxSize = NSSize(width: 920, height: 740)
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
        window?.contentView = nil
    }
}
