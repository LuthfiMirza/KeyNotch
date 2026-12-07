import Cocoa
import SwiftUI

public enum SettingsSection: String, CaseIterable, Identifiable {
    case general = "Umum"
    case dailyInfo = "Info harian"
    case notchHUD = "Notch & HUD"
    case characters = "Karakter"
    case productivity = "Produktivitas"
    case features = "Fitur"
    case whatsapp = "WhatsApp & Panggilan"
    case aiDev = "AI & Dev"
    case shortcuts = "Pintasan"
    case permissions = "Izin & Tentang"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .general: return "gearshape.fill"
        case .dailyInfo: return "moon.stars.fill"
        case .notchHUD: return "rectangle.topthird.inset.filled"
        case .characters: return "person.2.fill"
        case .productivity: return "timer"
        case .features: return "puzzlepiece.extension.fill"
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
        case .characters: return .pink
        case .productivity: return Color(red: 0.14, green: 0.58, blue: 0.98)
        case .features: return Color(red: 0.62, green: 0.40, blue: 0.86)
        case .whatsapp: return Color(red: 0.16, green: 0.78, blue: 0.42)
        case .aiDev: return Color(red: 0.95, green: 0.52, blue: 0.24)
        case .shortcuts: return Color(red: 0.92, green: 0.28, blue: 0.48)
        case .permissions: return Color(red: 0.54, green: 0.44, blue: 0.88)
        }
    }
    
    public var subtitle: String {
        switch self {
        case .general: return "Login, ukuran notch, tab, dan utilitas sistem"
        case .dailyInfo: return "Jadwal Sholat, pengingat adzan, kota custom, dan mini cuaca"
        case .notchHUD: return "Widget notch, audio, Bluetooth, dan pratinjau HUD"
        case .characters: return "Edit karakter dan pilih siapa yang tampil di notch"
        case .productivity: return "Timer, OCR layar, papan klip, dan pemilih warna"
        case .features: return "Nyalakan atau matikan fitur tambahan. Yang mati tidak berjalan sama sekali."
        case .whatsapp: return "Notifikasi pesan, panggilan, dan privasi"
        case .aiDev: return "Claude Code, 9router, port lokal, dan hook terminal"
        case .shortcuts: return "Perintah keyboard dan gerakan trackpad"
        case .permissions: return "Izin sistem macOS dan informasi aplikasi"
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
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "Pengaturan KeyNotch"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = true
        win.isReleasedWhenClosed = false
        win.backgroundColor = .windowBackgroundColor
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
