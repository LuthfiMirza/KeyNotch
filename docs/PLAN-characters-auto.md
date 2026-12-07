# Plan: aktivitas karakter otomatis (lanjutan, untuk Codex)

Baca `AGENTS.md`, dokumen ini, lalu bagian 7-9 dan 14 `docs/PLAN-characters.md`. Jika keduanya beda, **dokumen ini yang berlaku**.

## 0. Tujuan

Aktivitas yang sekarang hanya bisa diklik manual harus **muncul sendiri** mengikuti kejadian di Mac, bisa dipilih di Settings, tanpa mengganggu dan tanpa menaikkan CPU saat diam.

## 1. Keadaan sekarang

| Ada | Lokasi |
|---|---|
| Roster 1-4 karakter, `notchPair`, migrasi | `Sources/Characters/CharacterModel.swift` |
| Sprite notch 28×44 (Scale2x), frame jalan, kepala maskot | `Sources/Characters/SpriteArt.swift` |
| 12 aktivitas (`enum Activity`, `ActivityScene`, 44×40, 48 frame) | `Sources/Characters/ActivityScene.swift` |
| Adegan "makan dengan matcha" (hijab) dan `EatingScenePanel` yang juga menampilkan aktivitas | `Sources/Characters/EatingScene.swift` |
| Jalan di menu bar (`keynotch_char_desktop`, kepala `keynotch_char_walk_mascot`) | `Sources/Characters/CharacterWalkController.swift` |
| Halaman Karakter dengan galeri aktivitas | `Sources/Views/Settings/CharacterSettingsSection.swift` |

Galeri dan pilihan kepala jalan mungkin masih **belum di-commit**. Cek `git status` dulu; jika ada, commit sebagai satu commit tersendiri sebelum mulai (tanpa push).

Belum ada: pemicu otomatis, centang per aktivitas, posisi selain menu bar, klik/seret.

## 2. Aturan

- `AGENTS.md` berlaku: tanpa xcodeproj, macOS 12+, CPU idle ~0%, tidak menghalangi klik.
- Fitur otomatis **default mati**. Saat mati: tidak ada subscription, timer, atau panel.
- Animasi hanya Core Animation. Satu timer sekali-bunyi, tanpa timer berulang.
- Tanpa garis tepi pada sprite (ditolak pengguna).
- Panel selalu `ignoresMouseEvents = true`. Tanpa izin sistem baru, tanpa jaringan baru.
- Pet Claude/Codex, notch ringkas, dan tes `Tests/CompactLayoutTests.swift` tidak boleh rusak.
- Teks UI Bahasa Indonesia.
- Jangan ubah data roster pengguna.

## 3. Perbaiki dulu (Tahap A)

1. **Panel adegan tidak mengenal aturan sembunyi.** `EatingScenePanel` tetap tampil saat layar penuh, meeting, kamera aktif, atau layar terkunci. Pindahkan `shouldHide` dari `CharacterWalkController` ke satu tipe bersama (`CharacterVisibility`) yang dipakai keduanya, termasuk observernya.
2. Ganti nama `EatingScenePanel` menjadi `ScenePanel`, pindahkan ke `ScenePanel.swift`.
3. **Jalan melompat ke awal** setiap kali `refresh()` (HUD muncul, dsb.). Sembunyikan dengan `orderOut` dan tampilkan lagi; bangun ulang hanya jika roster, kepala, atau layar berubah.
4. Observasi `NSWorkspace.accessibilityDisplayOptionsDidChangeNotification`.
5. **Galeri membangun ulang 12×48 gambar** di setiap huruf saat nama diketik (`ActivityPreview` membandingkan seluruh profil). Bandingkan hanya field tampilan (`kind`, `primary`, `skin`, `top`, `glasses`, `watch`). Perlakuan sama untuk `EatingPreview`.

Selesai bila: build hijau, tes layout lulus, adegan hilang saat layar penuh, posisi jalan tidak melompat sesudah HUD volume.

## 4. Mesin aktivitas (Tahap B)

`Sources/Characters/ActivityEngine.swift`, murni (Foundation saja).

```swift
struct ActivityInputs: Equatable {
    var agent: AgentActivity
    var celebrating: Bool
    var timerFinishedAt: Date?
    var battery: Int
    var onAC: Bool
    var musicPlaying: Bool
    var rainCode: Int?          // nil jika cuaca mati atau datanya > 3 jam
}

struct ActivityDecision: Equatable {
    var activity: Activity
    var duration: TimeInterval? // nil = selama kondisinya berlaku
}

static func resolve(_ i: ActivityInputs, now: Date, calendar: Calendar,
                    disabled: Set<String>, count: Int) -> ActivityDecision?
```

`nil` berarti tidak ada yang ditampilkan.

