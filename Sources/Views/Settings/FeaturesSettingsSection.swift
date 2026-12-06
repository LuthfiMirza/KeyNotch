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
