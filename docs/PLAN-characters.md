# Plan: karakter yang bisa dikustom, beraktivitas, dan tampil di desktop

Dokumen serah terima untuk Codex. Berdiri sendiri: baca ini dan `AGENTS.md`, tidak perlu riwayat obrolan.

## 0. Ringkasan

Pengguna ingin karakter pixel dirinya dan pasangannya:

1. bisa dikustom dan **ditambah** dari Settings,
2. punya **aktivitas** beranimasi (jalan, ngopi, ngetik, tidur, dan lain-lain) yang mengikuti kejadian di Mac,
3. tampil **di luar notch**, dengan **posisi yang bisa dipindah** (menu bar, duduk di bawah notch, di atas Dock, bebas).

Mockup untuk ketiganya sudah dilihat dan disetujui pengguna. Spesifikasi gambarnya ada di Lampiran A.

## 1. Keadaan sekarang

Sudah di-commit (`321be3a`, `ece1593`):

| Hal | Lokasi |
|---|---|
| Pet `.claude`, `.codex`, `.couple`; mood `idle/working/permission/happy/tired/sleeping` | `Sources/Views/Components/PetView.swift` |
| `CoupleStyle` (hijab, girlSkin, top, glasses, hair, boySkin, shirt, watch) | file yang sama |
| `coupleStyle` (JSON, key `keynotch_couple_style`) dan `useCouplePet` (key `keynotch_couple_pet`, default **mati**) | `Sources/State/IslandState.swift` |
| Sprite pasangan 12×20 di notch ringkas, slot kiri 64 pt | `Sources/Views/CompactNotchView.swift` |
| Toggle "Gunakan karakter pasangan untuk Claude" (bagian Notch & HUD); `CoupleSwatchRow` ada tetapi **tidak dipakai** | `Sources/Views/Settings/SettingsView.swift` |
| Pemetaan mood | `Sources/Views/Components/PetMoods.swift` |

**Kartu pilihan warna karakter tidak ada di Settings saat ini** (`state.coupleStyle` tidak pernah muncul di riwayat `SettingsView.swift`), jadi pengguna belum bisa mengganti warna dari UI.

Cacat yang diketahui pada sprite 12×20: karakter perempuan tidak punya mata (baris 4 `..HGGFFGGH..` hanya kacamata), dan sepatu putih hilang di latar terang. Belum ada bukti tampilan sudah dicek di notch fisik.

## 2. Aturan wajib

Dari `AGENTS.md`:

- Tanpa `.xcodeproj`. Semua file `.swift` di `Sources/` (folder baru otomatis ikut karena `build.sh` memakai `find`).
- Target macOS 12.0+. Tanpa API SwiftUI 14/15 tanpa `@available`.
- CPU idle ~0,0%.
- Jendela tidak boleh menghalangi klik ke aplikasi di bawahnya.

Tambahan untuk fitur ini:

- **Default mati.** Tidak ada panel, timer, observer, atau subscription saat fitur desktop mati (ikuti disiplin `FeatureModule` di `Sources/Features/FeatureModules.swift`).
- Animasi memakai Core Animation. **Dilarang** timer per frame atau `CVDisplayLink`.
- Tidak meminta izin baru (tanpa Accessibility, tanpa Screen Recording).
- Tanpa jaringan dan tanpa dependensi baru.
- Pet `.claude` dan `.codex` yang ada tidak berubah perilakunya.
- Teks UI berbahasa Indonesia, mengikuti Settings yang sekarang.
- Sprite memakai ciri orang asli. Jangan memasukkan foto ke repo, dan jangan menyalakan fitur secara default.

## 3. Keputusan desain

| Topik | Keputusan |
|---|---|
| Jumlah karakter | 1 sampai 4 |
| Di notch ringkas | maksimal 2 (dipilih pengguna), tetap sprite kecil 12×20 |
| Di desktop dan preview Settings | sprite detail 20×32 |
| Tipe dasar | `hijab`, `shortHair`, `longHair`, `cat` |
| Posisi desktop | `menuBar`, `perch` (default), `dock`, `free` |
| Penempatan layar | layar yang sama dengan notch (`NSScreen.main`, seperti `NotchWindowController`). Pemilih layar masuk backlog |
| Sumber aktivitas | otomatis dari kejadian, atau manual (klik kanan, tombol "Coba") |
| Bentuk custom / import PNG / pixel editor | backlog, bukan bagian plan ini |

## 4. Struktur file

