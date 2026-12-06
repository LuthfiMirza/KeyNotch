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
                .frame(width: 215)
                .background(VisualEffectBlur(material: .sidebar, blendingMode: .behindWindow))
            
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
        .frame(minWidth: 700, minHeight: 490)
    }
    
    // MARK: - Sidebar
    
    private var sidebarView: some View {
        VStack(alignment: .leading, spacing: 0) {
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
            .padding(.bottom, 14)
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 3) {
                    ForEach(SettingsSection.allCases) { section in
                        sidebarRow(section)
                    }
                }
                .padding(.horizontal, 10)
            }
            
            Spacer()
            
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
        case .dailyInfo:
            DailyInfoSettingsSection()
        case .notchHUD:
            NotchHUDSettingsSection()
        case .productivity:
            ProductivitySettingsSection()
        case .whatsapp:
            WhatsAppSettingsSection()
        case .aiDev:
            AIDevSettingsSection()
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
                
                // The text column gives way first, so badges and buttons never wrap
                control.layoutPriority(1)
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
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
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
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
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
            
            SettingsCard("Notch Behavior & Size") {
                SettingsRow(
                    title: "Expanded Island Width",
                    subtitle: "Customize how wide the Dynamic Island opens on your display",
                    showDivider: true
                ) {
                    Picker("", selection: $state.expandedWidthPreset) {
                        Text("Compact (520px)").tag(520)
                        Text("Standard (540px)").tag(540)
                        Text("Wide (600px)").tag(600)
                    }
                    .labelsHidden()
                    .frame(width: 165)
                }
                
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
        }
    }
}

// MARK: - 2. Daily Info (Jadwal Sholat & Mini Cuaca) Settings Section

