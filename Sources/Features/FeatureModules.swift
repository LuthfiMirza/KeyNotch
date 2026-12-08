import Foundation
import Combine

/// Static description used by the Settings page. Reading it never creates a module.
public struct FeatureInfo: Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let icon: String
    public let category: String
    public let defaultEnabled: Bool
}

public enum FeatureCatalog {
    public static let all: [FeatureInfo] = [
        FeatureInfo(id: "hydration", title: "Minum dan peregangan",
                    subtitle: "Penghitung harian satu klik untuk gelas air dan peregangan. Reset otomatis saat tanggal berganti; tidak memakai timer.",
                    icon: "drop.fill", category: "Kesehatan dan ritme kerja", defaultEnabled: false),
        FeatureInfo(id: "breaks", title: "Istirahat mata 20-20-20",
                    subtitle: "Satu pengingat \"lihat jauh 20 detik\" setiap interval waktu layar aktif. Berhenti saat layar terkunci, meeting, atau layar penuh. Satu timer sekali-bunyi selama menyala.",
                    icon: "eye.fill", category: "Kesehatan dan ritme kerja", defaultEnabled: false),
        FeatureInfo(id: "worklimit", title: "Batas jam kerja",
                    subtitle: "Sekali per malam pada jam yang dipilih: satu HUD \"simpan pekerjaan\", dan pet mengantuk sampai pukul 05.00. Satu timer sekali-bunyi; dihitung ulang saat Mac bangun atau zona waktu berubah.",
                    icon: "moon.zzz.fill", category: "Kesehatan dan ritme kerja", defaultEnabled: false),
        FeatureInfo(id: "tasbih", title: "Penghitung dzikir",
                    subtitle: "Tekan ⌥ ⇧ T untuk menambah satu hitungan dari aplikasi mana pun, dengan HUD singkat. Target 33, 99, atau kustom. Reset otomatis saat tanggal berganti; tanpa timer.",
                    icon: "circle.grid.3x3.fill", category: "Ibadah", defaultEnabled: false),
        FeatureInfo(id: "adzanquiet", title: "Mode tenang saat adzan",
                    subtitle: "Pada waktu sholat: menjeda musik yang sedang diputar dan menahan HUD pesan dan notifikasi beberapa menit. Musik tidak dilanjutkan otomatis. Butuh Jadwal Sholat menyala. Satu timer sekali-bunyi.",
                    icon: "moon.stars.fill", category: "Ibadah", defaultEnabled: false),
        FeatureInfo(id: "fasting", title: "Imsak dan buka puasa",
                    subtitle: "Untuk Ramadan atau puasa sunnah: HUD saat imsak dan saat buka (Maghrib), dan jamnya di notch ringkas. Butuh Jadwal Sholat menyala. Satu timer sekali-bunyi.",
                    icon: "sunset.fill", category: "Ibadah", defaultEnabled: false),
        FeatureInfo(id: WidgetsModule.id, title: "Widget",
                    subtitle: "Dua kartu pilihan di island untuk cuaca, agenda, sholat, air minum, jam dunia, atau fase bulan.",
                    icon: "square.grid.2x2", category: "Produktivitas", defaultEnabled: false),
        FeatureInfo(id: TasksModule.id, title: "Tugas",
                    subtitle: "Tab untuk melihat dan menyelesaikan tugas hari ini. Nyalakan juga Pengingat Apple.",
                    icon: "checkmark.circle", category: "Produktivitas", defaultEnabled: false),
        FeatureInfo(id: AppleRemindersModule.id, title: "Pengingat Apple",
                    subtitle: "Lihat pengingat hari ini dan yang terlambat, tandai selesai, atau tambah ke daftar Pengingat macOS.",
                    icon: "checklist", category: "Produktivitas", defaultEnabled: false),
        FeatureInfo(id: "bills", title: "Pengingat tagihan bulanan",
                    subtitle: "Isi manual nama dan tanggal jatuh tempo (nominal opsional). HUD 3 hari sebelumnya dan pada hari H pukul 09.00, hanya nama tagihan. Hanya pengingat: tidak membayar dan tidak menyimpan nomor rekening atau kartu.",
                    icon: "creditcard.fill", category: "Keuangan", defaultEnabled: false)
    ]
    public static var categories: [String] {
        var seen: [String] = []
        for item in all where !seen.contains(item.category) { seen.append(item.category) }
        return seen
    }
}

/// Keeps which modules are on and owns the instances of the enabled ones only.
public final class ModuleRegistry: ObservableObject {
    public static let shared = ModuleRegistry(defaults: .standard, catalog: FeatureCatalog.all, factories: [
        "hydration": { HydrationModule.shared },
        "breaks": { BreakReminderModule.shared },
        "worklimit": { WorkLimitModule.shared },
        "tasbih": { TasbihModule.shared },
        "bills": { BillsModule.shared },
        "adzanquiet": { AdzanQuietModule.shared },
        "fasting": { FastingModule.shared },
        AppleRemindersModule.id: { AppleRemindersModule() },
        WidgetsModule.id: { WidgetsModule() },
        TasksModule.id: { TasksModule() }
    ])
    
    @Published public private(set) var enabledIDs: Set<String> = []
    
    private let defaults: UserDefaults
    private let catalog: [FeatureInfo]
    private let factories: [String: () -> FeatureModule]
    private var running: [String: FeatureModule] = [:]
    
    init(defaults: UserDefaults, catalog: [FeatureInfo], factories: [String: () -> FeatureModule]) {
        self.defaults = defaults
        self.catalog = catalog
        self.factories = factories
        enabledIDs = Set(catalog.filter { isStored($0) }.map { $0.id })
    }
    
    private func key(_ id: String) -> String { "keynotch_module_\(id)" }
    
    private func isStored(_ info: FeatureInfo) -> Bool {
        (defaults.object(forKey: key(info.id)) as? Bool) ?? info.defaultEnabled
    }
    
    public func isEnabled(_ id: String) -> Bool { enabledIDs.contains(id) }
    
    /// Call once at launch: only enabled modules are created.
    public func startEnabled() {
        for info in catalog where enabledIDs.contains(info.id) { startModule(info.id) }
    }
    
    public func setEnabled(_ id: String, _ on: Bool) {
        guard catalog.contains(where: { $0.id == id }) else { return }
        defaults.set(on, forKey: key(id))
        if on { enabledIDs.insert(id); startModule(id) } else { enabledIDs.remove(id); stopModule(id) }
    }
    
    private func startModule(_ id: String) {
        guard running[id] == nil, let make = factories[id] else { return }
        let module = make()
        running[id] = module
        module.start()
    }
    
    private func stopModule(_ id: String) {
        running[id]?.stop()
        running[id] = nil
    }
    
    /// The live module, or nil while it is off
    public func module(_ id: String) -> FeatureModule? { running[id] }
}
