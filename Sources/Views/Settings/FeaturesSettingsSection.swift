import SwiftUI

/// "Fitur" page: a switch per module, grouped by category. The list comes from the static catalog,
/// so opening this page never creates a module. A module's options show only while it is on.
struct FeaturesSettingsSection: View {
    @ObservedObject var registry = ModuleRegistry.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(FeatureCatalog.categories, id: \.self) { category in
                SettingsCard(category) {
                    let items = FeatureCatalog.all.filter { $0.category == category }
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        FeatureRow(item: item, registry: registry, showDivider: index < items.count - 1)
                    }
                }
            }
        }
    }
}

private struct FeatureRow: View {
    let item: FeatureInfo
    @ObservedObject var registry: ModuleRegistry
    let showDivider: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            SettingsRow(title: item.title, subtitle: item.subtitle, showDivider: registry.isEnabled(item.id) || showDivider) {
                Toggle("", isOn: Binding(
                    get: { registry.isEnabled(item.id) },
                    set: { registry.setEnabled(item.id, $0) }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
                .accessibilityLabel(item.title)
            }
            if item.id == WidgetsModule.id, let module = registry.module(item.id) as? WidgetsModule {
                WidgetOptions(module: module, showDivider: showDivider)
            }
            if registry.isEnabled(item.id), item.id == "hydration" {
                HydrationOptions(showDivider: showDivider)
            }
            if registry.isEnabled(item.id), item.id == "breaks" {
                BreakOptions(showDivider: showDivider)
            }
            if registry.isEnabled(item.id), item.id == "worklimit" {
                WorkLimitOptions(showDivider: showDivider)
            }
            if registry.isEnabled(item.id), item.id == "tasbih" {
                TasbihOptions(showDivider: showDivider)
            }
            if registry.isEnabled(item.id), item.id == "bills" {
                BillsOptions(showDivider: showDivider)
            }
            if registry.isEnabled(item.id), item.id == "adzanquiet" {
                AdzanQuietOptions(showDivider: showDivider)
            }
            if registry.isEnabled(item.id), item.id == "fasting" {
                FastingOptions(showDivider: showDivider)
            }
        }
    }
}

private struct WidgetOptions: View {
    @ObservedObject var module: WidgetsModule
    let showDivider: Bool

    var body: some View {
        choice("Kartu kiri", at: \.left, showDivider: true)
        choice("Kartu kanan", at: \.right, showDivider: showDivider)
    }

    private func choice(_ title: String, at side: KeyPath<WidgetChoices, WidgetKind>, showDivider: Bool) -> some View {
        SettingsRow(title: title, showDivider: showDivider) {
            Picker(title, selection: Binding(get: { module.choices[keyPath: side] },
                                             set: { module.choose($0, at: side) })) {
                ForEach(WidgetKind.allCases) { kind in Text(kind.title).tag(kind) }
            }
            .labelsHidden()
            .frame(width: 160)
        }
    }
}

private struct HydrationOptions: View {
    @ObservedObject var module = HydrationModule.shared
    let showDivider: Bool
    
    var body: some View {
        SettingsRow(
            title: "Hari ini: \(module.state.water)/\(module.target) gelas · \(module.state.stretch)× peregangan",
            subtitle: "Reset otomatis saat tanggal berganti.",
            showDivider: showDivider
        ) {
            HStack(spacing: 6) {
                SettingsPillButton("−", icon: "drop", tint: .blue) { module.add(water: -1) }
                SettingsPillButton("+ Air", icon: "drop.fill", tint: .blue) { module.add(water: 1) }
                SettingsPillButton("+ Regang", icon: "figure.cooldown", tint: .green) { module.add(stretch: 1) }
            }
        }
    }
}

private struct BreakOptions: View {
    @ObservedObject var module = BreakReminderModule.shared
    let showDivider: Bool
    
    private static let clock: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()
    
    var body: some View {
        SettingsRow(
            title: "Setiap",
            subtitle: module.nextFire.map { "Berikutnya sekitar \(Self.clock.string(from: $0)) bila layar tetap aktif." } ?? "Menunggu layar aktif.",
            showDivider: showDivider
        ) {
            Picker("", selection: Binding(get: { module.intervalMinutes }, set: { module.setInterval($0) })) {
                ForEach(BreakReminderModule.intervals, id: \.self) { Text("\($0) menit").tag($0) }
            }
            .labelsHidden()
            .frame(width: 110)
            .accessibilityLabel("Interval istirahat")
        }
    }
}