```
Sources/Characters/
  CharacterModel.swift          murni: profil, roster, palet, migrasi
  SpriteArt.swift               murni: definisi bagian sprite dan komposisi piksel
  SpriteRenderer.swift          piksel -> CGImage, dengan cache
  ActivityEngine.swift          murni: aktivitas, prioritas, resolve()
  ActivityDirector.swift        sambungan ke service (Combine) + satu timer sekali-bunyi
  PlacementGeometry.swift       murni: rect panel, lintasan, snap
  CharacterStageView.swift      NSView + CALayer per karakter
  CharacterPanelController.swift siklus hidup panel, hit-testing, drag, menu
Sources/Views/Settings/
  CharacterSettingsSection.swift
```

File "murni" hanya meng-import Foundation (CoreGraphics boleh untuk geometri) supaya bisa dites tanpa app.

## 5. Model data

```swift
enum CharacterKind: String, Codable, CaseIterable { case hijab, shortHair, longHair, cat }

struct CharacterProfile: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String            // maks 12 karakter
    var kind: CharacterKind
    var primary: Int            // hijab / rambut / bulu
    var skin: Int
    var top: Int
    var glasses: Bool
    var watch: Bool
    var onDesktop: Bool
}

struct CharacterRoster: Codable, Equatable {
    var version: Int            // 1
    var characters: [CharacterProfile]
    var notchPair: [UUID]       // 0...2
}
```

- Simpan sebagai JSON di UserDefaults key `keynotch_characters`.
- `init(from:)` manual dengan `decodeIfPresent` supaya field baru tidak merusak data lama.
- Indeks palet di-clamp saat dipakai.
- Data rusak: pakai default di memori, **jangan menimpa** key sampai pengguna mengubah sesuatu.
- Aturan: minimal 1 karakter, maksimal 4. Menghapus karakter juga membersihkannya dari `notchPair`.

**Migrasi** (sekali, hanya jika `keynotch_characters` belum ada): dari `keynotch_couple_style` buat dua profil.

- "Dia": `hijab`, primary = `hijab`, skin = `girlSkin`, top = `top`, glasses = `glasses`, watch = false.
- "Aku": `shortHair`, primary = `hair`, skin = `boySkin`, top = `shirt`, glasses = false, watch = `watch`.

Palet atasan lama berbeda antara dua karakter (`tops` berpasangan warna, `shirts` satu warna). Gabungkan jadi satu daftar `[(base, accent)]`: indeks 0-3 = `tops` lama, 4-8 = `shirts` lama (accent = base). Jadi saat migrasi, indeks "Aku" = `shirt + 4`. Key lama dibiarkan agar bisa rollback.

Preferensi desktop (key terpisah):

| Key | Nilai | Default |
|---|---|---|
| `keynotch_char_desktop` | Bool | false |
| `keynotch_char_placement` | `menuBar`/`perch`/`dock`/`free` | `perch` |
| `keynotch_char_size` | 0/1/2 (S/M/L) | 1 |
| `keynotch_char_activeness` | 0/1/2 (Kalem/Sedang/Aktif) | 0 |
| `keynotch_char_quiet` | Bool | true |
| `keynotch_char_quiet_from`, `_to` | jam 0-23 | 22, 6 |
| `keynotch_char_hide_fullscreen` | Bool | true |
| `keynotch_char_disabled_activities` | [String] | [] |
| `keynotch_char_free_positions` | [UUID: [x, y]] pecahan 0-1 dari layar | {} |

`useCouplePet` tetap dipakai sebagai "tampilkan karakter di notch ringkas" (key tidak diganti).

## 6. Sprite dan animasi

### 6.1 Komposisi

Sprite disusun dari lapisan: `kaki`, `badan`, `lengan kiri`, `lengan kanan`, `kepala`, `wajah`, `aksesori`, `properti`, `efek`. Satu aktivitas hanya memilih pose tiap lapisan per frame, sehingga **tipe karakter baru otomatis mendapat semua aktivitas**.

```swift
struct Pose { var legs: Legs; var left: Arm; var right: Arm; var eyes: Eyes }
enum Legs { case stand, walk(Int), sit }
enum Arm  { case down, up, hold, out }
enum Eyes { case open, closed, happy, sad }
struct Frame { var pose: Pose; var prop: Prop?; var effect: Effect?; var dx: Int; var dy: Int }
```

`SpriteArt.compose(profile, frame) -> PixelBuffer` (kanvas 28×40: sprite 20×32 plus ruang efek).

### 6.2 Render