| Prioritas | Aktivitas | Syarat | Lama tampil |
|---|---|---|---|
| 1 | `call` | `agent == .permission` | selama menunggu |
| 2 | `celebrate` | `agent == .done`, atau `celebrating` | 8 dtk |
| 3 | `lowBattery` | `battery < 20 && !onAC` | 15 dtk |
| 4 | `typing` | `agent == .working` | 20 dtk |
| 5 | `coffee` | timer selesai ≤ 5 menit lalu | 30 dtk |
| 6 | `dance` | `musicPlaying` | 20 dtk |
| 7 | `umbrella` | `rainCode` di 51-67, 80-82, 95-99 | 15 dtk |
| 8 | `eat` | jam 12:00-12:59 | 30 dtk |
| 9 | `holdHands` | jam 16:00-17:59, `count >= 2` | 20 dtk |
| 10 | `sleep` | jam 22:00-05:59 | 20 dtk |

- `walk` dan `highFive` tidak punya pemicu; tetap manual. Kecuali: `highFive` menggantikan `celebrate` jika `celebrate` dimatikan dan `count >= 2`.
- Aktivitas yang dimatikan dilewati; lanjut ke prioritas berikutnya.
- `PomodoroService`: tambah `@Published private(set) var lastFinishedAt: Date?`, diisi di `handleCompleted()`.

**Aturan anti-ganggu** (juga murni dan dites):

- Adegan muncul saat kondisinya **baru** berlaku, bukan terus-menerus.
- Aktivitas berlama-tetap tidak diulang untuk kondisi yang sama: jeda minimal 10 menit per aktivitas (`typing`, `dance`), sekali per hari untuk `eat`, `holdHands`, `sleep`, `umbrella`, sekali per kejadian untuk `lowBattery` (reset saat dicolok).
- Prioritas lebih tinggi boleh menyela; yang lebih rendah tidak.
- `call` tidak dibatasi jeda.

## 5. Director dan Settings (Tahap C)

`ActivityDirector.swift`:

- Berlangganan `AgentStatusService.$claude`, `AIUsageService.$claudeCelebrating`/`$codexCelebrating`, `PomodoroService.$lastFinishedAt`, `BatteryService.$batteryPercentage`/`$isConnectedToAC`, `MediaRemoteService.$isPlaying`, `DailyInfoService.$weather`/`$showWeather`. Pakai `removeDuplicates()` dan `receive(on: DispatchQueue.main)` karena `@Published` mengirim sebelum nilai berubah.
- Satu timer sekali-bunyi untuk batas jam berikutnya (12:00, 16:00, 22:00) dan akhir adegan. Hitung ulang saat Mac bangun dan zona waktu berubah (pola `WorkLimitModule`).
- Menampilkan lewat `ScenePanel` di bawah notch, skala 2 (88×80 pt), dua pemain dari `notchPair` (cadangan: dua karakter pertama).
- Tampilan manual dari galeri menang atas otomatis sampai selesai, kecuali `call`.
- `eat`: jika salah satu pemain bertipe `hijab` dan hanya ada satu pemain, pakai `EatingScene`; selain itu `Activity.eat`.
- Disambungkan di `AppDelegate` seperti `CharacterWalkController.start()`.

Settings > Karakter, kartu "Aktivitas":

- Toggle **"Aktivitas otomatis"** (`keynotch_char_auto`, default mati) dengan keterangan bahwa adegan muncul singkat di bawah notch.
- Tiap kartu galeri diberi centang kecil (aktif untuk otomatis) dan teks pemicunya, misalnya "Claude bekerja". Klik kartu tetap = coba sekarang. `walk` tanpa centang.
- Simpan yang dimatikan di `keynotch_char_disabled_activities` ([String]).
- Daftarkan judul baru di `SettingsSearch.swift`.
- Cadangan pengaturan: tambahkan `keynotch_char_walk_mascot` ke `SettingsTransfer` dan `SettingsTransferBridge`. `keynotch_char_auto` **jangan** diekspor (opt-in).

Tambahkan `DistributedNotificationCenter` `com.keynotch.character.<activityId>` untuk uji manual.

## 6. Tahap D (hanya bila diminta lagi)

Posisi `perch`/`dock`/`free`, seret, klik kanan, ukuran, jam tenang yang bisa diatur, sprite 20×32: lihat `docs/PLAN-characters.md` bagian 8.

## 7. Pengujian

Tes murni mengikuti pola `Tests/CompactLayoutTests.swift` (`@main`). Tulis `Tests/ActivityEngineTests.swift`:

```bash
swiftc -o /tmp/kn-activity-tests Sources/Services/AgentStatusModel.swift Sources/Characters/ActivityEngine.swift Tests/ActivityEngineTests.swift && /tmp/kn-activity-tests
```

`enum Activity` sekarang ada di `ActivityScene.swift` yang memakai Cocoa; pindahkan enum itu ke `ActivityEngine.swift`.

Kasus minimal: tiap pemicu, urutan prioritas, aktivitas dimatikan, `count == 1`, batas jam (11:59/12:00/12:59/13:00, lewat tengah malam), jeda 10 menit, sekali per hari, reset `lowBattery`, `call` menyela.