private struct WorkLimitOptions: View {
    @ObservedObject var module = WorkLimitModule.shared
    let showDivider: Bool
    
    var body: some View {
        SettingsRow(
            title: "Mulai pukul",
            subtitle: "Dari jam ini sampai 05.00 pet mengantuk. Pengingatnya sekali per malam.",
            showDivider: showDivider
        ) {
            Picker("", selection: Binding(get: { module.limitHour }, set: { module.setLimitHour($0) })) {
                ForEach(WorkLimit.hours, id: \.self) { Text(String(format: "%02d.00", $0)).tag($0) }
            }
            .labelsHidden()
            .frame(width: 100)
            .accessibilityLabel("Jam batas kerja")
        }
    }
}

private struct TasbihOptions: View {
    @ObservedObject var module = TasbihModule.shared
    let showDivider: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            SettingsRow(
                title: "Hari ini: \(module.state.count) / \(module.target) · \(module.state.rounds) putaran",
                subtitle: module.shortcutWorks ? "Tambah dengan ⌥ ⇧ T dari mana saja, atau tombol di sini." : "Pintasan ⌥ ⇧ T tidak bisa dipakai (sudah dipakai app lain). Gunakan tombol di sini.",
                showDivider: true
            ) {
                HStack(spacing: 6) {
                    SettingsPillButton("−1", icon: "arrow.uturn.backward", tint: .gray) { module.undo() }
                    SettingsPillButton("+1", icon: "plus", tint: .purple) { module.tap() }
                    SettingsPillButton("Reset", icon: "arrow.counterclockwise", tint: .red) { module.reset() }
                }
            }
            SettingsRow(title: "Target", subtitle: "Pilih cepat atau atur sendiri (1 sampai 1000).", showDivider: showDivider) {
                HStack(spacing: 6) {
                    ForEach(TasbihModule.presets, id: \.self) { preset in
                        SettingsPillButton("\(preset)", icon: "target", tint: module.target == preset ? .purple : .gray) { module.setTarget(preset) }
                    }
                    Stepper("", value: Binding(get: { module.target }, set: { module.setTarget($0) }), in: 1...1000)
                        .labelsHidden()
                        .accessibilityLabel("Target dzikir kustom")
                }
            }
        }
    }
}


private struct BillsOptions: View {
    @ObservedObject var module = BillsModule.shared
    let showDivider: Bool
    @State private var name = ""
    @State private var day = 1
    @State private var amount = ""
    @State private var problem: String?
    
    var body: some View {
        VStack(spacing: 0) {
            SettingsRow(
                title: "Hanya pengingat",
                subtitle: "KeyNotch tidak membayar apa pun. Jangan masukkan nomor rekening atau kartu. Pengingat muncul 3 hari sebelum dan pada hari jatuh tempo pukul 09.00.",
                showDivider: true
            ) { EmptyView() }
            ForEach(module.bills, id: \.id) { bill in
                SettingsRow(
                    title: bill.name,
                    subtitle: "Tiap tanggal \(bill.dueDay)" + (bill.amount.map { " · \(BillEngine.formatAmount($0))" } ?? ""),
                    showDivider: true
                ) {
                    SettingsPillButton("Hapus", icon: "trash", tint: .red) { module.remove(id: bill.id) }
                }
            }
            SettingsRow(title: "Tambah tagihan", subtitle: problem ?? "Nama, tanggal jatuh tempo, dan jumlah (opsional).", showDivider: showDivider) {
                HStack(spacing: 6) {
                    TextField("Nama", text: $name).textFieldStyle(.roundedBorder).frame(width: 110)
                    Stepper("Tgl \(day)", value: $day, in: 1...31).frame(width: 90)
                    TextField("Rp", text: $amount).textFieldStyle(.roundedBorder).frame(width: 80)
                    SettingsPillButton("Tambah", icon: "plus", tint: .purple) { add() }
                }
            }
            if !module.bills.isEmpty {
                SettingsRow(title: "Hapus semua tagihan", subtitle: "Menghapus daftar dan catatan pengingat.", showDivider: showDivider) {
                    SettingsPillButton("Hapus semua", icon: "trash", tint: .red) { module.removeAll() }
                }
            }
        }
    }
    