- `SpriteRenderer` mengubah `PixelBuffer` jadi `CGImage` sekali, lalu cache dengan kunci (hash tampilan profil, aktivitas, indeks frame).
- Beri garis tepi 1 piksel (`#4A3F45`): gambar siluet digeser 4 arah di belakang sprite. Ini yang membuat karakter terlihat di wallpaper terang.
- Layer: `magnificationFilter = .nearest`, `contentsScale` mengikuti layar.
- Animasi frame: `CAKeyframeAnimation(keyPath: "contents")`, `calculationMode = .discrete`.
- Gerak jalan: `CABasicAnimation` pada `position.x`. Balik arah = layer dicerminkan (`transform.scale.x = -1`).
- Cache dibuang saat profil berubah.

### 6.3 Sprite kecil 12×20 (notch)

Pindahkan baris string dari `PetView.swift` ke `SpriteArt.swift`. Perbaiki mata perempuan: baris 4 menjadi `..HGkFFkGH..` dengan `k` = mata. Tambahkan varian 12×20 untuk `longHair` dan `cat`. Perilaku animasi notch tetap: mood tenang diam saat `lively == false`.

`PetView(kind: .couple, ...)` berubah menerima 1-2 `CharacterProfile` dari `notchPair`. Lebar frame dan slot menyesuaikan jumlah (1 karakter: 14×22 dan slot 48; 2 karakter: 29×22 dan slot 64).

## 7. Aktivitas

### 7.1 Daftar

| id | Nama UI | Gambar | Pemicu | Peserta |
|---|---|---|---|---|
| `call` | Manggil kamu | lompat, lambai, tanda seru oranye | `AgentStatusService.shared.claude == .permission` | semua |
| `celebrate` | Selebrasi | lompat, tangan atas, hati | `claude == .done`, `AIUsageService.claudeCelebrating`/`codexCelebrating`, timer selesai | semua |
| `highFive` | Tos | maju, tos, percikan | acak sesudah `celebrate` | 2+ |
| `lowBattery` | Lemas | mata sayu, ikon baterai merah | `batteryPercentage < 20 && !isConnectedToAC` | semua |
| `typing` | Ngetik | duduk dengan laptop | `claude == .working` | semua |
| `coffee` | Ngopi | cangkir naik turun, uap | 5 menit sesudah Pomodoro selesai; acak pukul 07-10 | semua |
| `dance` | Joget | lengan bergantian, not musik | `MediaRemoteService.shared.isPlaying` | semua |
| `umbrella` | Payungan | payung, tetes hujan | `showWeather`, data cuaca < 3 jam, kode 51-67, 80-82, 95-99 | semua |
| `sleep` | Tidur | duduk, mata tutup, Zzz | jam tenang, atau input diam > 10 menit | semua |
| `eat` | Makan bareng | duduk, mangkuk, sendok | acak pukul 12-13 | semua |
| `holdHands` | Gandengan | jalan berdampingan, hati | acak pukul 16-18, posisi `dock`/`menuBar` | tepat 2 pertama |
| `walk` | Jalan | siklus 4 frame | acak, posisi `dock`/`menuBar` | semua |
| `idle` | Diam | berdiri/duduk, sesekali kedip | selain itu | semua |

Input diam dibaca dengan `CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType:)` untuk beberapa tipe event (ambil minimum). Dibaca hanya saat timer director bunyi.

`PomodoroService` belum mengumumkan "selesai". Tambahkan `@Published private(set) var lastFinishedAt: Date?` yang diisi di `handleCompleted()`.

### 7.2 Prioritas

`call` > `celebrate`/`highFive` > `lowBattery` > `typing` > `coffee` (pasca-Pomodoro) > `dance` > `umbrella` > `sleep` > berbasis jam (`coffee`, `eat`, `holdHands`) > `walk`/`idle`.

Aktivitas yang dimatikan pengguna dilewati; turun ke prioritas berikutnya. `idle` tidak bisa dimatikan.

### 7.3 Engine

```swift
struct ActivityInputs {
    var agent: AgentActivity; var celebrating: Bool; var timerFinishedAt: Date?
    var battery: Int; var onAC: Bool; var musicPlaying: Bool; var rainCode: Int?
    var idleSeconds: TimeInterval; var quietHours: Bool
}
static func resolve(_ i: ActivityInputs, now: Date, disabled: Set<String>,
                    placement: Placement, count: Int, roll: Double) -> (Activity, until: Date?)
```

