import SwiftUI

extension SettingsSection {
    func matches(_ query: String) -> [String] {
        searchTitles.filter { $0.localizedCaseInsensitiveContains(query) || rawValue.localizedCaseInsensitiveContains(query) }
    }

    var searchTitles: [String] {
        switch self {
        case .general: return [
            "Buka KeyNotch saat login",
            "Item login macOS",
            "Tampilkan notch di layar",
            "Lebar notch terbuka",
            "Intip saat kursor mendekat",
            "Sembunyikan saat layar penuh",
            "Sembunyikan notch sementara",
            "Tab awal saat notch dibuka",
            "Caffeinate (Prevent Sleep)",
            "Bisukan mikrofon global",
            "Profil aktif",
            "Profil Kerja Meeting Presentasi",
            "Cadangan pengaturan",
            "Ekspor pengaturan",
            "Impor pengaturan",
        ] + IslandTab.allCases.filter { !$0.isOptional }.map { "Tampilkan tab \($0.rawValue)" }
        case .dailyInfo: return [
            "Kota (Custom / Bebas)",
            "Negara",
            "Metode Hisab / Perhitungan",
            "Tampilkan Jadwal Sholat di Header Notch",
            "Pengingat Masuk Waktu Sholat (HUD)",
            "Waktu Pengingat Sebelum Adzan",
            "Bunyi Notifikasi Pengingat",
            "Tampilkan Ringkas di Compact Notch",
            "Tampilkan Suhu Cuaca",
            "Satuan Suhu",
        ]
        case .notchHUD: return [
            "Tampilkan pet AI di notch ringkas",
            "Tampilkan hitung mundur timer",
            "Tampilkan kecepatan jaringan",
            "Tampilkan harga pasar",
            "Simbol pasar pilihan",
            "Keluaran audio utama",
            "Mikrofon utama",
            "HUD koneksi Bluetooth",
        ]
        case .characters: return [
            "Karakter saya", "Nama", "Tipe", "Warna utama", "Warna kulit", "Warna atasan",
            "Kacamata", "Jam tangan", "Tampil di desktop", "Tampil di notch", "Hapus karakter",
            CharacterSettingsSection.notchTitle, CharacterSettingsSection.walkTitle,
            CharacterSettingsSection.eatTitle, CharacterSettingsSection.headTitle,
            CharacterSettingsSection.activitiesTitle, CharacterSettingsSection.autoTitle,
        ]
        case .productivity: return [
            "Agenda",
            "Acara berikutnya di notch ringkas",
            "Durasi awal Pomodoro",
            "Bunyikan suara saat timer selesai",
            "Mode pengenalan teks",
            "Uji OCR layar",
            "Bersihkan format teks",
            "Antrean salin otomatis",
            "Data papan klip",
            "Pemilih warna layar",
        ]
        case .features: return FeatureCatalog.all.flatMap { [$0.title, $0.category] }
        case .whatsapp: return [
            "Notifikasi WhatsApp di notch",
            "Sembunyikan pratinjau pesan",
            "Pemantau basis data lokal",
            "Akses disk penuh",
        ]
        case .aiDev: return [
            "Hook dan status Claude",
            "Kuota Codex · 9router",
            "Kuota Claude langsung melalui Keychain",
            "Peringatan pemakaian 80%",
            "Peringatan pemakaian 95%",
            "Beri tahu saat kuota direset",
            "Port tambahan",
            "Server lokal aktif",
            "Durasi minimum perintah",
            "zsh Hook (~/.keynotch/keynotch-zsh-hook.zsh)",
        ]
        case .shortcuts: return [
            "Buka atau tutup KeyNotch",
            "OCR layar",
            "Tempel cuplikan berikutnya",
            "Bisukan mikrofon global",
            "Pemilih warna layar",
            "Pindah tab saat notch terbuka",
            "Geser dua jari saat notch terbuka",
            "Tutup Pengaturan",
        ]
        case .permissions: return [
            "Akses kalender",
            "Akses kamera",
            "Akses mikrofon",
            "Aksesibilitas",
            "Akses disk penuh",
            "Hapus data KeyNotch",
            "Versi",
            "Lokasi aplikasi",
            "Keluar dari aplikasi",
            "WhatsApp dan panggilan",
            "Kalender",
            "Pengingat Apple",
            "Papan klip dan rak berkas",
            "Kamera dan mikrofon",
            "Claude Code",
            "9router",
            "Internet",
        ]
        }
    }
}