    private func add() {
        let digits = amount.filter { $0.isNumber }
        if !amount.isEmpty && digits.isEmpty { problem = "Jumlah harus angka."; return }
        do {
            _ = try module.add(name: name, dueDay: day, amount: digits.isEmpty ? nil : Int(digits))
            name = ""; amount = ""; problem = nil
        } catch {
            switch error as? BillError {
            case .emptyName?: problem = "Nama tidak boleh kosong."
            case .nameTooLong?: problem = "Nama maksimal 40 karakter."
            case .looksLikeAccountNumber?: problem = "Nama mirip nomor rekening atau kartu. Hapus angkanya."
            case .invalidAmount?: problem = "Jumlah di luar batas."
            case .tooMany?: problem = "Maksimal 20 tagihan."
            default: problem = "Tagihan tidak bisa ditambahkan."
            }
        }
    }
}

private struct AdzanQuietOptions: View {
    @ObservedObject var module = AdzanQuietModule.shared
    @ObservedObject var daily = DailyInfoService.shared
    let showDivider: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            SettingsRow(title: "Status", subtitle: status, showDivider: true) {
                if module.quietUntil.map({ $0 > Date() }) ?? false {
                    SettingsPillButton("Akhiri", icon: "xmark", tint: .gray) { module.endQuiet() }
                }
            }
            SettingsRow(title: "Lama mode tenang", subtitle: "HUD panggilan dan indikator privasi tetap tampil.", showDivider: true) {
                Picker("", selection: Binding(get: { module.minutes }, set: { module.setMinutes($0) })) {
                    ForEach(AdzanQuiet.durations, id: \.self) { Text("\($0) menit").tag($0) }
                }
                .labelsHidden()
                .frame(width: 110)
                .accessibilityLabel("Lama mode tenang")
            }
            SettingsRow(title: "Jeda musik", subtitle: "Hanya bila sedang diputar dan tidak sedang meeting. Tidak dilanjutkan otomatis.", showDivider: true) {
                Toggle("", isOn: Binding(get: { module.pausesMusic }, set: { module.setPausesMusic($0) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .accessibilityLabel("Jeda musik saat adzan")
            }
            SettingsRow(title: "Uji sekarang", subtitle: module.lastReport.map { "Terakhir: \($0)." } ?? "Putar musik, lalu tekan tombol ini. HUD lain tidak ditahan saat uji.", showDivider: showDivider) {
                SettingsPillButton("Uji", icon: "play.circle", tint: .purple) { module.testNow() }
            }
        }
    }
    
    private var status: String {
        if !daily.showPrayerTimes { return "Nyalakan Jadwal Sholat agar fitur ini bekerja." }
        if let until = module.quietUntil, until > Date() { return "Mode tenang aktif sampai \(clock(until))." }
        if let at = module.nextFire, let name = module.nextName { return "Berikutnya: \(name) pukul \(clock(at))." }
        return "Menunggu jadwal sholat dimuat."
    }
    
    private func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH.mm"
        return f.string(from: date)
    }
}

private struct FastingOptions: View {
    @ObservedObject var module = FastingModule.shared
    @ObservedObject var daily = DailyInfoService.shared
    let showDivider: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            SettingsRow(title: "Hari ini · \(daily.city)", subtitle: today, showDivider: true) { EmptyView() }
            SettingsRow(title: "Berikutnya", subtitle: upcoming, showDivider: true) { EmptyView() }
            SettingsRow(title: "Tampilkan di notch ringkas",
                        subtitle: "Jam imsak atau buka berikutnya, menggantikan info harian di slot kanan. Tanpa hitung mundur.",
                        showDivider: showDivider) {
                Toggle("", isOn: Binding(get: { module.showsInCompact }, set: { module.setShowsInCompact($0) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .accessibilityLabel("Tampilkan imsak dan buka di notch ringkas")
            }
        }
    }
    
    private var today: String {
        guard daily.showPrayerTimes else { return "Nyalakan Jadwal Sholat agar fitur ini bekerja." }
        guard let buka = daily.prayers.first(where: { $0.id == "Maghrib" })?.timeString else {
            return "Menunggu jadwal sholat dimuat."
        }
        return "Imsak \(daily.imsakTime ?? "tidak tersedia") · Buka \(buka)"
    }
    
    /// The countdown is computed when the page is drawn; nothing ticks
    private var upcoming: String {
        guard let event = module.nextEvent, let at = module.nextAt else { return "Belum ada." }
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return "\(event.label) pukul \(f.string(from: at)), \(Fasting.remaining(at.timeIntervalSinceNow))."
    }
}