- `resolve` murni dan deterministik (`roll` disuntikkan) agar bisa dites.
- `ActivityDirector` berlangganan publisher (`receive(on: DispatchQueue.main)`, karena `@Published` mengirim sebelum nilai berubah) dan memakai **satu** timer sekali-bunyi dengan `tolerance` untuk pergantian acak.
- Jeda acak menurut `activeness`: Kalem 60-120 dtk, Sedang 30-60, Aktif 15-30.
- Manual ("Coba" / klik kanan) menimpa otomatis selama 20 detik; `call` tetap boleh menyela.
- Di antara aktivitas, karakter diam (pose statis). Aktivitas acak beranimasi 6-10 detik lalu berhenti. `call`, `typing`, `dance`, `sleep` beranimasi selama kondisinya berlaku.

## 8. Mode desktop

### 8.1 Panel

`CharacterPanel: NSPanel` dengan `.borderless, .nonactivatingPanel`; `isOpaque = false`, latar bening, tanpa bayangan; `canBecomeKey` dan `canBecomeMain` = false; `collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]`; `hidesOnDeactivate = false`.

Level: `Int(CGWindowLevelForKey(.statusWindow))`, yaitu **satu di bawah** `NotchPanel` (statusWindow + 1), sehingga karakter di `menuBar` lewat di belakang notch.

Satu panel strip untuk semua karakter (`menuBar`, `perch`, `dock`). Karakter digerakkan sebagai layer di dalamnya; jendela tidak digeser per frame. Untuk `free`, satu panel kecil per karakter.

### 8.2 Geometri (`PlacementGeometry`, murni)

Skala S/M/L = 1,5 / 2 / 3 pt per piksel (sprite 30×48, 40×64, 60×96 pt).

| Posisi | Panel | Perilaku |
|---|---|---|
| `menuBar` | selebar layar, setinggi menu bar (`frame.maxY - visibleFrame.maxY`, minimal 24) | skala dipaksa agar sprite muat; jalan kiri-kanan; hilang di belakang notch dan muncul lagi |
| `perch` | selebar notch + 120 pt, tepat di bawah `frame.maxY - notchHeight` | duduk dekat dua tepi notch (lebih dari 2 karakter: dibagi rata), kaki berayun |
| `dock` | lebar 60% tengah, dasar di `visibleFrame.minY` | jalan bolak-balik. Dock tersembunyi otomatis atau di samping: dasar layar |
| `free` | seukuran sprite | diam di posisi tersimpan, dijepit ke `visibleFrame` |

`notchHeight`/`notchWidth` dari `IslandState`. Monitor tanpa notch fisik memakai notch virtual yang sama.

Hitung ulang pada `didChangeScreenParametersNotification`.

Saat island terbuka, ada `activeHUD`, atau `activeCall`: sembunyikan karakter pada `perch` dan `menuBar` (fade 0,15 dtk), kembalikan sesudahnya.

### 8.3 Klik tembus dan interaksi

- `ignoresMouseEvents = true` sebagai keadaan dasar.
- Monitor `mouseMoved`/`leftMouseDragged` global dan lokal (pola `NotchWindowController.handleCursorLocation`). Hit-test terhadap `layer.presentation()?.frame` tiap karakter.
- Kursor di atas karakter: **hentikan jalannya** lalu `ignoresMouseEvents = false`. Penghentian ini wajib: jika karakter berjalan menjauh dari kursor yang diam, strip akan terus menelan klik.
- Setiap kali adegan berubah, periksa ulang `NSEvent.mouseLocation`.
- Klik: reaksi lompat 1 detik.
- Seret: pindahkan. Saat dilepas, `snap()`: jarak < 60 pt dari tepi bawah notch menjadi `perch`; < 60 pt dari dasar `visibleFrame` menjadi `dock`; selain itu `free`.
- Klik kanan: `NSMenu` berisi daftar aktivitas aktif, submenu "Posisi", "Pulang ke notch" (mematikan mode desktop), "Edit karakter…" (`SettingsWindowController.shared.show(section: .characters)`).

### 8.4 Kapan disembunyikan atau berhenti

| Kondisi | Aksi |
|---|---|
| Fitur mati | hancurkan panel, monitor, subscription, timer |
| `IslandState.isHidden` | sembunyikan |
| `isFullScreenAppActive` dan opsi sembunyikan menyala | sembunyikan |
| Profil `meeting` atau `presentation`, atau `PrivacyGuardService.isCameraInUse` | sembunyikan |
| `screensDidSleep`, `com.apple.screenIsLocked` | sembunyikan dan hentikan timer |
| `ProcessInfo.isLowPowerModeEnabled` (+ `NSProcessInfoPowerStateDidChange`) | pose diam, tanpa jalan |
| Reduce Motion | pose diam, tanpa jalan |
| Jam tenang | tidur; hanya `call` yang boleh menyela |

