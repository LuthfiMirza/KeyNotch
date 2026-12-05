import SwiftUI
import Cocoa

// MARK: - Native macOS Vibrancy Wrapper

private struct VisualEffectBlur: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }
    
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

// MARK: - Root Settings Window View

public struct SettingsRootView: View {
    @ObservedObject var nav = SettingsNavigationState.shared
    
    public init() {}
    
    public var body: some View {
        HStack(spacing: 0) {
            // MARK: Left Sidebar (macOS System Settings Style)
            sidebarView
                .frame(width: 210)
                .background(VisualEffectBlur(material: .sidebar, blendingMode: .behindWindow))
            
            // Hairline Vertical Separator
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)
            
            // MARK: Right Content Area
            VStack(spacing: 0) {
                detailHeader
                
                Divider()
                    .background(Color.white.opacity(0.06))
                
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 18) {
                        sectionContent
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 18)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.11, green: 0.11, blue: 0.125))
        }
        .frame(minWidth: 680, minHeight: 470)
    }
    
    // MARK: - Sidebar
    
    private var sidebarView: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Space for macOS traffic light buttons + App Identity Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.15, green: 0.16, blue: 0.20), Color.black],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(Color.white.opacity(0.14), lineWidth: 1)
                        )
                        .frame(width: 34, height: 34)
                    
                    Text("🏝️")
                        .font(.system(size: 18))
                }
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("KeyNotch")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(.white)
                    Text("Dynamic Island · v1.0")
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            .padding(.top, 38)
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
            
            // Sidebar Navigation List
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 3) {
                    ForEach(SettingsSection.allCases) { section in
                        sidebarRow(section)
                    }
                }
                .padding(.horizontal, 10)
            }
            
            Spacer()
            
            // Footer quick status & Quit
            Divider()
                .background(Color.white.opacity(0.08))
                .padding(.horizontal, 12)
            
            HStack(spacing: 8) {
                Circle()
                    .fill(Color.green)
                    .frame(width: 7, height: 7)
                
                Text(Bundle.main.bundlePath.hasPrefix("/Applications") ? "Installed App" : "Local Build")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.55))
                
                Spacer()
                
                Button(action: {
                    NSApplication.shared.terminate(nil)
                }) {
                    Text("Quit")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.red.opacity(0.85))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.red.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }
    
    private func sidebarRow(_ section: SettingsSection) -> some View {
        let isSelected = nav.selectedSection == section
        return Button(action: {
            withAnimation(.easeInOut(duration: 0.14)) {
                nav.selectedSection = section
            }
        }) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(section.badgeColor)
                        .frame(width: 22, height: 22)
                    
                    Image(systemName: section.iconName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                }
                
                Text(section.rawValue)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? .white : .white.opacity(0.82))
                    .lineLimit(1)
                
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.85) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Right Pane Header
    
    private var detailHeader: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(nav.selectedSection.badgeColor.opacity(0.2))
                    .frame(width: 32, height: 32)
                Image(systemName: nav.selectedSection.iconName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(nav.selectedSection.badgeColor)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(nav.selectedSection.rawValue)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                Text(nav.selectedSection.subtitle)
                    .font(.system(size: 11.5))
                    .foregroundColor(.white.opacity(0.5))
            }
            
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }
    
    // MARK: - Section Router
    
    @ViewBuilder
    private var sectionContent: some View {
        switch nav.selectedSection {
        case .general:
            GeneralSettingsSection()
        case .notchHUD:
            NotchHUDSettingsSection()
        case .whatsapp:
            WhatsAppSettingsSection()
        case .aiPets:
            AIPetsSettingsSection()
        case .clipboard:
            ClipboardSettingsSection()
        case .shortcuts:
            ShortcutsSettingsSection()
        case .permissions:
            PermissionsAboutSettingsSection()
        }
    }
}

// MARK: - Reusable Native macOS Settings Components

private struct SettingsCard<Content: View>: View {
    let title: String?
    let content: Content
    
    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title = title {
                Text(title.uppercased())
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.45))
                    .padding(.leading, 4)
            }
            
            VStack(spacing: 0) {
                content
            }
            .background(Color.white.opacity(0.045))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.white.opacity(0.085), lineWidth: 1)
            )
        }
    }
}

private struct SettingsRow<Control: View>: View {
    let title: String
    let subtitle: String?
    let showDivider: Bool
    let control: Control
    
