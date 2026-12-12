# Spesifikasi W9: samakan website dengan app terbaru

Sejak mockup W8 dibuat, `main` maju banyak: antarmuka app jadi berbahasa Indonesia, ada tab opsional Widget dan Tugas, Catatan didesain ulang (agenda), ada pemilih layar untuk notch, dan ada modul ibadah/kesehatan opsional. Website harus mengikuti. Tidak ada endpoint jaringan baru (sudah dicek: host yang dipakai app tetap sama).

Acuan kebenaran: kode di `Sources/` pada `main`. Jika ada screenshot baru di `/Users/mac/KeyNotch/docs/private-ref/`, utamakan itu daripada tebakan dari kode. **Jangan di-commit.**

## Git
- Pindah ke `main` dan tarik dulu (checkout sedang di branch lama). Buat `website/w9-sync` dari `main`.
- Commit kecil `*(website): ...`, push tiap commit, jangan merge sendiri.
- Jika `main` mengubah antarmuka lagi sebelum selesai, gabungkan `main` ke branch lalu cek ulang bagian yang tersentuh.

## 1. Bahasa antarmuka app
App belum punya pilihan bahasa dan hampir semua teksnya Indonesia.
- Mockup di website (EN dan ID) meniru app apa adanya: teks Indonesia.
- Halaman EN diberi keterangan jelas: antarmuka app saat ini berbahasa Indonesia. Taruh di halaman Download (persyaratan), FAQ Help, dan keterangan galeri tab. Jangan menjanjikan versi bahasa Inggris.
- Halaman ID tidak perlu keterangan itu.

## 2. Galeri tab
- Nama tab mengikuti app (`IslandTab.title`): Kontrol, Musik, Catatan, Perangkat, Shelf, AI.
- Tambah dua tab opsional, Widget dan Tugas, dengan lencana "Opsional". Keduanya mati secara default dan dinyalakan di Pengaturan (lihat `FeatureCatalog`). Ubah judul galeri dan teks aria sesuai (jangan lagi "Six tabs").
- Isi tiap tab dari file ini, jangan dari ingatan:

| Tab | Sumber |
|---|---|
| Kontrol | `Sources/Views/Tabs/ControlsMediaTabView.swift` |
| Musik | `MusicTabView.swift` (tombol "Lirik") |
| Catatan | `NotesTimerTabView.swift`, `AgendaTabView.swift`, `QuickEventForm.swift` |
| Perangkat | `DevicesTabView.swift` |
| Shelf | `ShelfClipboardTabView.swift` (File, Papan klip, Antrean, Port) |
| AI | `AIUsageTabView.swift` (jangan tampilkan peringatan Keychain) |
| Widget (opsional) | `WidgetsTabView.swift` |
| Tugas (opsional) | `TasksTabView.swift`, `AppleRemindersTabView.swift` |

- Data contoh tetap fiktif (tanpa nama perangkat, alamat Bluetooth, atau agenda pribadi). Label "contoh" tetap ada.

## 3. Notch tertutup, header, dan HUD
Bandingkan ulang dengan perubahan di `CompactLayout.swift`, `CompactNotchContent.swift`, `CompactNotchView.swift`, `NotchRootView.swift`, `HUDToastView.swift`: slot agenda di notch ringkas, label meeting, jam imsak/buka, nama tab di header. Perbarui keadaan awal hero dan chapter yang terpengaruh. Id chapter dan urutannya tidak boleh berubah (dicek `check-layout.mjs`).

## 4. Klaim dan halaman
Setiap klaim baru harus punya baris kode pendukungnya.
- **Fitur (Bento, Download, What's New)**: tambah modul opsional yang nyata dan berstatus mati-secara-default: minum dan peregangan, istirahat mata 20-20-20, batas jam kerja, penghitung dzikir (⌥⇧T), mode tenang saat adzan, imsak dan buka puasa, Widget, Tugas dengan Pengingat Apple, agenda dan pembuatan acara cepat. Ringkas, jangan membuat bagian baru yang panjang.
- **Izin (Privacy dan Help)**: build.sh meminta izin Kamera, Bluetooth, Kalender, dan Pengingat. Jelaskan untuk apa tiap izin, dan bahwa data kalender/pengingat dibaca lokal. Verifikasi dulu bahwa tidak ada yang dikirim ke jaringan (cari pemakaian EventKit di `Sources/`). Daftar izin harus persis sama dengan Info.plist di `build.sh`.
- **Layar (Help dan Download)**: klaim penempatan di layar eksternal lama diganti dengan pilihan di Pengaturan "Tampilkan notch di layar" (`NotchDisplayRow.swift`): otomatis, layar menu bar, mengikuti kursor, atau layar tertentu. Jelaskan apa adanya.
- **Mode tenang saat adzan**: tulis yang sebenarnya (menjeda musik yang sedang diputar dan menahan HUD pesan; musik tidak dilanjutkan otomatis; butuh Jadwal Sholat menyala).
- Periksa `website/src/content/changelog` dan teks "sekitar 3 MB" atau ukuran app: ukuran binary sekarang sekitar 3,8 MB; jangan menyebut angka yang tidak diukur.
- Paritas kunci `en.ts` dan `id.ts` tetap lulus.

## Batas
- Anggaran tetap: JS Home ≤ 80 KB gzip, LCP < 2 s, CLS < 0,05. Reduced motion, tanpa JS, dan layar pendek tetap punya fallback.
- Karakter hanya di header dan bagian download, seperti sebelumnya.
- Jangan mengubah kode app. Jika ada klaim yang ternyata tidak didukung kode, hapus klaimnya dan laporkan.

## Selesai bila
- [ ] `npm run build` dan `npm run check` lulus.
- [ ] Tiap tab dibandingkan berdampingan dengan kode (dan screenshot bila ada), desktop 1440 dan mobile 390, EN dan ID.
- [ ] Laporan memuat daftar klaim baru dan baris kode pendukungnya, serta hal yang sengaja tidak diikuti.