Sembunyikan = `orderOut` dan hapus semua animasi. Deteksi screen sharing secara umum tidak tersedia; jangan menjanjikannya di UI.

## 9. Settings

Tambah `SettingsSection.characters = "Karakter"` (setelah `notchHUD`), ikon `figure.2` (cek tersedia di macOS 12, jika tidak pakai `person.2.fill`). Lengkapi `iconName`, `badgeColor`, `subtitle`, `sectionContent` di `SettingsView.swift`, dan `searchTitles` di `SettingsSearch.swift` (judul harus sama persis dengan `SettingsRow` agar lompat-dari-pencarian bekerja).

Pindahkan toggle karakter pasangan dari bagian Notch & HUD ke halaman ini. `CoupleSwatchRow` bisa dipakai ulang untuk pilihan warna.

```
Karakter saya
  [Dia] [Aku] [+ Tambah]          kartu dengan sprite, yang terpilih berbingkai
Edit: Dia
  preview 20×32 beranimasi
  Nama · Tipe · Hijab/rambut/bulu · Kulit · Atasan · Kacamata · Jam tangan
  Tampil di desktop · Tampil di notch (maks 2) · Hapus
Aktivitas
  [x] Ngopi   sesudah Pomodoro      [Coba]     (satu baris per aktivitas, kecuali idle)
Desktop
  Jalan di desktop (master, default mati)
  Posisi · Ukuran · Seberapa aktif
  Jam tenang + dari/sampai
  Sembunyikan saat layar penuh
Notch
  Tampilkan karakter di notch ringkas (useCouplePet)
```

- "Tambah" nonaktif secara perilaku saat sudah 4: tampilkan teks "Maksimal 4 karakter".
- "Hapus" minta konfirmasi; ditolak jika tinggal 1.
- "Coba" saat mode desktop mati: mainkan di preview.
- Preview berhenti beranimasi saat jendela Settings ditutup (`windowWillClose` sudah melepas `contentView`).

**Cadangan pengaturan:** tambahkan ke allow-list `SettingsTransfer.entries` dan `SettingsTransferBridge`: `keynotch_char_placement`, `_size`, `_activeness`, `_quiet`, `_hide_fullscreen`. Jangan ekspor roster, posisi bebas, atau `keynotch_char_desktop` (opt-in). "Hapus data KeyNotch" menyatakan pengaturan tetap disimpan, jadi roster dan preferensi karakter **tidak** dihapus olehnya.

## 10. Tahapan

Satu tahap = satu commit atau lebih, build hijau di tiap commit. Jangan push tanpa diminta.

### Tahap 0: baseline
- `./build.sh --no-install` sukses.
- Catat CPU idle app dan WindowServer sebelum perubahan (bagian 11).

### Tahap 1: model, roster, Settings
- `CharacterModel.swift` + migrasi + tes.
- Halaman Karakter (bagian "Karakter saya", "Edit", "Notch").
- Notch ringkas membaca `notchPair`; mata diperbaiki.
- **Selesai bila:** nilai `keynotch_couple_style` lama (jika ada) terbawa utuh; tambah/hapus karakter bertahan setelah restart; mematikan toggle notch mengembalikan pet Claude.

### Tahap 2: sprite detail dan aktivitas
- `SpriteArt`, `SpriteRenderer`, `ActivityEngine` + tes.
- Preview dan "Coba" di Settings.
- **Selesai bila:** 13 aktivitas bisa diputar untuk 4 tipe; contact sheet PNG diperiksa mata di latar terang dan gelap.

### Tahap 3: mode desktop
- `PlacementGeometry` + tes, panel, stage, hit-testing, drag, menu, aturan sembunyi.
- Urutan posisi: `perch`, `dock`, `free`, `menuBar`.
- `ActivityDirector` tersambung ke service.
- **Selesai bila:** checklist bagian 12 lulus.

### Tahap 4: poles
- Interaksi berdua (`highFive`, `holdHands`), cadangan pengaturan, README, hasil verifikasi dicatat di bagian 14 dokumen ini.

## 11. Pengujian

Tes logika murni dengan harness `swiftc` di luar repo (pola yang dipakai `QuotaAlertEngine`):

```bash
swiftc -o /tmp/kn-char-tests Sources/Characters/CharacterModel.swift Sources/Characters/ActivityEngine.swift Sources/Characters/PlacementGeometry.swift /tmp/kn-char-tests-main/main.swift
```