    init(
        title: String,
        subtitle: String? = nil,
        showDivider: Bool = true,
        @ViewBuilder control: () -> Control
    ) {
        self.title = title
        self.subtitle = subtitle
        self.showDivider = showDivider
        self.control = control()
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(.white)
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.48))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                
                Spacer(minLength: 12)
                
                control
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            
            if showDivider {
                Rectangle()
                    .fill(Color.white.opacity(0.065))
                    .frame(height: 1)
                    .padding(.leading, 14)
            }
        }
    }
}

private struct SettingsPillButton: View {
    let title: String
    let icon: String?
    let tint: Color
    let action: () -> Void
    
    init(_ title: String, icon: String? = nil, tint: Color = .white, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.tint = tint
        self.action = action
    }
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundColor(tint == .white ? .white : tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(tint == .white ? Color.white.opacity(0.11) : tint.opacity(0.16))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(tint.opacity(tint == .white ? 0.14 : 0.3), lineWidth: 0.75)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

private struct StatusBadge: View {
    let text: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.14))
        .clipShape(Capsule())
    }
}

// MARK: - 1. General Settings Section

private struct GeneralSettingsSection: View {
    @ObservedObject var state = IslandState.shared
    @ObservedObject var launch = LaunchAtLoginService.shared
    @ObservedObject var caffeinate = CaffeinateService.shared
    @ObservedObject var mic = MicrophoneService.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard("Startup") {
                SettingsRow(
                    title: "Launch KeyNotch at Login",
                    subtitle: "Automatically start KeyNotch when you log in to macOS",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { launch.isEnabled },
                        set: { launch.setEnabled($0) }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "macOS Login Items",
                    subtitle: "Verify or manage startup items in System Settings",
                    showDivider: false
                ) {
                    SettingsPillButton("Open Login Items", icon: "arrow.up.forward.app") {
                        launch.openSystemSettings(.loginItems)
                    }
                }
            }
            