private struct DailyInfoSettingsSection: View {
    @ObservedObject var daily = DailyInfoService.shared
    @State private var cityDraft: String = DailyInfoService.shared.city
    @State private var countryDraft: String = DailyInfoService.shared.country
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Live Today's Schedule Preview
            SettingsCard("Jadwal Sholat Hari Ini · \(daily.city)") {
                VStack(spacing: 10) {
                    if daily.prayers.isEmpty {
                        HStack {
                            Text(daily.isRefreshing ? "Mengambil jadwal sholat…" : "Jadwal belum tersedia")
                                .font(.system(size: 11.5))
                                .foregroundColor(.white.opacity(0.5))
                            Spacer()
                            SettingsPillButton("Refresh", icon: "arrow.clockwise") {
                                daily.refresh(force: true)
                            }
                        }
                    } else {
                        HStack(spacing: 8) {
                            ForEach(daily.prayers) { item in
                                let isNext = item.name == daily.nextPrayerName
                                VStack(spacing: 3) {
                                    Text(item.name)
                                        .font(.system(size: 10, weight: isNext ? .bold : .medium))
                                        .foregroundColor(isNext ? .mint : .white.opacity(0.55))
                                    Text(item.timeString)
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundColor(isNext ? .white : .white.opacity(0.82))
                                        .monospacedDigit()
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(isNext ? Color.mint.opacity(0.18) : Color.white.opacity(0.04))
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(isNext ? Color.mint.opacity(0.45) : Color.clear, lineWidth: 1)
                                )
                            }
                        }
                        
                        HStack {
                            if let nextName = daily.nextPrayerName, let cd = daily.nextPrayerCountdown {
                                Label("Berikutnya: \(nextName) dalam \(cd)", systemImage: "moon.stars.fill")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.mint)
                            }
                            Spacer()
                            if let w = daily.weather {
                                Label("\(daily.city) \(w.tempString(useFahrenheit: daily.useFahrenheit))", systemImage: w.iconName)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.yellow)
                            }
                            SettingsPillButton("Refresh", icon: "arrow.clockwise") {
                                daily.refresh(force: true)
                            }
                        }
                    }
                }
                .padding(12)
            }
            
            // Location Customization
            SettingsCard("Lokasi & Metode Perhitungan") {
                SettingsRow(
                    title: "Kota (Custom / Bebas)",
                    subtitle: "Ketik nama kota Anda lalu tekan Simpan atau pilih kota cepat di bawah",
                    showDivider: true
                ) {
                    HStack(spacing: 6) {
                        TextField("Nama kota...", text: $cityDraft, onCommit: applyLocation)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 140)
                        
                        SettingsPillButton("Simpan", icon: "checkmark", tint: .mint) {
                            applyLocation()
                        }
                    }
                }
                
                // Quick City Chips
                VStack(alignment: .leading, spacing: 6) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(DailyInfoService.presetCities, id: \.self) { preset in
                                let active = daily.city.caseInsensitiveCompare(preset) == .orderedSame
                                Button(action: {
                                    cityDraft = preset
                                    countryDraft = "Indonesia"
                                    daily.country = "Indonesia"
                                    daily.city = preset
                                }) {
                                    Text(preset)
                                        .font(.system(size: 10.5, weight: active ? .bold : .medium))
                                        .foregroundColor(active ? .black : .white.opacity(0.75))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(active ? Color.mint : Color.white.opacity(0.08))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                
                Rectangle()
                    .fill(Color.white.opacity(0.065))
                    .frame(height: 1)
                    .padding(.leading, 14)
                
                SettingsRow(
                    title: "Negara",
                    subtitle: "Default: Indonesia (ubah jika sedang berada di luar negeri)",
                    showDivider: true
                ) {
                    TextField("Negara...", text: $countryDraft, onCommit: applyLocation)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 140)
                }
                
                SettingsRow(
                    title: "Metode Hisab / Perhitungan",
                    subtitle: "Kemenag RI (Method 20) direkomendasikan untuk seluruh wilayah Indonesia",
                    showDivider: false
                ) {
                    Picker("", selection: $daily.calculationMethodRaw) {
                        ForEach(PrayerCalculationMethod.allCases) { method in
                            Text(method.displayName).tag(method.rawValue)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 190)
                }
            }
            
            // Prayer Alerts & Display Toggles
            SettingsCard("Pengingat Adzan & Tampilan Notch") {
                SettingsRow(
                    title: "Tampilkan Jadwal Sholat di Header Notch",
                    subtitle: "Menampilkan waktu sholat berikutnya & countdown saat notch dibuka",
                    showDivider: true
                ) {
                    Toggle("", isOn: $daily.showPrayerTimes)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Pengingat Masuk Waktu Sholat (HUD)",
                    subtitle: "Munculkan notifikasi halus di Dynamic Island menjelang atau saat adzan",
                    showDivider: true
                ) {
                    Toggle("", isOn: $daily.prayerReminderEnabled)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Waktu Pengingat Sebelum Adzan",
                    subtitle: "Pilih kapan HUD pengingat muncul sebelum waktu sholat tiba",
                    showDivider: true
                ) {
                    Picker("", selection: $daily.prayerReminderMinutesBefore) {
                        Text("Tepat Waktu (0m)").tag(0)
                        Text("5 menit sebelum").tag(5)
                        Text("10 menit sebelum").tag(10)
                        Text("15 menit sebelum").tag(15)
                    }
                    .labelsHidden()
                    .frame(width: 155)
                    .disabled(!daily.prayerReminderEnabled)
                }
                
                SettingsRow(
                    title: "Bunyi Notifikasi Pengingat",
                    subtitle: "Mainkan bunyi halus saat pengingat waktu sholat muncul",
                    showDivider: true
                ) {
                    HStack(spacing: 8) {
                        SettingsPillButton("Test HUD", icon: "bell.fill", tint: .mint) {
                            daily.testPrayerAlertHUD()
                        }
                        Toggle("", isOn: $daily.prayerReminderSound)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                }
                
                SettingsRow(
                    title: "Tampilkan Ringkas di Compact Notch",
                    subtitle: "Tampilkan waktu sholat berikutnya / suhu saat notch dalam mode idle",
                    showDivider: false
                ) {
                    Toggle("", isOn: $daily.showInCompactNotch)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }
            
            // Mini Weather Settings
            SettingsCard("Mini Cuaca (Open-Meteo)") {
                SettingsRow(
                    title: "Tampilkan Suhu Cuaca",
                    subtitle: "Fetch otomatis 1x per jam secara gratis tanpa API key",
                    showDivider: true
                ) {
                    Toggle("", isOn: $daily.showWeather)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Satuan Suhu",
                    subtitle: "Pilih Celsius (°C) atau Fahrenheit (°F)",
                    showDivider: false
                ) {
                    Picker("", selection: $daily.useFahrenheit) {
                        Text("Celsius (°C)").tag(false)
                        Text("Fahrenheit (°F)").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 185)
                }
            }
        }
        .onAppear {
            cityDraft = daily.city
            countryDraft = daily.country
            daily.recomputeNextPrayer()
        }
    }
    
    private func applyLocation() {
        let c = cityDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let co = countryDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !co.isEmpty && co != daily.country {
            daily.country = co
        }
        if !c.isEmpty {
            daily.city = c
        }
    }
}