Jika `ActivityEngine` memakai `AgentActivity`, tambahkan `Sources/Services/AgentStatusModel.swift`.

Kasus minimal:
- Migrasi: dari style lama, tanpa style lama, data rusak, tidak berjalan dua kali.
- Roster: batas 1 dan 4, hapus membersihkan `notchPair`, field hilang tetap terbaca, indeks di luar jangkauan di-clamp.
- `resolve`: tiap pemicu, urutan prioritas, aktivitas dimatikan, `holdHands` butuh 2, `walk` tidak muncul di `perch`/`free`, jam tenang melewati tengah malam.
- Geometri: layar dengan/tanpa notch, Dock di bawah/samping/tersembunyi, jepit posisi bebas, snap.

CPU (diamkan 60 detik dulu):

```bash
ps -o %cpu= -p "$(pgrep -x KeyNotch)"
```

```bash
top -l 5 -s 5 -stats command,cpu | grep -E "KeyNotch|WindowServer"
```

Target: fitur mati = sama dengan baseline; desktop menyala dan karakter diam ≈ 0,0%; saat berjalan, catat angkanya apa adanya. Jika strip selebar layar menaikkan WindowServer secara nyata, kecilkan strip ke rentang lintasan dan laporkan.

Untuk uji manual, tambahkan `DistributedNotificationCenter` `com.keynotch.character.<activityId>` mengikuti pola `AppDelegate.setupIPCNotifications`.

## 12. Checklist verifikasi mode desktop

- [ ] Klik tab browser tepat di bawah/di samping karakter tetap sampai ke browser.
- [ ] Kursor diam sementara karakter berjalan melewatinya: klik tidak tertelan.
- [ ] Menu bar dan ikon status tetap bisa diklik pada posisi `menuBar`.
- [ ] Membuka island tidak tertutup karakter.
- [ ] Fullscreen, layar terkunci, tidur-bangun, profil Presentasi: hilang lalu kembali benar.
- [ ] Ganti monitor / cabut monitor eksternal: tidak ada karakter di luar layar.
- [ ] Seret ke notch, ke Dock, ke tengah: snap benar dan tersimpan.
- [ ] Fokus keyboard aplikasi lain tidak pernah dicuri.
- [ ] Mematikan fitur: panel hilang dari `CGWindowList`, tidak ada timer tersisa.
- [ ] Reduce Motion dan Low Power Mode: diam.
- [ ] macOS 12 hanya terbukti lewat target build kecuali benar-benar diuji; tulis apa adanya.

## 13. Risiko dan backlog

Risiko:
- Biaya WindowServer untuk panel lebar transparan belum diukur.
- Posisi `menuBar` menutupi sebagian teks menu dan ikon secara visual.
- `perch` menutupi bagian atas jendela (misalnya tab browser); klik tetap harus tembus.
- Sprite 20×32 untuk 4 tipe dan 13 aktivitas adalah porsi kerja terbesar. Jika perlu dipotong: kirim `hijab` dan `shortHair` dulu.

Backlog (jangan dikerjakan sekarang): import sprite sheet PNG, pixel editor, pemilih layar, aktivitas salat/baca buku/naik motor, aksesori tambahan (topi, headphone, tas), karakter di tab AI.

## 14. Hasil

### Tahap 0 — baseline

- Cek bagian 1 sebelum mengedit kode. Slot kiri 64 pt sebelumnya hanya dipakai saat sisa kuota Claude tersedia. Tanpa angka kuota, sprite pasangan bisa tampil dengan slot 48 pt. Lokasi model, key dan default, toggle, palet, serta baris sprite yang kehilangan mata cocok dengan kode.
- `./build.sh --no-install` lulus pada macOS 26.6.2, target `x86_64-apple-macos12.0`, dengan tanda tangan pengembang. Percobaan di sandbox tertahan izin tulis cache modul Swift. Build di luar sandbox berhasil dengan peringatan lama `allowedFileTypes` di `SettingsBackupCard.swift`.
- Setelah 60 detik, `ps` menunjukkan KeyNotch terpasang (`/Applications/KeyNotch.app`) 0,0%. `top` melaporkan 0,0% di kelima sampel KeyNotch dan 0,0% / 0,8% / 1,0% / 0,9% / 1,0% untuk WindowServer. Sampel pertama `top` adalah sampel awal. Build baseline masih berjalan saat pengukuran proses aplikasi terpasang.