            SettingsCard("Notch Behavior") {
                SettingsRow(
                    title: "Hover Peek Mode",
                    subtitle: "Tuck into a slim 4px bezel lip when idle; reveal smoothly on hover",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { state.isHoverPeekMode },
                        set: { state.setHoverPeekMode($0) }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Auto-Hide in Full Screen",
                    subtitle: "Hide the island automatically while watching videos or gaming in Full Screen",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { state.autoHideOnFullScreen },
                        set: { _ in state.toggleAutoHideFullScreen() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Hide Island Temporarily",
                    subtitle: "Completely hide the notch overlay until turned back on",
                    showDivider: false
                ) {
                    Toggle("", isOn: Binding(
                        get: { state.isHidden },
                        set: { _ in state.toggleHidden() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
            }
            
            SettingsCard("System Utilities") {
                SettingsRow(
                    title: "Caffeinate (Prevent Sleep)",
                    subtitle: "Keep your Mac display awake without changing Energy Saver settings",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { caffeinate.isCaffeinated },
                        set: { enable in
                            if enable { caffeinate.activate() } else { caffeinate.deactivate() }
                        }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Global Microphone Mute",
                    subtitle: "Mute or unmute your system audio input across all meeting apps",
                    showDivider: false
                ) {
                    Toggle("", isOn: Binding(
                        get: { mic.isMuted },
                        set: { mic.setMute($0) }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
            }
            
            SettingsCard("Tabs & Navigation") {
                SettingsRow(
                    title: "Default Tab on Expand",
                    subtitle: "Choose which tab opens first whenever you expand the notch",
                    showDivider: true
                ) {
                    Picker("", selection: $state.defaultTabRawValue) {
                        Text("Remember Last Tab").tag("last")
                        ForEach(state.visibleTabs) { tab in
                            Text(tab.rawValue).tag(tab.rawValue)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 175)
                }
                
                ForEach(Array(IslandTab.allCases.enumerated()), id: \.element.id) { idx, tab in
                    SettingsRow(
                        title: "Show \(tab.rawValue) Tab",
                        subtitle: idx == IslandTab.allCases.count - 1 ? "At least one tab must remain visible" : nil,
                        showDivider: idx < IslandTab.allCases.count - 1
                    ) {
                        Toggle("", isOn: Binding(
                            get: { state.isTabEnabled(tab) },
                            set: { state.setTabEnabled(tab, enabled: $0) }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .disabled(state.isTabEnabled(tab) && state.visibleTabs.count <= 1)
                    }
                }
            }
        }
    }
}

// MARK: - 2. Notch & HUD Settings Section

private struct NotchHUDSettingsSection: View {
    @ObservedObject var network = NetworkMonitorService.shared
    @ObservedObject var market = MarketTickerService.shared
    @ObservedObject var daily = DailyInfoService.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard("Daily Info (Jadwal Sholat & Cuaca)") {
                SettingsRow(
                    title: "Jadwal Sholat + Countdown",
                    subtitle: "Kemenag RI · \(daily.nextPrayerName.map { "\($0) \(daily.nextPrayerTime ?? "")" } ?? "Menunggu sinkronisasi")",
                    showDivider: true
                ) {
                    Toggle("", isOn: $daily.showPrayerTimes)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Mini Cuaca (Open-Meteo)",
                    subtitle: daily.weather.map { "\(daily.city) · \($0.tempString) (refresh 1x/jam)" } ?? "Gratis tanpa API key · 0% idle CPU",
                    showDivider: true
                ) {
                    Toggle("", isOn: $daily.showWeather)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Kota / Lokasi",
                    subtitle: "Digunakan untuk jadwal sholat & suhu cuaca saat ini",
                    showDivider: false
                ) {
                    HStack(spacing: 8) {
                        Picker("", selection: $daily.city) {
                            ForEach(DailyInfoService.presetCities, id: \.self) { cityName in
                                Text(cityName).tag(cityName)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 135)
                        
                        SettingsPillButton("Refresh", icon: "arrow.clockwise") {
                            daily.refresh(force: true)
                        }
                    }
                }
            }
            
            SettingsCard("Compact Notch Widgets") {
                SettingsRow(
                    title: "Show Network Speed in Notch",
                    subtitle: "Display live download speed and latency indicator in the compact notch",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { network.showInCompactNotch },
                        set: { _ in network.toggleShowInCompactNotch() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Show Market Ticker in Notch",
                    subtitle: "Display your pinned currency, stock, or crypto quote in the compact notch",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { market.showTickerInCompactNotch },
                        set: { _ in market.toggleShowTickerInNotch() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Pinned Market Ticker",
                    subtitle: "Choose which symbol is shown when Market Ticker is enabled",
                    showDivider: false
                ) {
                    Picker("", selection: $market.pinnedTickerId) {
                        ForEach(market.items) { item in
                            Text("\(item.id) · \(item.name)").tag(item.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 175)
                }
            }
            
            SettingsCard("Live HUD Previews") {
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        previewCardButton(
                            title: "Charging HUD",
                            subtitle: "MagSafe 70%",
                            icon: "bolt.fill",
                            color: .green
                        ) {
                            BatteryService.shared.triggerTestChargingHUD(percent: 70)
                        }
                        
                        previewCardButton(
                            title: "Bluetooth HUD",
                            subtitle: "AirBuds Pro",
                            icon: "headphones",
                            color: .blue
                        ) {
                            BluetoothService.shared.triggerTestBluetoothHUD(name: "AirBuds Pro", battery: 70)
                        }
                    }
                    
                    HStack(spacing: 10) {
                        previewCardButton(
                            title: "WhatsApp Toast",
                            subtitle: "Quick Reply HUD",
                            icon: "message.fill",
                            color: Color(red: 0.16, green: 0.80, blue: 0.44)
                        ) {
                            WhatsAppNotificationService.shared.simulateIncomingMessage()
                        }
                        
                        previewCardButton(
                            title: "Incoming Audio Call",
                            subtitle: "Compact Call Banner",
                            icon: "phone.fill",
                            color: .orange
                        ) {
                            WhatsAppNotificationService.shared.simulateIncomingCall(
                                caller: "Wesley Tingey",
                                isVideo: false,
                                source: "from iPhone"
                            )
                        }
                    }
                    
                    HStack(spacing: 10) {
                        previewCardButton(
                            title: "Incoming Video Call",
                            subtitle: "Widescreen + Camera",
                            icon: "video.fill",
                            color: .purple
                        ) {
                            WhatsAppNotificationService.shared.simulateIncomingCall(
                                caller: "fuad UGSI",
                                isVideo: true,
                                source: "WhatsApp Video"
                            )
                        }
                        
                        previewCardButton(
                            title: "Active Call Timer",
                            subtitle: "Waveform Pill",
                            icon: "waveform",
                            color: .cyan
                        ) {
                            IslandState.shared.startActiveCall(
                                caller: "Wesley Tingey",
                                source: "from iPhone",
                                isVideo: false,
                                avatarImagePath: WhatsAppNotificationService.shared.findAnyAvatar()
                            )
                        }
                    }
                }
                .padding(12)
            }
        }
    }
    
    private func previewCardButton(
        title: String,
        subtitle: String,
        icon: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(color.opacity(0.18))
                        .frame(width: 28, height: 28)
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(color)
                }
                
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.48))
                }
                
                Spacer()
                
                Image(systemName: "play.fill")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.35))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - 3. WhatsApp & Calls Settings Section

private struct WhatsAppSettingsSection: View {
    @ObservedObject var wa = WhatsAppNotificationService.shared
    @ObservedObject var launch = LaunchAtLoginService.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard("WhatsApp Integration") {
                SettingsRow(
                    title: "WhatsApp Island Notifications",
                    subtitle: "Show incoming WhatsApp messages and calls directly inside the notch",
                    showDivider: true
                ) {
                    Toggle("", isOn: $wa.isEnabled)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Hide Message Preview (Privacy Mode)",
                    subtitle: "Show sender name only and hide message text until you interact",
                    showDivider: false
                ) {
                    Toggle("", isOn: $wa.hideMessagePreview)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .disabled(!wa.isEnabled)
                }
            }
            
            SettingsCard("Connection & Status") {
                SettingsRow(
                    title: "Local Database Monitor",
                    subtitle: "Event-driven SQLite watcher (0.0% idle CPU)",
                    showDivider: true
                ) {
                    StatusBadge(
                        text: wa.isMonitoring ? "Monitoring" : (wa.isEnabled ? "Waiting for DB" : "Disabled"),
                        color: wa.isMonitoring ? .green : (wa.isEnabled ? .orange : .gray)
                    )
                }
                
                SettingsRow(
                    title: "Full Disk Access",
                    subtitle: "Required so KeyNotch can read WhatsApp Desktop's local message container",
                    showDivider: false
                ) {
                    HStack(spacing: 8) {
                        StatusBadge(
                            text: launch.fullDiskAccessGranted ? "Granted" : "Required",
                            color: launch.fullDiskAccessGranted ? .green : .orange
                        )
                        if !launch.fullDiskAccessGranted {
                            SettingsPillButton("Grant Access", icon: "lock.open") {
                                launch.openSystemSettings(.fullDiskAccess)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 4. AI & Pets Settings Section

private struct AIPetsSettingsSection: View {
    @ObservedObject var ai = AIUsageService.shared
    @ObservedObject var agents = AgentStatusService.shared
    @ObservedObject var devTools = DevToolsService.shared
    
    private var claudeHookInstalled: Bool {
        let base = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".keynotch")
        return FileManager.default.fileExists(atPath: base.appendingPathComponent("claude-status-hook.py").path)
            && FileManager.default.fileExists(atPath: base.appendingPathComponent("claude-statusline.py").path)
    }
    
    private var nineRouterStatus: (String, Color) {
        switch ai.quotaState {
        case .ready: return ("Connected", .green)
        case .loading: return ("Syncing…", .blue)
        case .needsLogin: return ("Login Needed", .orange)
        case .unavailable: return ("Offline", .red)
        case .idle: return ("Idle", .gray)
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard("Claude Code") {
                SettingsRow(
                    title: "Hook & Status Line Scripts",
                    subtitle: "~/.keynotch/claude-status-hook.py & claude-statusline.py",
                    showDivider: true
                ) {
                    StatusBadge(
                        text: claudeHookInstalled ? "Installed" : "Not Found",
                        color: claudeHookInstalled ? .green : .orange
                    )
                }
                
                SettingsRow(
                    title: "Claude Activity & Quota",
                    subtitle: claudeSummaryText,
                    showDivider: false
                ) {
                    HStack(spacing: 8) {
                        if let pct = ai.claudeFiveHour {
                            Text("\(Int(pct.rounded()))% left")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundColor(pct < 20 ? .orange : .green)
                        }
                        SettingsPillButton("Refresh", icon: "arrow.clockwise") {
                            ai.refresh(force: true)
                        }
                    }
                }
            }
            
            SettingsCard("9router / Codex Quota") {
                SettingsRow(
                    title: "9router Local Session",
                    subtitle: "Connects only to localhost:20128 using your own browser login",
                    showDivider: true
                ) {
                    StatusBadge(text: nineRouterStatus.0, color: nineRouterStatus.1)
                }
                
                SettingsRow(
                    title: "Account & Dashboard",
                    subtitle: "Log in once to sync Codex 5-hour & weekly usage limits",
                    showDivider: false
                ) {
                    HStack(spacing: 8) {
                        SettingsPillButton("Login 9router", icon: "person.badge.key.fill", tint: .orange) {
                            ai.openLogin()
                        }
                        SettingsPillButton("Dashboard", icon: "safari") {
                            ai.openDashboard()
                        }
                    }
                }
            }
            
            SettingsCard("Terminal Long Command Notifier") {
                SettingsRow(
                    title: "zsh Hook (~/.keynotch/keynotch-zsh-hook.zsh)",
                    subtitle: "Automatically shows a notch HUD when terminal commands take ≥ 10s",
                    showDivider: true
                ) {
                    StatusBadge(
                        text: devTools.isTerminalHookInstalled ? "Installed" : "Not Installed",
                        color: devTools.isTerminalHookInstalled ? .green : .orange
                    )
                }
                
                SettingsRow(
                    title: "Install & Test Hook",
                    subtitle: "Also adds `keynotch-notify \"message\"` for manual CLI alerts",
                    showDivider: false
                ) {
                    HStack(spacing: 8) {
                        SettingsPillButton(
                            devTools.isTerminalHookInstalled ? "Reinstall Hook" : "Install Hook",
                            icon: "terminal.fill",
                            tint: .cyan
                        ) {
                            devTools.installTerminalHook()
                        }
                        SettingsPillButton("Test HUD", icon: "play.fill") {
                            devTools.testCommandNotification()
                        }
                    }
                }
            }
        }
        .onAppear {
            devTools.refreshTerminalHookStatus()
        }
    }
    
    private var claudeSummaryText: String {
        if let updated = ai.claude?.updatedAt {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return "Last snapshot at \(f.string(from: updated)) · Status: \(agents.claude)"
        }
        return "Appears automatically after Claude Code responds in your terminal"
    }
}

// MARK: - 5. Clipboard & Tools Settings Section

private struct ClipboardSettingsSection: View {
    @ObservedObject var clipboard = ClipboardService.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard("Clipboard Intelligence") {
                SettingsRow(
                    title: "Clean Plain-Text Sanitizer",
                    subtitle: "Automatically strip rich text styles and hidden formatting when copying",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { clipboard.autoCleanPlainText },
                        set: { _ in clipboard.toggleAutoCleanPlainText() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Sequential Auto-Queue Mode",
                    subtitle: "Queue copied snippets automatically for ordered pasting via ⌥ ⇧ V",
                    showDivider: false
                ) {
                    Toggle("", isOn: Binding(
                        get: { clipboard.autoQueueMode },
                        set: { _ in clipboard.toggleAutoQueueMode() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
            }
            
            SettingsCard("Stored Data & Tools") {
                SettingsRow(
                    title: "Clipboard History",
                    subtitle: "\(clipboard.history.count) saved items in local history",
                    showDivider: true
                ) {
                    SettingsPillButton("Clear History", icon: "trash", tint: .red) {
                        clipboard.clearHistory()
                    }
                    .opacity(clipboard.history.isEmpty ? 0.45 : 1.0)
                    .disabled(clipboard.history.isEmpty)
                }
                
                SettingsRow(
                    title: "Sequential Paste Queue",
                    subtitle: "\(clipboard.pasteQueue.count) items waiting in queue",
                    showDivider: true
                ) {
                    SettingsPillButton("Clear Queue", icon: "xmark.circle", tint: .orange) {
                        clipboard.clearQueue()
                    }
                    .opacity(clipboard.pasteQueue.isEmpty ? 0.45 : 1.0)
                    .disabled(clipboard.pasteQueue.isEmpty)
                }
                
                SettingsRow(
                    title: "Screen Color Picker (Loupe)",
                    subtitle: "Sample any pixel on screen and copy its HEX color immediately",
                    showDivider: true
                ) {
                    SettingsPillButton("Pick Color", icon: "eyedropper") {
                        SettingsWindowController.shared.close()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            DevToolsService.shared.pickColor()
                        }
                    }
                }
                
                SettingsRow(
                    title: "1-Click Screen OCR (Snip & Copy)",
                    subtitle: "Capture any region on screen and extract text to clipboard via Vision",
                    showDivider: false
                ) {
                    SettingsPillButton("Snip OCR", icon: "text.viewfinder", tint: .cyan) {
                        SettingsWindowController.shared.close()
                        FileConverterService.shared.captureScreenAndOCR()
                    }
                }
            }
        }
    }
}

// MARK: - 6. Shortcuts Settings Section

private struct ShortcutsSettingsSection: View {
    private let shortcuts: [(title: String, desc: String, keys: [String])] = [
        ("Expand / Collapse KeyNotch", "Open or close the Dynamic Island from anywhere", ["⌥", "Space"]),
        ("1-Click Screen OCR", "Snip any area of the screen and copy recognized text", ["⌥", "⇧", "O"]),
        ("Paste Next Snippet (Queue)", "Pop and paste the next item in Sequential Queue", ["⌥", "⇧", "V"]),
        ("Global Microphone Mute", "Toggle system microphone mute during meetings", ["⌥", "⇧", "M"]),
        ("Screen Color Picker", "Activate native macOS pixel color loupe", ["⌥", "⇧", "C"]),
        ("Switch Tabs (When Expanded)", "Navigate between enabled tabs smoothly", ["←", "→"]),
        ("2-Finger Swipe (When Expanded)", "Swipe left/right on Trackpad over the notch", ["Trackpad"])
    ]
    
    var body: some View {
        SettingsCard("Global & Island Shortcuts") {
            ForEach(Array(shortcuts.enumerated()), id: \.offset) { index, item in
                SettingsRow(
                    title: item.title,
                    subtitle: item.desc,
                    showDivider: index < shortcuts.count - 1
                ) {
                    HStack(spacing: 4) {
                        ForEach(item.keys, id: \.self) { key in
                            Text(key)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.9))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.11))
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .stroke(Color.white.opacity(0.18), lineWidth: 0.75)
                                )
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 7. Permissions & About Settings Section

private struct PermissionsAboutSettingsSection: View {
    @ObservedObject var launch = LaunchAtLoginService.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard("macOS Privacy Permissions") {
                permissionRow(
                    title: "Calendar Access",
                    subtitle: "Detects real upcoming Google Meet / Zoom / Teams links",
                    granted: launch.calendarGranted,
                    pane: .calendar,
                    showDivider: true
                )
                
                permissionRow(
                    title: "Camera Access",
                    subtitle: "Powers quick video call framing mirror preview",
                    granted: launch.cameraGranted,
                    pane: .camera,
                    showDivider: true
                )
                
                permissionRow(
                    title: "Microphone Access",
                    subtitle: "Enables meeting privacy radar and global mic mute",
                    granted: launch.microphoneGranted,
                    pane: .microphone,
                    showDivider: true
                )
                
                permissionRow(
                    title: "Accessibility",
                    subtitle: "Used for media key HUD interception & WhatsApp Quick Reply",
                    granted: launch.accessibilityGranted,
                    pane: .accessibility,
                    showDivider: true
                )
                
                permissionRow(
                    title: "Full Disk Access",
                    subtitle: "Allows reading local WhatsApp Desktop messages & calls",
                    granted: launch.fullDiskAccessGranted,
                    pane: .fullDiskAccess,
                    showDivider: false
                )
            }
            
            SettingsCard("About KeyNotch") {
                SettingsRow(
                    title: "Version",
                    subtitle: "Zero-Xcode Native Swift · AppKit + SwiftUI",
                    showDivider: true
                ) {
                    Text("1.0.0")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.75))
                }
                
                SettingsRow(
                    title: "App Location",
                    subtitle: Bundle.main.bundlePath,
                    showDivider: true
                ) {
                    SettingsPillButton("Refresh Status", icon: "arrow.clockwise") {
                        launch.refreshAllStatuses()
                    }
                }
                
                SettingsRow(
                    title: "Quit Application",
                    subtitle: "Stop KeyNotch and remove it from the menu bar",
                    showDivider: false
                ) {
                    SettingsPillButton("Quit KeyNotch", icon: "power", tint: .red) {
                        NSApplication.shared.terminate(nil)
                    }
                }
            }
        }
    }
    
    private func permissionRow(
        title: String,
        subtitle: String,
        granted: Bool,
        pane: SystemSettingsPane,
        showDivider: Bool
    ) -> some View {
        SettingsRow(title: title, subtitle: subtitle, showDivider: showDivider) {
            HStack(spacing: 8) {
                StatusBadge(
                    text: granted ? "Granted" : "Not Set",
                    color: granted ? .green : .orange
                )
                SettingsPillButton("Open", icon: "arrow.up.forward.app") {
                    launch.openSystemSettings(pane)
                }
            }
        }
    }
}