// MARK: - 3. Notch & HUD Settings Section

private struct NotchHUDSettingsSection: View {
    @ObservedObject var state = IslandState.shared
    @ObservedObject var network = NetworkMonitorService.shared
    @ObservedObject var market = MarketTickerService.shared
    @ObservedObject var bluetooth = BluetoothService.shared
    @ObservedObject var audio = AudioDeviceService.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard("Compact Notch Widgets") {
                SettingsRow(
                    title: "Show AI Pets in Compact Notch",
                    subtitle: "Display Claude & Codex pixel pets and remaining quota in compact notch",
                    showDivider: true
                ) {
                    Toggle("", isOn: $state.showAIPetsInCompactNotch)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Couple Characters Instead of Claude Pet",
                    subtitle: "Show the two chibi characters in the compact notch for Claude activity",
                    showDivider: true
                ) {
                    Toggle("", isOn: $state.useCouplePet)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Show Timer Countdown in Compact Notch",
                    subtitle: "Display live MM:SS ring & countdown while Focus/Quick Timer is running",
                    showDivider: true
                ) {
                    Toggle("", isOn: $state.showTimerInCompactNotch)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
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
            
            SettingsCard("Audio & Bluetooth HUD") {
                SettingsRow(
                    title: "Default Audio Output",
                    subtitle: "Switch Mac output speakers, AirPods, or HDMI directly",
                    showDivider: true
                ) {
                    Picker("", selection: Binding(
                        get: { audio.defaultOutputID },
                        set: { id in
                            if let dev = audio.outputDevices.first(where: { $0.id == id }) {
                                audio.setDefaultOutput(dev)
                            }
                        }
                    )) {
                        ForEach(audio.outputDevices) { dev in
                            Text(dev.name).tag(dev.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }
                
                SettingsRow(
                    title: "Default Microphone Input",
                    subtitle: "Switch active system microphone input device",
                    showDivider: true
                ) {
                    Picker("", selection: Binding(
                        get: { audio.defaultInputID },
                        set: { id in
                            if let dev = audio.inputDevices.first(where: { $0.id == id }) {
                                audio.setDefaultInput(dev)
                            }
                        }
                    )) {
                        ForEach(audio.inputDevices) { dev in
                            Text(dev.name).tag(dev.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }
                
                SettingsRow(
                    title: "Bluetooth Connect Popup HUD",
                    subtitle: "Show animated notch capsule whenever a Bluetooth device connects",
                    showDivider: false
                ) {
                    Toggle("", isOn: $bluetooth.showConnectHUD)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }
            
            SettingsCard("Live HUD Previews") {
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        previewCardButton(title: "Charging HUD", subtitle: "MagSafe 70%", icon: "bolt.fill", color: .green) {
                            BatteryService.shared.triggerTestChargingHUD(percent: 70)
                        }
                        previewCardButton(title: "Bluetooth HUD", subtitle: "AirBuds Pro", icon: "headphones", color: .blue) {
                            BluetoothService.shared.triggerTestBluetoothHUD(name: "AirBuds Pro", battery: 70)
                        }
                    }
                    
                    HStack(spacing: 10) {
                        previewCardButton(title: "WhatsApp Toast", subtitle: "Quick Reply HUD", icon: "message.fill", color: Color(red: 0.16, green: 0.80, blue: 0.44)) {
                            WhatsAppNotificationService.shared.simulateIncomingMessage()
                        }
                        previewCardButton(title: "Incoming Audio Call", subtitle: "Compact Call Banner", icon: "phone.fill", color: .orange) {
                            WhatsAppNotificationService.shared.simulateIncomingCall(caller: "Wesley Tingey", isVideo: false, source: "from iPhone")
                        }
                    }
                    
                    HStack(spacing: 10) {
                        previewCardButton(title: "Incoming Video Call", subtitle: "Widescreen + Camera", icon: "video.fill", color: .purple) {
                            WhatsAppNotificationService.shared.simulateIncomingCall(caller: "fuad UGSI", isVideo: true, source: "WhatsApp Video")
                        }
                        previewCardButton(title: "Active Call Timer", subtitle: "Waveform Pill", icon: "waveform", color: .cyan) {
                            IslandState.shared.startActiveCall(caller: "Wesley Tingey", source: "from iPhone", isVideo: false, avatarImagePath: WhatsAppNotificationService.shared.findAnyAvatar())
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

// MARK: - 4. Productivity (Timer, OCR, Clipboard & Tools) Settings Section

private struct ProductivitySettingsSection: View {
    @ObservedObject var pomodoro = PomodoroService.shared
    @ObservedObject var converter = FileConverterService.shared
    @ObservedObject var clipboard = ClipboardService.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard("Focus & Quick Timer") {
                SettingsRow(
                    title: "Default Pomodoro Duration",
                    subtitle: "Starting duration for the primary Focus Timer preset",
                    showDivider: true
                ) {
                    Picker("", selection: $pomodoro.defaultPomodoroMinutes) {
                        Text("15 min").tag(15)
                        Text("20 min").tag(20)
                        Text("25 min (Default)").tag(25)
                        Text("30 min").tag(30)
                        Text("45 min").tag(45)
                        Text("50 min").tag(50)
                    }
                    .labelsHidden()
                    .frame(width: 155)
                }
                
                SettingsRow(
                    title: "Play Sound When Timer Finishes",
                    subtitle: "Emit a gentle system beep alongside the completion HUD",
                    showDivider: false
                ) {
                    Toggle("", isOn: $pomodoro.playSoundOnFinish)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }
            
            SettingsCard("1-Click Screen OCR (⌥ ⇧ O)") {
                SettingsRow(
                    title: "Recognition Engine Mode",
                    subtitle: "Accurate gives best quality for code & small fonts; Fast prioritizes speed",
                    showDivider: true
                ) {
                    Picker("", selection: $converter.ocrAccurateMode) {
                        Text("Accurate").tag(true)
                        Text("Fast").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 165)
                }
                
                SettingsRow(
                    title: "Test Interactive Screen OCR",
                    subtitle: "Select any region on screen and automatically copy extracted text",
                    showDivider: false
                ) {
                    SettingsPillButton("Snip OCR Now", icon: "text.viewfinder", tint: .cyan) {
                        SettingsWindowController.shared.close()
                        FileConverterService.shared.captureScreenAndOCR()
                    }
                }
            }
            
            SettingsCard("Clipboard & Quick Tools") {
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
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { clipboard.autoQueueMode },
                        set: { _ in clipboard.toggleAutoQueueMode() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Stored Clipboard Data",
                    subtitle: "\(clipboard.history.count) history items · \(clipboard.pasteQueue.count) queued",
                    showDivider: true
                ) {
                    HStack(spacing: 6) {
                        SettingsPillButton("Clear History", icon: "trash", tint: .red) {
                            clipboard.clearHistory()
                        }
                        .opacity(clipboard.history.isEmpty ? 0.45 : 1.0)
                        .disabled(clipboard.history.isEmpty)
                        
                        SettingsPillButton("Clear Queue", icon: "xmark.circle", tint: .orange) {
                            clipboard.clearQueue()
                        }
                        .opacity(clipboard.pasteQueue.isEmpty ? 0.45 : 1.0)
                        .disabled(clipboard.pasteQueue.isEmpty)
                    }
                }
                
                SettingsRow(
                    title: "Screen Color Picker (Loupe)",
                    subtitle: "Sample any pixel on screen and copy its HEX color immediately",
                    showDivider: false
                ) {
                    SettingsPillButton("Pick Color", icon: "eyedropper") {
                        SettingsWindowController.shared.close()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            DevToolsService.shared.pickColor()
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 5. WhatsApp & Calls Settings Section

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

// MARK: - 6. AI & Dev Settings Section

private struct AIDevSettingsSection: View {
    @ObservedObject var ai = AIUsageService.shared
    @ObservedObject var agents = AgentStatusService.shared
    @ObservedObject var devTools = DevToolsService.shared
    @ObservedObject var hooks = ClaudeHookManager.shared
    
    private func quotaToggle(_ title: String, _ subtitle: String, _ key: String, divider: Bool) -> some View {
        SettingsRow(title: title, subtitle: subtitle, showDivider: divider) {
            DefaultsSwitch(key: key)
        }
    }
    
    private var hookBadge: (String, Color) {
        switch hooks.health {
        case .installed: return ("Installed", .green)
        case .partial: return ("Incomplete", .orange)
        case .notInstalled: return ("Not Installed", .gray)
        case .conflict: return ("Needs Attention", .red)
        }
    }
    
    private func confirmInstall() {
        let alert = NSAlert()
        alert.messageText = "Install Claude Code hooks?"
        alert.informativeText = "KeyNotch will add 6 hooks and a status line to ~/.claude/settings.json so the notch can show Claude's state and quota.\n\nOnly session state, times and quota numbers are saved. Prompts, commands and file paths are never recorded. A backup of the file is saved first, and your other settings stay as they are."
        alert.addButton(withTitle: "Install")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { hooks.install() }
    }
    
    private func confirmUninstall() {
        let alert = NSAlert()
        alert.messageText = "Remove KeyNotch's Claude Code hooks?"
        alert.informativeText = "Only KeyNotch's own entries are removed from ~/.claude/settings.json. Hooks and settings that you or other tools added are kept. A backup is saved first."
        alert.addButton(withTitle: "Remove")
        alert.addButton(withTitle: "Cancel")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn { hooks.uninstall() }
    }
    
    private var claudeHookInstalled: Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let base = home.appendingPathComponent(".keynotch")
        let scripts = ["claude-status-hook.py", "claude-statusline.py"]
        guard scripts.allSatisfy({ FileManager.default.fileExists(atPath: base.appendingPathComponent($0).path) }) else { return false }
        // The scripts alone do nothing: Claude Code must also reference them (only checks names, never shows the file)
        let settings = home.appendingPathComponent(".claude/settings.json")
        guard let text = try? String(contentsOf: settings, encoding: .utf8) else { return false }
        return scripts.allSatisfy { text.contains($0) }
    }
    
    private var agentStatusText: String {
        switch agents.claude {
        case .working: return "Working"
        case .permission: return "Waiting for permission"
        case .done: return "Just finished"
        case .idle: return "Idle"
        case .sleeping: return "No active session"
        }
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
            SettingsCard("Claude Code & 9router") {
                SettingsRow(
                    title: "Claude Hook & Status Line",
                    subtitle: hooks.detail + (ai.claude?.updatedAt != nil ? " · quota \(claudeSummaryText)" : ""),
                    showDivider: hooks.feedback != nil
                ) {
                    HStack(spacing: 8) {
                        StatusBadge(text: hookBadge.0, color: hookBadge.1)
                        if hooks.health == .installed || hooks.health == .partial {
                            SettingsPillButton("Test", icon: "checkmark.seal") { hooks.runTest() }
                            SettingsPillButton("Uninstall", icon: "trash", tint: .red) { confirmUninstall() }
                        } else if hooks.health == .notInstalled {
                            SettingsPillButton("Install", icon: "square.and.arrow.down", tint: .green) { confirmInstall() }
                        }
                        if hooks.health == .partial {
                            SettingsPillButton("Repair", icon: "wrench.and.screwdriver", tint: .orange) { confirmInstall() }
                        }
                    }
                }
                
                if let feedback = hooks.feedback {
                    SettingsRow(title: feedback, subtitle: nil, showDivider: true) { EmptyView() }
                }
                
                SettingsRow(
                    title: "9router / Codex Quota (localhost:20128)",
                    subtitle: "Connects only to your local 9router using your own browser login",
                    showDivider: false
                ) {
                    HStack(spacing: 8) {
                        StatusBadge(text: nineRouterStatus.0, color: nineRouterStatus.1)
                        SettingsPillButton("Login", icon: "person.badge.key.fill", tint: .orange) {
                            ai.openLogin()
                        }
                        SettingsPillButton("Dashboard", icon: "safari") {
                            ai.openDashboard()
                        }
                    }
                }
            }
            
            SettingsCard("Quota Alerts") {
                quotaToggle("Live Claude limits via Keychain", "Reads Claude Code's own login token from Keychain to ask Anthropic for current limits. The token is never stored or logged. Off = use the statusline snapshot only", ClaudeLiveUsage.prefKey, divider: true)
                quotaToggle("Warn at 80% used", "One HUD per limit window when usage crosses 80%", AIUsageService.prefWarn80, divider: true)
                quotaToggle("Warn at 95% used", "One HUD per limit window when usage crosses 95%", AIUsageService.prefWarn95, divider: true)
                quotaToggle("Notify when a limit resets", "Only after a reset was actually observed, never from stale data", AIUsageService.prefReset, divider: false)
            }
            
            SettingsCard("Localhost Port Radar") {
                SettingsRow(
                    title: "Custom Extra Ports to Watch",
                    subtitle: "Comma-separated ports added to automatic dev detection (e.g. 3005, 7000, 9222)",
                    showDivider: true
                ) {
                    TextField("3005, 7000, 9222", text: $devTools.customPortsText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 175)
                }
                
                SettingsRow(
                    title: "Active Localhost Servers",
                    subtitle: devTools.activePorts.isEmpty
                        ? "No active dev servers scanned yet"
                        : devTools.activePorts.map { ":\($0.port) (\($0.command))" }.joined(separator: ", "),
                    showDivider: false
                ) {
                    SettingsPillButton(devTools.isScanning ? "Scanning…" : "Scan Now", icon: "antenna.radiowaves.left.and.right", tint: .purple) {
                        devTools.scanActivePorts()
                    }
                }
            }
            
            SettingsCard("Terminal Long Command Notifier") {
                SettingsRow(
                    title: "Minimum Command Duration",
                    subtitle: "Trigger notch HUD automatically when a terminal command takes at least this long",
                    showDivider: true
                ) {
                    Picker("", selection: $devTools.terminalMinDuration) {
                        Text("5 seconds").tag(5)
                        Text("10 seconds (Default)").tag(10)
                        Text("15 seconds").tag(15)
                        Text("30 seconds").tag(30)
                        Text("60 seconds").tag(60)
                    }
                    .labelsHidden()
                    .frame(width: 165)
                }
                
                SettingsRow(
                    title: "zsh Hook (~/.keynotch/keynotch-zsh-hook.zsh)",
                    subtitle: "Also provides `keynotch-notify \"message\"` for manual CLI notifications",
                    showDivider: false
                ) {
                    HStack(spacing: 8) {
                        StatusBadge(
                            text: devTools.isTerminalHookInstalled ? "Installed" : "Not Installed",
                            color: devTools.isTerminalHookInstalled ? .green : .orange
                        )
                        SettingsPillButton(
                            devTools.isTerminalHookInstalled ? "Reinstall" : "Install Hook",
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
            hooks.refresh()
        }
    }
    
    private var claudeSummaryText: String {
        if let updated = ai.claude?.updatedAt {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            let pctText = ai.claudeFiveHour.map { " · \(Int($0.rounded()))% left" } ?? ""
            return "Last quota data \(f.string(from: updated))\(pctText) · \(agentStatusText)"
        }
        return "Appears automatically after Claude Code responds in your terminal"
    }
}

// MARK: - 7. Shortcuts Settings Section

private struct ShortcutsSettingsSection: View {
    private let shortcuts: [(title: String, desc: String, keys: [String])] = [
        ("Expand / Collapse KeyNotch", "Open or close the Dynamic Island from anywhere", ["⌥", "Space"]),
        ("1-Click Screen OCR", "Snip any area of the screen and copy recognized text", ["⌥", "⇧", "O"]),
        ("Paste Next Snippet (Queue)", "Pop and paste the next item in Sequential Queue", ["⌥", "⇧", "V"]),
        ("Global Microphone Mute", "Toggle system microphone mute during meetings", ["⌥", "⇧", "M"]),
        ("Screen Color Picker", "Activate native macOS pixel color loupe", ["⌥", "⇧", "C"]),
        ("Switch Tabs (When Expanded)", "Navigate between enabled tabs smoothly", ["←", "→"]),
        ("2-Finger Swipe (When Expanded)", "Swipe left/right on Trackpad over the notch", ["Trackpad"]),
        ("Close Settings Window", "Close this preferences window", ["⌘", "W"])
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

// MARK: - 8. Permissions & About Settings Section

private struct PermissionsAboutSettingsSection: View {
    @ObservedObject var launch = LaunchAtLoginService.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard("macOS Privacy Permissions") {
                permissionRow(title: "Calendar Access", subtitle: "Detects real upcoming Google Meet / Zoom / Teams links", granted: launch.calendarGranted, pane: .calendar, showDivider: true)
                permissionRow(title: "Camera Access", subtitle: "Powers Quick Mirror Check & video call framing preview", granted: launch.cameraGranted, pane: .camera, showDivider: true)
                permissionRow(title: "Microphone Access", subtitle: "Enables meeting privacy radar and global mic mute", granted: launch.microphoneGranted, pane: .microphone, showDivider: true)
                permissionRow(title: "Accessibility", subtitle: "Used for media key HUD interception & WhatsApp Quick Reply", granted: launch.accessibilityGranted, pane: .accessibility, showDivider: true)
                permissionRow(title: "Full Disk Access", subtitle: "Allows reading local WhatsApp Desktop messages & calls", granted: launch.fullDiskAccessGranted, pane: .fullDiskAccess, showDivider: false)
            }
            
            SettingsCard("Privacy & Data") {
                ForEach(Array(Self.dataNotes.enumerated()), id: \.offset) { index, note in
                    SettingsRow(title: note.0, subtitle: note.1, showDivider: true) { EmptyView() }
                }
                SettingsRow(
                    title: "Delete KeyNotch data",
                    subtitle: "Clears clipboard history, paste queue, file shelf, Claude status files and saved quota numbers. Settings, hooks and other apps' data stay.",
                    showDivider: false
                ) {
                    SettingsPillButton("Delete…", icon: "trash", tint: .red) { confirmDeleteData() }
                }
            }
            
            SettingsCard("About KeyNotch") {
                SettingsRow(title: "Version", subtitle: "Zero-Xcode Native Swift · AppKit + SwiftUI", showDivider: true) {
                    Text("1.0.0")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.75))
                }
                
                SettingsRow(title: "App Location", subtitle: Bundle.main.bundlePath, showDivider: true) {
                    SettingsPillButton("Refresh Status", icon: "arrow.clockwise") {
                        launch.refreshAllStatuses()
                    }
                }
                
                SettingsRow(title: "Quit Application", subtitle: "Stop KeyNotch and remove it from the menu bar", showDivider: false) {
                    SettingsPillButton("Quit KeyNotch", icon: "power", tint: .red) {
                        NSApplication.shared.terminate(nil)
                    }
                }
            }
        }
    }
    
    private static let dataNotes: [(String, String)] = [
        ("WhatsApp & Calls", "Reads WhatsApp Desktop's local message and call databases, read-only, to show alerts. Nothing is sent anywhere. Turn it off in WhatsApp & Calls."),
        ("Calendar", "Reads upcoming event titles and meeting links on this Mac to power the Join button."),
        ("Clipboard & File Shelf", "Keeps recent copied text and the files you staged, on this Mac only."),
        ("Camera & Microphone", "Only checks whether they are in use. Quick Mirror shows a live preview and never records."),
        ("Claude Code", "Hooks save session state and times; the status line saves quota percentages. Prompts, commands and paths are never stored."),
        ("9router", "Reads quota through your own login on 127.0.0.1. KeyNotch never sees your password."),
        ("Internet", "lrclib.net (song and artist, for lyrics), CoinGecko, Yahoo Finance and open.er-api.com (prices), Open-Meteo and Aladhan (your chosen city, for weather and prayer times), and a ping to 1.1.1.1 or 8.8.8.8.")
    ]
    
    private func confirmDeleteData() {
        let alert = NSAlert()
        alert.messageText = "Delete KeyNotch data?"
        alert.informativeText = "This clears clipboard history, the paste queue, the file shelf and KeyNotch's Claude status files. It cannot be undone. Your files, settings and hooks are not touched."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        alert.buttons.first?.hasDestructiveAction = true
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        ClipboardService.shared.clearHistory()
        ClipboardService.shared.clearQueue()
        FileShelfService.shared.clearAll()
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".keynotch")
        let agents = (try? FileManager.default.contentsOfDirectory(at: folder.appendingPathComponent("agents"), includingPropertiesForKeys: nil)) ?? []
        agents.filter { $0.pathExtension == "json" }.forEach { try? FileManager.default.removeItem(at: $0) }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent("claude-usage.json"))
        AIUsageService.shared.loadClaude()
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
                StatusBadge(text: granted ? "Granted" : "Not Set", color: granted ? .green : .orange)
                SettingsPillButton("Open", icon: "arrow.up.forward.app") {
                    launch.openSystemSettings(pane)
                }
            }
        }
    }
}


/// Switch backed by a UserDefaults flag (default on) that redraws when flipped
private struct DefaultsSwitch: View {
    let key: String
    @State private var isOn: Bool
    
    init(key: String) {
        self.key = key
        _isOn = State(initialValue: (UserDefaults.standard.object(forKey: key) as? Bool) ?? true)
    }
    
    var body: some View {
        Toggle("", isOn: Binding(get: { isOn }, set: { isOn = $0; UserDefaults.standard.set($0, forKey: key) }))
            .toggleStyle(.switch)
            .labelsHidden()
    }
}