### Tahap 1 — model, roster, dan Settings

- `./build.sh --no-install` lulus pada macOS 26.6.2 dengan tanda tangan pengembang. `codesign --verify --deep --strict` lulus di luar sandbox. Mach-O mencatat `minos 12.0` untuk x86_64. Peringatan `allowedFileTypes` sama dengan baseline.
- Halaman Karakter memuat 1–4 profil dan kartu sprite statis 12×20. Notch memakai urutan pilihan pengguna dengan slot 48 pt untuk satu karakter dan 64 pt untuk dua. Mata sprite hijab ditambahkan dan sepatu putih diberi sol gelap. Bila toggle mati atau pilihan kosong, cabang Claude yang memenuhi syarat kembali memakai pet Claude.
- Harness Swift dengan suite UserDefaults sementara lulus di dua proses. Kasus yang diperiksa meliputi delapan nilai style lama, offset palet polo, key lama tetap tersimpan, migrasi sekali, default tanpa style lama, JSON rusak dan versi asing tetap utuh sampai diedit, field hilang, clamp, batas 1–4 dan 0–2, hapus membersihkan pilihan notch, batas 12 karakter, serta tambah/hapus/pilihan notch tetap tersimpan saat proses berikutnya membaca ulang. Suite dibersihkan setelah tes.
- Pemeriksaan AppKit tanpa jendela lulus untuk empat tipe sprite 12×20, render satu dan dua profil, batas sprite, mood diam dan kerja, hit-test view, serta render ulang pet Claude. Harness lokal tersedia sementara di `/tmp/kn-char-tests.ZrXAMN/main.swift` dan `/tmp/kn-char-tests.ZrXAMN/render/main.swift`.
- Preview detail dan animasinya masuk Tahap 2. Opsi per profil “Tampil di desktop” menyimpan preferensi untuk Tahap 3. Tahap 1 memakai ikon kompatibel `person.2.fill`.
- Belum diuji langsung di aplikasi: navigasi dan lompat dari pencarian Settings, konfirmasi hapus, toggle kembali ke Claude, restart app dengan preferensi yang dipakai pengguna, dan regresi visual Codex. Layout notch fisik, CPU aplikasi hasil Tahap 1, dan runtime macOS 12 juga belum diuji.

### Perbaikan sprite kecil setelah review Tahap 1

- Garis tepi **ditolak pengguna** (terlihat tidak tajam). Sprite kecil kini digandakan dengan Scale2x menjadi 28×44 termasuk margin, tanpa garis tepi; warna gelap diterangkan agar terlihat di notch hitam. Bingkai kacamata mengitari sisi luar dan bawah mata. Berlaku juga untuk Tahap 2: **jangan pakai garis tepi** (bagian 6.2 dan warna garis tepi di Lampiran A batal).
- Diperiksa lewat render PNG di latar terang dan hitam, dan build lulus. Tampilan di notch fisik belum dilihat.

### Irisan pertama Tahap 3: jalan di samping notch (`menuBar`)

- Pengguna memilih **kepala maskot penuh** saat berjalan (badan tetap milik karakter, kepala diganti pet milik KeyNotch). `SpriteArt.walkFrames`.
- `CharacterWalkController`: panel selebar layar setinggi menu bar, satu level di bawah `NotchPanel`, selalu `ignoresMouseEvents = true`, gerak penuh Core Animation. Toggle "Jalan di samping notch" (`keynotch_char_desktop`, default mati). Memakai profil dengan `onDesktop`.
- Diukur: KeyNotch 0,0-0,6% saat berjalan. WindowServer 28-34% saat berjalan dan 24-47% saat mati, di mesin yang sedang dipakai, jadi biaya fitur **belum bisa disimpulkan**; ukur ulang saat layar diam.
- Belum ada: posisi `perch`/`dock`/`free`, aktivitas, klik/seret/menu, jam tenang, ukuran, pengecualian dari cadangan pengaturan.

### Irisan pertama aktivitas `eat`: makan dengan matcha

- `EatingScene.swift`: adegan 34×48 (dua frame) untuk tipe `hijab` memakai warna profil; pratinjau di Settings > Karakter dan tombol "Tampilkan" (30 detik di bawah notch, klik tembus).
- Belum ada: pemicu otomatis jam makan, tipe karakter lain.

### Galeri 12 aktivitas (irisan Tahap 2)