Verifikasi di app, tulis apa adanya mana yang tidak sempat diuji:

- [ ] Otomatis mati: tidak ada panel atau timer baru; CPU sama dengan sebelumnya.
- [ ] Jalankan Claude Code: `typing` muncul, lalu `celebrate` saat selesai.
- [ ] Putar musik: `dance` sekali, tidak berulang tiap ganti lagu.
- [ ] Layar penuh, profil Presentasi, kamera aktif: tidak ada adegan.
- [ ] Klik tab browser di bawah adegan tetap sampai ke browser.
- [ ] Galeri: periksa tiap aktivitas untuk tipe `longHair` dan `cat` (belum pernah diperiksa mata).
- [ ] CPU `ps -o %cpu= -p "$(pgrep -x KeyNotch)"` saat diam ≈ 0,0.

## 8. Cara kerja

Satu tahap = minimal satu commit, build hijau (`./build.sh --no-install`), tanpa push. Sesudah Tahap C, tambahkan bagian "Hasil" di akhir dokumen ini lalu berhenti untuk direview.

## 9. Keputusan yang bisa diubah pengguna

- Adegan hanya muncul singkat, tidak menetap, supaya tab browser tidak tertutup lama.
- `call` menetap sampai izin dijawab.
- Jam makan, sore, dan malam masih tetap (belum bisa diatur).

## 10. Hasil

Pemeriksaan awal cocok dengan bagian 1. Galeri dan pilihan kepala jalan sudah tersimpan di `d8446a8` sebelum Tahap A dimulai. Panel manual masih memakai durasi 30 detik dan belum mengikuti aturan sembunyi.

| Tahap | Commit | Verifikasi |
|---|---|---|
| A | `8a3513a` | Build dan delapan tes layout lulus. Tes AppKit dengan status simulasi memastikan panel sembunyi saat fullscreen, Presentasi, atau kamera aktif. Walker memakai layer yang sama dan melanjutkan posisi animasi setelah HUD. Preview galeri dan makan kini memakai enam atribut tampilan untuk memutuskan kapan harus merender ulang. |
| B | `b78074a` | Build, tes layout, dan `ActivityEngineTests` lulus. Tes mencakup pemicu, prioritas, pengganti selebrasi, aktivitas yang dimatikan, jumlah pemain, batas jam dan tengah malam, cooldown, reset baterai saat terhubung ke listrik, serta `call` yang menyela. Riwayat cooldown disimpan selama proses aplikasi berjalan. |
| C | `42d28f2` | Build, tes layout, tes engine, dan verifikasi tanda tangan bundle lulus. Tes integrasi memakai director dan panel produksi dengan layanan simulasi. Tes memeriksa mode mati tanpa observer pemicu, panel, atau timer otomatis, transisi typing ke celebrate, prioritas manual dan `call`, dance yang bertahan saat judul lagu berubah, penolakan data cuaca kedaluwarsa, pengaturan aktivitas, dan penghentian adegan saat kondisi sembunyi aktif. |

- Mode otomatis default mati. Pengamat toggle dan IPC manual tetap tersedia. Galeri manual tetap bermain 30 detik. Ketika otomatis aktif, satu timer sekali-bunyi menangani tenggat adegan dan batas kondisi. Cadangan memuat pilihan kepala jalan dan melewatkan pengaturan opt-in otomatis.
- Uji klik sintetis pada panel adegan berhasil. WindowServer meneruskan klik ke jendela uji AppKit di bawahnya. Tab browser sungguhan belum diuji.
- Untuk galeri `longHair` dan `cat`, 48 frame per adegan berhasil dirender. Satu frame per aktivitas diperiksa secara visual untuk pasangan dan aktivitas yang mendukung satu pemain. Gerakan tiap frame belum diperiksa secara visual.
- Belum diuji langsung pada aplikasi penuh dengan data pengguna. Ini mencakup transisi dari Claude Code dan pemutar musik asli, penyelesaian Pomodoro, perubahan daya dan cuaca nyata, waktu lokal saat Mac baru bangun atau zona waktu berubah, lock screen, Reduce Motion, navigasi serta pencarian Settings, dan round-trip cadangan melalui UI. Status fullscreen, kamera, dan Presentasi diuji lewat simulasi pada panel AppKit.
- CPU idle build baru dan runtime macOS 12 belum diukur. Ketiga build memakai `./build.sh --no-install` pada macOS 26.6.2. Bundle Tahap C mencatat deployment target x86_64 macOS 12.0. Peringatan lama `allowedFileTypes` masih muncul.

## 11. Perbaikan sesudah review

- Pemicu yang tertahan adegan lebih penting atau pratinjau manual tidak lagi hangus. Ia diputar sesudahnya selama kondisinya masih berlaku.
- Karakter jalan sembunyi selama adegan tampil, lalu lanjut dari posisi yang sama.
- Pratinjau manual yang terhalang menampilkan alasannya.
