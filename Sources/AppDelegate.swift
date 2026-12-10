import Cocoa
import SwiftUI

public final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    public static private(set) var shared: AppDelegate?
    private var statusItem: NSStatusItem!
    
    public func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        // Initialize Core Window Engine
        NotchWindowController.shared.setup()
        CharacterWalkController.shared.start()
        
        // Initialize Global Carbon HotKey (Option + Space)
        HotKeyService.shared.register()
        
        // Initialize Background Telemetry & Interceptor Services
        HUDInterceptorService.shared.startMonitoring()
        BatteryService.shared.updateBatteryState(isInitial: true)
        BluetoothService.shared.startMonitoring()
        MicrophoneService.shared.startMonitoring()
        FullScreenMonitorService.shared.startMonitoring()
        MediaRemoteService.shared.refreshNowPlaying()
        _ = ClipboardService.shared
        _ = NetworkMonitorService.shared
        _ = MarketTickerService.shared
        _ = CalendarMeetingService.shared
        _ = DownloadTransferService.shared
        _ = PrivacyGuardService.shared
        _ = AgentStatusService.shared
        _ = DevToolsService.shared
        ModuleRegistry.shared.startEnabled()
        _ = AudioDeviceService.shared
        _ = DailyInfoService.shared
        AIUsageService.shared.refresh()
        ActivityDirector.shared.start()
        
        // Setup Menu Bar Tray Icon
        setupStatusItem()
        // Initialize Services
        _ = WhatsAppNotificationService.shared
        
        // Setup IPC Test Notifications
        setupIPCNotifications()
    }
    
    private func setupIPCNotifications() {
        for activity in Activity.allCases {
            DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name("com.keynotch.character.\(activity.rawValue)"),
                object: nil, queue: .main
            ) { _ in ActivityDirector.shared.preview(activity) }
        }

        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.keynotch.triggerChargingHUD"),
            object: nil,
            queue: .main
        ) { _ in
            BatteryService.shared.triggerTestChargingHUD(percent: 70)
        }
        
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.keynotch.triggerBluetoothHUD"),
            object: nil,
            queue: .main
        ) { _ in
            BluetoothService.shared.triggerTestBluetoothHUD(name: "AirBuds Pro", battery: 70)
        }
        
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.keynotch.expandMusic"),
            object: nil,
            queue: .main
        ) { _ in
            IslandState.shared.selectedTab = .music
            if !IslandState.shared.isExpanded {
                IslandState.shared.expand()
            }
        }
        
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.keynotch.toggleLyrics"),
            object: nil,
            queue: .main
        ) { _ in
            IslandState.shared.selectedTab = .music
            if !IslandState.shared.isExpanded {
                IslandState.shared.expand()
            }
            LyricsService.shared.toggleLyrics()
        }
        
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.keynotch.refreshMedia"),
            object: nil,
            queue: .main
        ) { _ in
            MediaRemoteService.shared.refreshNowPlaying()
        }
        
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.keynotch.triggerWhatsAppHUD"),
            object: nil,
            queue: .main
        ) { _ in
            WhatsAppNotificationService.shared.simulateIncomingMessage()
        }
        
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.keynotch.triggerCallHUD"),
            object: nil,
            queue: .main
        ) { _ in
            WhatsAppNotificationService.shared.simulateIncomingCall()
        }
        
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.keynotch.triggerVideoCallHUD"),
            object: nil,
            queue: .main
        ) { _ in
            WhatsAppNotificationService.shared.simulateIncomingCall(caller: "fuad UGSI", isVideo: true, source: "WhatsApp Video")
        }
        
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.keynotch.triggerActiveCall"),
            object: nil,
            queue: .main
        ) { _ in
            IslandState.shared.startActiveCall(
                caller: "Wesley Tingey",
                source: "from iPhone",
                isVideo: false,
                avatarImagePath: WhatsAppNotificationService.shared.findAnyAvatar()
            )
        }
    }
    
    // MARK: - Menu Bar Setup
    
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        guard let button = statusItem.button else { return }
        button.image = MenuBarIcon.image
        button.toolTip = "KeyNotch"
        button.target = self
        button.action = #selector(statusItemAction(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }
    
    @objc private func statusItemAction(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            // Right-click: Open Context Menu
            let menu = makeContextMenu()
            menu.delegate = self
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
        } else {
            // Left-click: Toggle Dynamic Island
            IslandState.shared.toggleExpand()
        }
    }
    
    public func menuDidClose(_ menu: NSMenu) {
        // Reset menu property so left-clicks continue to trigger statusItemAction
        statusItem.menu = nil
    }
    
    public func showMenu() {
        guard let button = statusItem.button else { return }
        let menu = makeContextMenu()
        menu.delegate = self
        statusItem.menu = menu
        button.performClick(nil)
    }
    
    @objc public func openSettings() {
        SettingsWindowController.shared.show()
    }
    
    private func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        
        // Header info
        let titleItem = NSMenuItem(title: "KeyNotch Dynamic Island", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)
        menu.addItem(NSMenuItem.separator())
        
        // Open Native Settings Window
        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.keyEquivalentModifierMask = .command
        settingsItem.target = self
        menu.addItem(settingsItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Toggle Expand
        let toggleItem = NSMenuItem(
            title: IslandState.shared.isExpanded ? "Collapse Island" : "Expand Island",
            action: #selector(toggleIsland),
            keyEquivalent: " "
        )
        toggleItem.keyEquivalentModifierMask = .option
        toggleItem.target = self
        menu.addItem(toggleItem)
        
        // Hover Peek Mode
        let peekItem = NSMenuItem(
            title: "Hover Peek Mode",
            action: #selector(toggleHoverPeekMode),
            keyEquivalent: ""
        )
        peekItem.target = self
        peekItem.state = IslandState.shared.isHoverPeekMode ? .on : .off
        menu.addItem(peekItem)
        
        // Auto-Hide in Full Screen
        let fsItem = NSMenuItem(
            title: "Auto-Hide in Full Screen",
            action: #selector(toggleAutoHideFullScreen),
            keyEquivalent: ""
        )
        fsItem.target = self
        fsItem.state = IslandState.shared.autoHideOnFullScreen ? .on : .off
        menu.addItem(fsItem)
        
        // Caffeinate Toggle
        let caffItem = NSMenuItem(
            title: "Caffeinate (Prevent Sleep)",
            action: #selector(toggleCaffeinate),
            keyEquivalent: ""
        )
        caffItem.target = self
        caffItem.state = CaffeinateService.shared.isCaffeinated ? .on : .off
        menu.addItem(caffItem)
        
        // Microphone Mute Toggle
        let micItem = NSMenuItem(
            title: MicrophoneService.shared.isMuted ? "Unmute Microphone" : "Mute Microphone",
            action: #selector(toggleMicMute),
            keyEquivalent: "m"
        )
        micItem.keyEquivalentModifierMask = [.option, .shift]
        micItem.target = self
        micItem.state = MicrophoneService.shared.isMuted ? .on : .off
        menu.addItem(micItem)
        
        // Screen Color Picker
        let colorItem = NSMenuItem(
            title: "Pick Screen Color (Loupe)",
            action: #selector(pickScreenColor),
            keyEquivalent: "c"
        )
        colorItem.keyEquivalentModifierMask = [.option, .shift]
        colorItem.target = self
        menu.addItem(colorItem)
        
        // 1-Click Screen OCR
        let ocrItem = NSMenuItem(
            title: "Screen OCR (Snip & Copy)",
            action: #selector(captureScreenOCR),
            keyEquivalent: "o"
        )
        ocrItem.keyEquivalentModifierMask = [.option, .shift]
        ocrItem.target = self
        menu.addItem(ocrItem)
        
        // Hide / Show
        let hideItem = NSMenuItem(
            title: IslandState.shared.isHidden ? "Show Island" : "Hide Island",
            action: #selector(toggleHideIsland),
            keyEquivalent: ""
        )
        hideItem.target = self
        menu.addItem(hideItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Quit
        let quitItem = NSMenuItem(
            title: "Quit KeyNotch",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
        
        return menu
    }
    
    @objc private func toggleIsland() {
        IslandState.shared.toggleExpand()
    }
    
    @objc private func toggleHoverPeekMode() {
        IslandState.shared.toggleHoverPeekMode()
    }
    
    @objc private func toggleAutoHideFullScreen() {
        IslandState.shared.toggleAutoHideFullScreen()
    }
    
    @objc private func toggleCaffeinate() {
        CaffeinateService.shared.toggle()
    }
    
    @objc private func toggleMicMute() {
        MicrophoneService.shared.toggleMute()
    }
    
    @objc private func togglePlainTextCleaner() {
        ClipboardService.shared.toggleAutoCleanPlainText()
    }
    
    @objc private func pasteNextInQueue() {
        ClipboardService.shared.popNextInQueue()
    }
    
    @objc private func toggleNetworkSpeedInNotch() {
        NetworkMonitorService.shared.toggleShowInCompactNotch()
    }
    
    @objc private func toggleMarketTickerInNotch() {
        MarketTickerService.shared.toggleShowTickerInNotch()
    }
    
    @objc private func toggleHideIsland() {
        IslandState.shared.toggleHidden()
    }
    
    @objc private func triggerTestHUD() {
        IslandState.shared.triggerHUD(
            HUDPayload(
                type: .volume,
                title: "Output Volume",
                subtitle: nil,
                iconName: "speaker.wave.3.fill",
                value: 0.75
            )
        )
    }
    
    @objc private func testChargingHUD() {
        BatteryService.shared.triggerTestChargingHUD(percent: 70)
    }
    
    @objc private func testBluetoothHUD() {
        BluetoothService.shared.triggerTestBluetoothHUD(name: "AirBuds Pro", battery: 70)
    }
    
    @objc private func toggleWhatsAppNotifications() {
        WhatsAppNotificationService.shared.isEnabled.toggle()
    }
    
    @objc private func testWhatsAppHUD() {
        WhatsAppNotificationService.shared.simulateIncomingMessage()
    }
    
    @objc private func testIncomingCallHUD() {
        WhatsAppNotificationService.shared.simulateIncomingCall(caller: "Wesley Tingey", isVideo: false, source: "from iPhone")
    }
    
    @objc private func testIncomingVideoCallHUD() {
        WhatsAppNotificationService.shared.simulateIncomingCall(caller: "fuad UGSI", isVideo: true, source: "WhatsApp Video")
    }
    
    @objc private func testActiveCall() {
        IslandState.shared.startActiveCall(
            caller: "Wesley Tingey",
            source: "from iPhone",
            isVideo: false,
            avatarImagePath: WhatsAppNotificationService.shared.findAnyAvatar()
        )
    }
    
    @objc private func pickScreenColor() {
        DevToolsService.shared.pickColor()
    }
    
    @objc private func captureScreenOCR() {
        FileConverterService.shared.captureScreenAndOCR()
    }
    
    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
    
    public func applicationWillTerminate(_ notification: Notification) {
        HotKeyService.shared.unregister()
        CaffeinateService.shared.cleanup()
    }
}