- `ActivityScene.swift`: 12 aktivitas dari mockup (tanpa garis tepi), dua pemain dari `notchPair`, untuk keempat tipe. Galeri di Settings > Karakter; klik memunculkannya 30 detik di bawah notch. Pilihan "Kepala saat jalan" (`keynotch_char_walk_mascot`).
- Diperiksa lewat render PNG satu frame per aktivitas dengan profil pengguna (`hijab` dan `shortHair`); `longHair` dan `cat` belum diperiksa mata.
- **Belum ada:** pemicu otomatis (`ActivityEngine`/`ActivityDirector`), centang aktivitas, sprite 20×32.

---

## Lampiran A: spesifikasi gambar dari mockup yang disetujui

Koordinat dalam piksel, format `(x, y, lebar, tinggi)`, asal kiri-atas, relatif terhadap sprite lebar 16 yang diberi margin 3 di kiri (kanvas karakter 22×34, `oy = 1`, tambah 3 saat duduk). Ini titik awal; boleh dihaluskan asal ciri tetap.

**Warna:** hijab `#D8B4BC`; kulit terang `#EBBF9E`, sedang `#D2A07C`; rambut `#1B1B1F`; mata `#222222`; bingkai kacamata `#8A6A5A`; mulut `#C0605A`; pipi `#E89A94`; atasan biru `#9CC3E8` bergaris `#E89AA0`; polo `#2F3A68` plaket `#46528A`; jeans `#6F9BC9`; celana gelap `#34343B`; sepatu `#F4F4F4` / `#666666`; jam `#C0C4CC`; garis tepi `#4A3F45`.

**Kepala hijab:** (4,-1,8,1) (2,0,12,2) (1,2,14,10) (3,12,10,3) (5,15,6,1); wajah (4,3,8,8).

**Kepala rambut pendek:** rambut (4,-1,7,1) (2,0,12,4) (2,4,1,3) (13,4,1,3) (3,3,4,1); wajah (3,3,10,8); telinga (2,7,1,2) (13,7,1,2); leher (6,11,4,2).

**Wajah:** kacamata bingkai (4,5,4,4) (8,5,4,4), lensa putih (5,6,2,2) (9,6,2,2). Mata terbuka (5,6,2,2) (9,6,2,2); tertutup (5,7,2,1) (9,7,2,1); mulut (7,9,2,1); pipi (4,9,1,1) (11,9,1,1).

**Badan:** (3,13,10,10). Garis atasan di y=17 dan y=20. Plaket polo (7,13,2,4).

**Lengan** (x kiri = 1, kanan = 13):
- `down`: lengan (x,14,2,7), tangan (x,21,2,2)
- `up`: lengan (x,9,2,7), tangan (x,7,2,2)
- `hold`: lengan (x,14,2,5) + lengan bawah (3|10,18,3,2), tangan (5|9,18,2,2)
- `out`: lengan (-2|13,15,5,2), tangan (-3|17,15,2,2)

**Kaki** (y absolut di kanvas, bukan relatif `oy`):
- `stand`: kaki (4,23,3,7) (9,23,3,7), sepatu (3,30,4,2) (9,30,4,2)
- `walk` frame 1: kaki kiri geser x-1 dan terangkat 1; kanan x+1. Frame 3: kebalikannya. Frame 0 dan 2 = `stand`. Badan naik 1 pada frame ganjil.
- `sit`: paha (2,26,12,3), sepatu (0,27,3,3) (13,27,3,3)

**Properti dan efek** (kanvas adegan 44×38 berisi dua karakter):
- Cangkir 4×4 putih, isi `#7A4A2A` 1 baris, gagang 1×2, dua piksel uap berkedip.
- Laptop: layar 12×6 `#8A8F99`, logo 2×2 putih, alas 14×2 `#5E636D`, tangan putih bergantian.
- Tanda seru `#EF8A17`: (3×6) + (3×2) di bawahnya, di antara karakter. Lompatan `[0,3,5,3,0,0]`.
- Hati 5×4 `#E2557A`, naik pelan.
- Z 4×4 `#4A90D9`, naik dan berulang.
- Not musik `#7F77DD`; karakter bergeser ±2 dan lengan bergantian.
- Mangkuk 7×3 `#D85A30` isi `#F4E3B0`, sendok 1×3 naik ke mulut.
- Payung `#D4537E` selebar 28 piksel, gagang `#888888`, tetes `#378ADD` 1×2.
- Baterai 11×6 abu, isi merah `#E24B4A` berkedip.
- Percikan tos `#EF9F27`.

Durasi satu frame sekitar 0,18 detik; ganti pose besar (angkat cangkir, suap) tiap 4-8 frame.
