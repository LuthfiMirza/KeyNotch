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
    
    @State private var query = ""
    @State private var target: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init() {}
    
    public var body: some View {
        HStack(spacing: 0) {
            // MARK: Left Sidebar (macOS System Settings Style)
            sidebarView
                .frame(width: 215)
                .background(Group {
                    if reduceTransparency { Color(nsColor: .windowBackgroundColor) }
                    else if #available(macOS 26, *) { Color.clear.glassEffect(.regular, in: Rectangle()) }
                    else { VisualEffectBlur(material: .sidebar, blendingMode: .behindWindow) }
                })
            
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1)
            
            // MARK: Right Content Area
            VStack(spacing: 0) {
                detailHeader
                
                Divider()
                    .background(Color.primary.opacity(0.06))
                
                ScrollViewReader { reader in
                    ScrollView(.vertical, showsIndicators: true) {
                        VStack(alignment: .leading, spacing: 18) { sectionContent }
                            .environment(\.settingsSearchTarget, target)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 18)
                    }
                    .onChange(of: target) { title in
                        guard let title = title else { return }
                        DispatchQueue.main.async { reader.scrollTo(title, anchor: .center); target = nil }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(minWidth: 700, minHeight: 490)
    }
    
    // MARK: - Sidebar
    
    private var sidebarView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                // The artwork already carries the macOS icon margin, so no extra background
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 40, height: 40)
                    .accessibilityHidden(true)
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("KeyNotch")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(.primary)
                    Text("Versi \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.top, 38)
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
            
            TextField("Cari pengaturan", text: $query)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 12).padding(.bottom, 9)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 3) {
                    if !searchTerm.isEmpty && SettingsSection.allCases.allSatisfy({ $0.matches(searchTerm).isEmpty }) {
                        Text("Tidak ada pengaturan yang cocok").font(.caption).foregroundColor(.secondary)
                    }
                    ForEach(SettingsSection.allCases) { section in
                        if searchTerm.isEmpty { sidebarRow(section) }
                        else {
                            let matches = section.matches(searchTerm)
                            if !matches.isEmpty {
                                Text(section.rawValue).font(.caption).foregroundColor(.secondary)
                                ForEach(matches, id: \.self) { title in
                                    Button(title) { nav.selectedSection = section; target = title; query = "" }
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(4)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
            }
            
            Spacer()
            
            Divider()
                .background(Color.primary.opacity(0.08))
                .padding(.horizontal, 12)
            
            HStack(spacing: 8) {
                Circle()
                    .fill(Color.green)
                    .frame(width: 7, height: 7)
                
                Text(Bundle.main.bundlePath.hasPrefix("/Applications") ? "Aplikasi terpasang" : "Build lokal")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Button(action: {
                    NSApplication.shared.terminate(nil)
                }) {
                    Text("Keluar")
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
    
    private var searchTerm: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func sidebarRow(_ section: SettingsSection) -> some View {
        let isSelected = nav.selectedSection == section
        return Button(action: {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.14)) {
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
                    .foregroundColor(isSelected ? Color(nsColor: .selectedMenuItemTextColor) : .primary)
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
                    .foregroundColor(.primary)
                Text(nav.selectedSection.subtitle)
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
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
        case .characters:
            CharacterSettingsSection()
        case .productivity:
            ProductivitySettingsSection()
        case .features:
            FeaturesSettingsSection()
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

// MARK: - 1. General Settings Section

private struct GeneralSettingsSection: View {
    @ObservedObject var state = IslandState.shared
    @ObservedObject var launch = LaunchAtLoginService.shared
    @ObservedObject var caffeinate = CaffeinateService.shared
    @ObservedObject var mic = MicrophoneService.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard("Saat login") {
                SettingsRow(
                    title: "Buka KeyNotch saat login",
                    subtitle: "Mulai KeyNotch saat Anda masuk ke macOS",
                    showDivider: true
                ) {
                    Toggle("Buka KeyNotch saat login", isOn: Binding(
                        get: { launch.isEnabled },
                        set: { launch.setEnabled($0) }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Item login macOS",
                    subtitle: "Kelola aplikasi yang dibuka saat login di Pengaturan Sistem",
                    showDivider: false
                ) {
                    SettingsPillButton("Buka item login", icon: "arrow.up.forward.app") {
                        launch.openSystemSettings(.loginItems)
                    }
                }
            }
            
            SettingsCard("Perilaku dan ukuran notch") {
                NotchDisplayRow()

                SettingsRow(
                    title: "Lebar notch terbuka",
                    subtitle: "Atur lebar notch saat terbuka",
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
                    title: "Intip saat kursor mendekat",
                    subtitle: "Sisakan tepi 4 piksel saat diam; arahkan kursor untuk mengintip",
                    showDivider: true
                ) {
                    Toggle("Intip saat kursor mendekat", isOn: Binding(
                        get: { state.isHoverPeekMode },
                        set: { state.setHoverPeekMode($0) }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Sembunyikan saat layar penuh",
                    subtitle: "Sembunyikan notch ketika aplikasi memakai layar penuh",
                    showDivider: true
                ) {
                    Toggle("Sembunyikan saat layar penuh", isOn: Binding(
                        get: { state.autoHideOnFullScreen },
                        set: { _ in state.toggleAutoHideFullScreen() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Sembunyikan notch sementara",
                    subtitle: "Sembunyikan seluruh notch hingga diaktifkan kembali",
                    showDivider: false
                ) {
                    Toggle("Sembunyikan notch sementara", isOn: Binding(
                        get: { state.isHidden },
                        set: { _ in state.toggleHidden() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
            }
            
            SettingsCard("Tab dan navigasi") {
                SettingsRow(
                    title: "Tab awal saat notch dibuka",
                    subtitle: "Pilih tab yang muncul pertama kali saat notch dibuka",
                    showDivider: true
                ) {
                    Picker("", selection: $state.defaultTabRawValue) {
                        Text("Ingat tab terakhir").tag("last")
                        ForEach(state.visibleTabs) { tab in
                            Text(tab.title).tag(tab.rawValue)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 175)
                }
                
                let standardTabs = IslandTab.allCases.filter { !$0.isOptional }
                ForEach(Array(standardTabs.enumerated()), id: \.element.id) { idx, tab in
                    SettingsRow(
                        title: "Tampilkan tab \(tab.title)",
                        subtitle: idx == standardTabs.count - 1 ? "Sedikitnya satu tab harus tetap terlihat" : nil,
                        showDivider: idx < standardTabs.count - 1
                    ) {
                        Toggle("Tampilkan tab \(tab.title)", isOn: Binding(
                            get: { state.isTabEnabled(tab) },
                            set: { state.setTabEnabled(tab, enabled: $0) }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .disabled(state.isTabEnabled(tab) && state.visibleTabs.filter { !$0.isOptional }.count <= 1)
                    }
                }
            }
            
            SettingsCard("Utilitas sistem") {
                SettingsRow(
                    title: "Caffeinate (Prevent Sleep)",
                    subtitle: "Cegah layar tertidur tanpa mengubah pengaturan energi",
                    showDivider: true
                ) {
                    Toggle("Caffeinate (Prevent Sleep)", isOn: Binding(
                        get: { caffeinate.isCaffeinated },
                        set: { enable in
                            if enable { caffeinate.activate() } else { caffeinate.deactivate() }
                        }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Bisukan mikrofon global",
                    subtitle: "Bisukan atau aktifkan mikrofon untuk semua aplikasi rapat",
                    showDivider: false
                ) {
                    Toggle("Bisukan mikrofon global", isOn: Binding(
                        get: { mic.isMuted },
                        set: { mic.setMute($0) }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
            }
            
            SettingsProfileCard()
            
            SettingsBackupCard()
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
                                .foregroundColor(.secondary)
                            Spacer()
                            SettingsPillButton("Muat ulang", icon: "arrow.clockwise") {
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
                                        .foregroundColor(isNext ? .mint : .secondary)
                                    Text(item.timeString)
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundColor(isNext ? .primary : .primary)
                                        .monospacedDigit()
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(isNext ? Color.mint.opacity(0.18) : Color.primary.opacity(0.04))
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
                            SettingsPillButton("Muat ulang", icon: "arrow.clockwise") {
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
                    title: "Ikuti lokasi Mac",
                    subtitle: daily.locationStatus ?? "Kabupaten/kota dipilih otomatis dari Wi-Fi sekitar. Perlu izin lokasi. Koordinat tidak disimpan.",
                    showDivider: true
                ) {
                    Toggle("Ikuti lokasi Mac", isOn: $daily.autoLocation)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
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
                                    daily.autoLocation = false
                                    cityDraft = preset
                                    countryDraft = "Indonesia"
                                    daily.country = "Indonesia"
                                    daily.city = preset
                                }) {
                                    Text(preset)
                                        .font(.system(size: 10.5, weight: active ? .bold : .medium))
                                        .foregroundColor(active ? .black : .primary)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(active ? Color.mint : Color.primary.opacity(0.08))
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
                    .fill(Color.primary.opacity(0.065))
                    .frame(height: 1)
                    .padding(.leading, 14)
                
                SettingsRow(
                    title: "Sumber jadwal",
                    subtitle: "Untuk Indonesia dengan metode Kemenag, jadwal diambil per kabupaten/kota lewat myQuran. Cibinong masuk Kab. Bogor. Kalau gagal, memakai Aladhan sebagai cadangan.",
                    showDivider: true
                ) {
                    Text(daily.prayerSource ?? "Belum dimuat")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                }
                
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
                    Toggle("Tampilkan Jadwal Sholat di Header Notch", isOn: $daily.showPrayerTimes)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Pengingat Masuk Waktu Sholat (HUD)",
                    subtitle: "Munculkan notifikasi halus di Dynamic Island menjelang atau saat adzan",
                    showDivider: true
                ) {
                    Toggle("Pengingat Masuk Waktu Sholat (HUD)", isOn: $daily.prayerReminderEnabled)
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
                        SettingsPillButton("Uji HUD", icon: "bell.fill", tint: .mint) {
                            daily.testPrayerAlertHUD()
                        }
                        Toggle("Bunyi Notifikasi Pengingat", isOn: $daily.prayerReminderSound)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                }
                
                SettingsRow(
                    title: "Tampilkan Ringkas di Compact Notch",
                    subtitle: "Tampilkan waktu sholat berikutnya / suhu saat notch dalam mode idle",
                    showDivider: false
                ) {
                    Toggle("Tampilkan Ringkas di Compact Notch", isOn: $daily.showInCompactNotch)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }
            
            // Mini Weather Settings
            SettingsCard("Mini Cuaca (Open-Meteo)") {
                SettingsRow(
                    title: "Tampilkan Suhu Cuaca",
                    subtitle: "Perbarui saat diperlukan jika data sudah berumur satu jam",
                    showDivider: true
                ) {
                    Toggle("Tampilkan Suhu Cuaca", isOn: $daily.showWeather)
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
            if c != daily.city { daily.autoLocation = false }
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
            SettingsCard("Widget notch ringkas") {
                SettingsRow(
                    title: "Tampilkan pet AI di notch ringkas",
                    subtitle: "Tampilkan pet Claude dan Codex beserta sisa kuotanya",
                    showDivider: true
                ) {
                    Toggle("Tampilkan pet AI di notch ringkas", isOn: $state.showAIPetsInCompactNotch)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Sumber lirik",
                    subtitle: state.lyricsFromAllPlayers
                        ? "Lirik dicari untuk lagu dari pemutar apa pun, termasuk YouTube di browser. Hasilnya bisa meleset untuk video yang bukan lagu."
                        : "Lirik hanya untuk lagu yang diputar di Spotify. YouTube dan pemutar lain tidak dicarikan lirik.",
                    showDivider: true
                ) {
                    Picker("Sumber lirik", selection: $state.lyricsFromAllPlayers) {
                        Text("Spotify saja").tag(false)
                        Text("Semua pemutar").tag(true)
                    }
                    .labelsHidden()
                    .frame(width: 160)
                }
                
                SettingsRow(
                    title: "Lirik di notch",
                    subtitle: "Saat lagu diputar dan lirik tersinkron ketemu, notch melebar dan menampilkan baris yang sedang dinyanyikan. Mengikuti pilihan sumber lirik. Hanya untuk notch virtual.",
                    showDivider: true
                ) {
                    Toggle("Lirik di notch", isOn: $state.showLyricsInCompactNotch)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Tampilkan hitung mundur timer",
                    subtitle: "Tampilkan hitung mundur saat timer berjalan",
                    showDivider: true
                ) {
                    Toggle("Tampilkan hitung mundur timer", isOn: $state.showTimerInCompactNotch)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Tampilkan kecepatan jaringan",
                    subtitle: "Tampilkan kecepatan unduh dan latensi jaringan",
                    showDivider: true
                ) {
                    Toggle("Tampilkan kecepatan jaringan", isOn: Binding(
                        get: { network.showInCompactNotch },
                        set: { _ in network.toggleShowInCompactNotch() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Tampilkan harga pasar",
                    subtitle: "Tampilkan harga mata uang, saham, atau kripto pilihan",
                    showDivider: true
                ) {
                    Toggle("Tampilkan harga pasar", isOn: Binding(
                        get: { market.showTickerInCompactNotch },
                        set: { _ in market.toggleShowTickerInNotch() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Simbol pasar pilihan",
                    subtitle: "Pilih simbol yang ditampilkan saat harga pasar aktif",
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
            
            SettingsCard("HUD audio dan Bluetooth") {
                SettingsRow(
                    title: "Keluaran audio utama",
                    subtitle: "Pilih speaker Mac, AirPods, atau HDMI",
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
                    title: "Mikrofon utama",
                    subtitle: "Pilih perangkat masukan untuk mikrofon sistem",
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
                    title: "HUD koneksi Bluetooth",
                    subtitle: "Tampilkan HUD saat perangkat Bluetooth terhubung",
                    showDivider: false
                ) {
                    Toggle("HUD koneksi Bluetooth", isOn: $bluetooth.showConnectHUD)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }
            
            SettingsCard("Pratinjau HUD") {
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
                        .foregroundColor(.primary)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "play.fill")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 0.75)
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
            AgendaSettingsCard()

            SettingsCard("Timer fokus dan timer cepat") {
                SettingsRow(
                    title: "Durasi awal Pomodoro",
                    subtitle: "Pilih durasi awal sesi fokus",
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
                    title: "Bunyikan suara saat timer selesai",
                    subtitle: "Putar bunyi sistem saat timer selesai",
                    showDivider: false
                ) {
                    Toggle("Bunyikan suara saat timer selesai", isOn: $pomodoro.playSoundOnFinish)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }
            
            SettingsCard("1-Click Screen OCR (⌥ ⇧ O)") {
                SettingsRow(
                    title: "Mode pengenalan teks",
                    subtitle: "Gunakan mode akurat untuk kode dan huruf kecil, atau mode cepat untuk hasil segera",
                    showDivider: true
                ) {
                    Picker("", selection: $converter.ocrAccurateMode) {
                        Text("Akurat").tag(true)
                        Text("Cepat").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 165)
                }
                
                SettingsRow(
                    title: "Uji OCR layar",
                    subtitle: "Pilih area layar untuk menyalin teks hasil pengenalan",
                    showDivider: false
                ) {
                    SettingsPillButton("Pilih area layar", icon: "text.viewfinder", tint: .cyan) {
                        SettingsWindowController.shared.close()
                        FileConverterService.shared.captureScreenAndOCR()
                    }
                }
            }
            
            SettingsCard("Papan klip dan alat cepat") {
                SettingsRow(
                    title: "Bersihkan format teks",
                    subtitle: "Hapus gaya dan format tersembunyi saat menyalin teks",
                    showDivider: true
                ) {
                    Toggle("Bersihkan format teks", isOn: Binding(
                        get: { clipboard.autoCleanPlainText },
                        set: { _ in clipboard.toggleAutoCleanPlainText() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Antrean salin otomatis",
                    subtitle: "Tempel cuplikan sesuai urutan salin dengan ⌥ ⇧ V",
                    showDivider: true
                ) {
                    Toggle("Antrean salin otomatis", isOn: Binding(
                        get: { clipboard.autoQueueMode },
                        set: { _ in clipboard.toggleAutoQueueMode() }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }
                
                SettingsRow(
                    title: "Data papan klip",
                    subtitle: "\(clipboard.history.count) item riwayat · \(clipboard.pasteQueue.count) dalam antrean",
                    showDivider: true
                ) {
                    HStack(spacing: 6) {
                        SettingsPillButton("Hapus riwayat", icon: "trash", tint: .red) {
                            clipboard.clearHistory()
                        }
                        .opacity(clipboard.history.isEmpty ? 0.45 : 1.0)
                        .disabled(clipboard.history.isEmpty)
                        
                        SettingsPillButton("Kosongkan antrean", icon: "xmark.circle", tint: .orange) {
                            clipboard.clearQueue()
                        }
                        .opacity(clipboard.pasteQueue.isEmpty ? 0.45 : 1.0)
                        .disabled(clipboard.pasteQueue.isEmpty)
                    }
                }
                
                SettingsRow(
                    title: "Pemilih warna layar",
                    subtitle: "Pilih piksel di layar untuk menyalin kode warna HEX",
                    showDivider: false
                ) {
                    SettingsPillButton("Pilih warna", icon: "eyedropper") {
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
            SettingsCard("Integrasi WhatsApp") {
                SettingsRow(
                    title: "Notifikasi WhatsApp di notch",
                    subtitle: "Tampilkan pesan dan panggilan masuk di notch",
                    showDivider: true
                ) {
                    Toggle("Notifikasi WhatsApp di notch", isOn: $wa.isEnabled)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                
                SettingsRow(
                    title: "Sembunyikan pratinjau pesan",
                    subtitle: "Tampilkan nama pengirim saja sampai Anda membuka pesan",
                    showDivider: false
                ) {
                    Toggle("Sembunyikan pratinjau pesan", isOn: $wa.hideMessagePreview)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .disabled(!wa.isEnabled)
                }
            }
            
            SettingsCard("Koneksi dan status") {
                SettingsRow(
                    title: "Pemantau basis data lokal",
                    subtitle: "Pantau perubahan basis data SQLite melalui event",
                    showDivider: true
                ) {
                    StatusBadge(
                        text: wa.isMonitoring ? "Monitoring" : (wa.isEnabled ? "Waiting for DB" : "Disabled"),
                        color: wa.isMonitoring ? .green : (wa.isEnabled ? .orange : .gray)
                    )
                }
                
                SettingsRow(
                    title: "Akses disk penuh",
                    subtitle: "Diperlukan untuk membaca pesan lokal WhatsApp Desktop",
                    showDivider: false
                ) {
                    HStack(spacing: 8) {
                        StatusBadge(
                            text: launch.fullDiskAccessGranted ? "Diizinkan" : "Required",
                            color: launch.fullDiskAccessGranted ? .green : .orange
                        )
                        if !launch.fullDiskAccessGranted {
                            SettingsPillButton("Beri akses", icon: "lock.open") {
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
    @AppStorage(ClaudeTokenPing.prefKey) private var autoPing = false
    @ObservedObject var ai = AIUsageService.shared
    @ObservedObject var agents = AgentStatusService.shared
    @ObservedObject var devTools = DevToolsService.shared
    @ObservedObject var hooks = ClaudeHookManager.shared
    @ObservedObject var health = HealthCollector.shared
    
    private func healthColor(_ level: HealthLevel) -> Color {
        switch level {
        case .working: return .green
        case .installed: return .blue
        case .attention: return .orange
        case .unknown: return .gray
        }
    }
    
    private func healthLabel(_ level: HealthLevel) -> String {
        switch level {
        case .working: return "Bekerja"
        case .installed: return "Terpasang"
        case .attention: return "Perlu tindakan"
        case .unknown: return "Tidak diketahui"
        }
    }
    
    private func quotaToggle(_ title: String, _ subtitle: String, _ key: String, defaultOn: Bool = true, divider: Bool) -> some View {
        SettingsRow(title: title, subtitle: subtitle, showDivider: divider) {
            DefaultsSwitch(key: key, defaultOn: defaultOn).accessibilityLabel(title)
        }
    }
    
    private func confirmInstall() {
        let alert = NSAlert()
        alert.messageText = "Install Claude Code hooks?"
        alert.informativeText = "KeyNotch will add 6 hooks and a status line to ~/.claude/settings.json so the notch can show Claude's state and quota.\n\nOnly session state, times and quota numbers are saved. Prompts, commands and file paths are never recorded. A backup of the file is saved first, and your other settings stay as they are."
        alert.addButton(withTitle: "Pasang")
        alert.addButton(withTitle: "Batal")
        if alert.runModal() == .alertFirstButtonReturn { hooks.install() }
    }
    
    private func confirmUninstall() {
        let alert = NSAlert()
        alert.messageText = "Remove KeyNotch's Claude Code hooks?"
        alert.informativeText = "Only KeyNotch's own entries are removed from ~/.claude/settings.json. Hooks and settings that you or other tools added are kept. A backup is saved first."
        alert.addButton(withTitle: "Hapus")
        alert.addButton(withTitle: "Batal")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn { hooks.uninstall() }
    }
    
    private var agentStatusText: String {
        switch agents.claude {
        case .working: return "Bekerja"
        case .permission: return "Menunggu izin"
        case .done: return "Baru selesai"
        case .idle: return "Siaga"
        case .sleeping: return "Tidak ada sesi aktif"
        }
    }
    
    private var nineRouterStatus: (String, Color) {
        switch ai.quotaState {
        case .ready: return ("Terhubung", .green)
        case .loading: return ("Menyinkronkan…", .blue)
        case .needsLogin: return ("Perlu login", .orange)
        case .unavailable: return ("Luring", .red)
        case .idle: return ("Siaga", .gray)
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AgentSettingsCard(health: hooks.health, detail: hooks.detail + (ai.claude?.updatedAt != nil ? " · kuota \(claudeSummaryText)" : ""), feedback: hooks.feedback, nineRouterStatus: nineRouterStatus, test: hooks.runTest, confirmInstall: confirmInstall, confirmUninstall: confirmUninstall, login: ai.openLogin, dashboard: ai.openDashboard)

            SettingsCard("Cek kesehatan") {
                ForEach(Array(health.items.enumerated()), id: \.element.id) { index, item in
                    SettingsRow(title: item.title, subtitle: item.detail, showDivider: index < health.items.count - 1) {
                        StatusBadge(text: healthLabel(item.level), color: healthColor(item.level))
                            .accessibilityLabel("\(item.title): \(healthLabel(item.level))")
                    }
                }
                if health.items.isEmpty {
                    SettingsRow(title: "Memeriksa…", subtitle: "Hanya membaca status lokal; tidak membuka Keychain atau mengambil kuota.", showDivider: false) { EmptyView() }
                }
                HStack {
                    Spacer()
                    SettingsPillButton(health.checking ? "Memeriksa…" : "Periksa ulang", icon: "arrow.clockwise", tint: .blue) { health.refresh() }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
            }
            .onAppear { health.refresh() }
            
            SettingsCard("Peringatan kuota") {
                quotaToggle("Kuota Claude langsung melalui Keychain", "Gunakan kredensial Claude Code dari Keychain untuk meminta kuota ke Anthropic. Kredensial tidak disimpan atau dicatat. Dialog izin macOS hanya muncul saat kamu menekan muat ulang di tab AI. Bawaan mati: gunakan data statusline saja.", ClaudeLiveUsage.prefKey, defaultOn: false, divider: true)
                SettingsRow(title: "Perbarui token Claude otomatis", subtitle: "Saat token kedaluwarsa dan kamu membuka tab AI atau menekan muat ulang, jalankan satu permintaan Haiku kecil lewat Claude Code. Memakai sedikit kuota, bisa memulai jendela 5 jam, paling sering sekali per jam. Butuh kuota langsung menyala.", showDivider: true) {
                    Toggle("", isOn: $autoPing)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .accessibilityLabel("Perbarui token Claude otomatis")
                }
                quotaToggle("Peringatan pemakaian 80%", "Tampilkan satu HUD per periode saat pemakaian melewati 80%", AIUsageService.prefWarn80, divider: true)
                quotaToggle("Peringatan pemakaian 95%", "Tampilkan satu HUD per periode saat pemakaian melewati 95%", AIUsageService.prefWarn95, divider: true)
                quotaToggle("Beri tahu saat kuota direset", "Hanya beri tahu setelah reset teramati, bukan dari data lama", AIUsageService.prefReset, divider: false)
            }
            
            SettingsCard("Localhost Port Radar") {
                SettingsRow(
                    title: "Port tambahan",
                    subtitle: "Pisahkan nomor port dengan koma, misalnya 3005, 7000, 9222",
                    showDivider: true
                ) {
                    TextField("3005, 7000, 9222", text: $devTools.customPortsText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 175)
                }
                
                SettingsRow(
                    title: "Layanan dikenali otomatis",
                    subtitle: DevToolsService.knownServices.map { ":\($0.port) \($0.name)" }.joined(separator: " · ") + ". Port lain bisa ditambah di atas.",
                    showDivider: true
                ) {
                    EmptyView()
                }
                
                SettingsRow(
                    title: "Server lokal aktif",
                    subtitle: devTools.activePorts.isEmpty
                        ? "No active dev servers scanned yet"
                        : devTools.activePorts.map { port in
                            let name = DevToolsService.serviceName(for: port.port).map { " \($0)" } ?? ""
                            return ":\(port.port)\(name) (\(port.command))"
                        }.joined(separator: ", "),
                    showDivider: false
                ) {
                    SettingsPillButton(devTools.isScanning ? "Memindai…" : "Pindai sekarang", icon: "antenna.radiowaves.left.and.right", tint: .purple) {
                        devTools.scanActivePorts()
                    }
                }
            }
            
            SettingsCard("Notifikasi perintah terminal") {
                SettingsRow(
                    title: "Durasi minimum perintah",
                    subtitle: "Tampilkan HUD bila perintah terminal berjalan selama durasi ini atau lebih",
                    showDivider: true
                ) {
                    Picker("", selection: $devTools.terminalMinDuration) {
                        Text("5 detik").tag(5)
                        Text("10 detik (bawaan)").tag(10)
                        Text("15 detik").tag(15)
                        Text("30 detik").tag(30)
                        Text("60 detik").tag(60)
                    }
                    .labelsHidden()
                    .frame(width: 165)
                }
                
                SettingsRow(
                    title: "zsh Hook (~/.keynotch/keynotch-zsh-hook.zsh)",
                    subtitle: "Also provides `keynotch-notify \"message\"` for manual CLI notifications",
                    showDivider: false, stacked: true
                ) {
                    HStack(spacing: 8) {
                        StatusBadge(
                            text: devTools.isTerminalHookInstalled ? "Terpasang" : "Belum terpasang",
                            color: devTools.isTerminalHookInstalled ? .green : .orange
                        )
                        SettingsPillButton(
                            devTools.isTerminalHookInstalled ? "Pasang ulang" : "Pasang hook",
                            icon: "terminal.fill",
                            tint: .cyan
                        ) {
                            devTools.installTerminalHook()
                        }
                        SettingsPillButton("Uji HUD", icon: "play.fill") {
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
            let pctText = ai.claudeFiveHour.map { " · \(Int($0.rounded()))% tersisa" } ?? ""
            return "Data kuota terakhir \(f.string(from: updated))\(pctText) · \(agentStatusText)"
        }
        return "Muncul setelah Claude Code merespons di terminal"
    }
}

// MARK: - 7. Shortcuts Settings Section

private struct ShortcutsSettingsSection: View {
    @ObservedObject var registry = ModuleRegistry.shared
    
    private var shortcuts: [(title: String, desc: String, keys: [String])] {
        var list = baseShortcuts
        if registry.isEnabled("tasbih") {
            list.insert(("Tambah hitungan dzikir", "Menambah satu pada penghitung dzikir (modul Fitur)", ["⌥", "⇧", "T"]), at: 5)
        }
        return list
    }
    
    private let baseShortcuts: [(title: String, desc: String, keys: [String])] = [
        ("Buka atau tutup KeyNotch", "Buka atau tutup notch dari aplikasi mana pun", ["⌥", "Space"]),
        ("OCR layar", "Pilih area layar untuk menyalin teksnya", ["⌥", "⇧", "O"]),
        ("Tempel cuplikan berikutnya", "Tempel item berikutnya dari antrean", ["⌥", "⇧", "V"]),
        ("Bisukan mikrofon global", "Aktifkan atau bisukan mikrofon saat rapat", ["⌥", "⇧", "M"]),
        ("Pemilih warna layar", "Ambil warna piksel dengan alat macOS", ["⌥", "⇧", "C"]),
        ("Pindah tab saat notch terbuka", "Beralih di antara tab aktif", ["←", "→"]),
        ("Geser dua jari saat notch terbuka", "Geser ke kiri atau kanan di atas notch dengan trackpad", ["Trackpad"]),
        ("Tutup Pengaturan", "Tutup jendela pengaturan ini", ["⌘", "W"])
    ]
    
    var body: some View {
        SettingsCard("Pintasan global dan notch") {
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
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.primary.opacity(0.11))
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .stroke(Color.primary.opacity(0.18), lineWidth: 0.75)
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
            SettingsCard("Izin privasi macOS") {
                permissionRow(title: "Akses kalender", subtitle: "Detects real upcoming Google Meet / Zoom / Teams links", granted: launch.calendarGranted, pane: .calendar, showDivider: true)
                permissionRow(title: "Akses kamera", subtitle: "Powers Quick Mirror Check & video call framing preview", granted: launch.cameraGranted, pane: .camera, showDivider: true)
                permissionRow(title: "Akses mikrofon", subtitle: "Enables meeting privacy radar and global mic mute", granted: launch.microphoneGranted, pane: .microphone, showDivider: true)
                permissionRow(title: "Aksesibilitas", subtitle: "Used for media key HUD interception & WhatsApp Quick Reply", granted: launch.accessibilityGranted, pane: .accessibility, showDivider: true)
                permissionRow(title: "Akses disk penuh", subtitle: "Allows reading local WhatsApp Desktop messages & calls", granted: launch.fullDiskAccessGranted, pane: .fullDiskAccess, showDivider: false)
            }
            
            SettingsCard("Privasi dan data") {
                ForEach(Array(Self.dataNotes.enumerated()), id: \.offset) { index, note in
                    SettingsRow(title: note.0, subtitle: note.1, showDivider: true) { EmptyView() }
                }
                SettingsRow(
                    title: "Hapus data KeyNotch",
                    subtitle: "Clears clipboard history, paste queue, file shelf, Claude status files, saved quota numbers and the bill list. Settings, hooks and other apps' data stay.",
                    showDivider: false
                ) {
                    SettingsPillButton("Hapus…", icon: "trash", tint: .red) { confirmDeleteData() }
                }
            }
            
            SettingsCard("Tentang KeyNotch") {
                SettingsRow(title: "Versi", subtitle: "Zero-Xcode Native Swift · AppKit + SwiftUI", showDivider: true) {
                    Text("1.0.0")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                
                SettingsRow(title: "Lokasi aplikasi", subtitle: Bundle.main.bundlePath, showDivider: true) {
                    SettingsPillButton("Perbarui status", icon: "arrow.clockwise") {
                        launch.refreshAllStatuses()
                    }
                }
                
                SettingsRow(title: "Keluar dari aplikasi", subtitle: "Tutup KeyNotch dan hapus ikonnya dari bar menu", showDivider: false) {
                    SettingsPillButton("Keluar dari KeyNotch", icon: "power", tint: .red) {
                        NSApplication.shared.terminate(nil)
                    }
                }
            }
        }
    }
    
    private static let dataNotes: [(String, String)] = [
        ("WhatsApp dan panggilan", "Reads WhatsApp Desktop's local message and call databases, read-only, to show alerts. Nothing is sent anywhere. Turn it off in WhatsApp & Calls."),
        ("Kalender", "Judul, jadwal, nama kalender, dan tautan rapat dibaca dari Kalender macOS saat dibutuhkan. KeyNotch tidak menyalin isi acara ke disk atau memasukkannya ke ekspor Pengaturan."),
        ("Pengingat Apple", "Akses diminta hanya saat fitur dinyalakan. Pengingat dibaca saat bagiannya terbuka. Penyelesaian dan penambahan ditulis ke Pengingat macOS lewat EventKit. KeyNotch tidak menyalin isi pengingat ke disk atau memasukkannya ke ekspor Pengaturan."),
        ("Papan klip dan rak berkas", "Keeps recent copied text and the files you staged, on this Mac only."),
        ("Kamera dan mikrofon", "Only checks whether they are in use. Quick Mirror shows a live preview and never records."),
        ("Pengingat tagihan", "Nama, tanggal, dan jumlah opsional yang kamu ketik disimpan di Mac ini saja. Tidak ada nomor rekening, tidak ada pembayaran. Jumlah tidak pernah ditampilkan di notifikasi."),
        ("Claude Code", "Hooks save session state and times; the status line saves quota percentages. Prompts, commands and paths are never stored. Live quota is off by default. When on, it reads Claude Code's token from the Keychain for the request only, and only the AI tab's refresh button can make macOS ask for permission."),
        ("9router", "Reads quota through your own login on 127.0.0.1. KeyNotch never sees your password."),
        ("Internet", "lrclib.net (song and artist, for lyrics), CoinGecko, Yahoo Finance and open.er-api.com (prices), Open-Meteo and Aladhan (your chosen city, for weather and prayer times), and a ping to 1.1.1.1 or 8.8.8.8.")
    ]
    
    private func confirmDeleteData() {
        let alert = NSAlert()
        alert.messageText = "Delete KeyNotch data?"
        alert.informativeText = "This clears clipboard history, the paste queue, the file shelf and KeyNotch's Claude status files. It cannot be undone. Your files, settings and hooks are not touched."
        alert.addButton(withTitle: "Hapus")
        alert.addButton(withTitle: "Batal")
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
        BillsModule.shared.removeAll()
        BillStore.wipe()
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
                StatusBadge(text: granted ? "Diizinkan" : "Belum diatur", color: granted ? .green : .orange)
                SettingsPillButton("Buka", icon: "arrow.up.forward.app") {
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
    
    init(key: String, defaultOn: Bool = true) {
        self.key = key
        _isOn = State(initialValue: (UserDefaults.standard.object(forKey: key) as? Bool) ?? defaultOn)
    }
    
    var body: some View {
        Toggle("", isOn: Binding(get: { isOn }, set: { isOn = $0; UserDefaults.standard.set($0, forKey: key) }))
            .toggleStyle(.switch)
            .labelsHidden()
    }
}
