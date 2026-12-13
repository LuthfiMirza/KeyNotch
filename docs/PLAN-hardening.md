# Rencana: kokohkan KeyNotch, lalu tambah pengingat cepat

Dokumen serah terima untuk Codex. Baca ini, `AGENTS.md`, dan `docs/PLAN-widgets.md` (Tahap 3 Translate ada di sana).
Teks UI berbahasa Indonesia. Desain mengikuti gaya yang sudah ada (lihat `NotesTimerTabView`, `AgendaTabView`,
`AppleRemindersTabView`: teks tipis, pemisah 0,5 pt, tanpa tombol bawaan macOS).

## Keadaan saat rencana ditulis (main = 0ca43fb; periksa `git log` untuk keadaan terbaru)
- Notch memakai `NotchScreen.shared.current` untuk memilih layar (`Sources/Window/NotchScreen.swift`). Jangan kembali ke `NSScreen.main`.
- Daftar catatan lokal = `ReminderService` (tab "Daftar"). Pengingat Apple = `AppleRemindersModule` (tab "Pengingat", `ReminderSections`
  di `Sources/Features/TaskValues.swift`). Agenda = `CalendarMeetingService` + `AgendaDay` (`Sources/Services/AgendaDay.swift`).
- Tes ada di `Tests/*.swift`, dijalankan dengan `swiftc` manual (lihat Paket 1).
- Akses layar ke KeyNotch tidak tersedia untuk agen: tampilan hanya bisa dibuktikan lewat render jendela uji
  (`NSHostingView` + `cacheDisplay`). Tulis apa adanya mana yang hanya lewat render dan mana yang belum dilihat.

## Aturan (berlaku untuk semua paket)
- Wajib ikut `AGENTS.md`: tanpa `.xcodeproj`, `MediaRemote` lewat `dlopen`, panel tembus klik, macOS 12.0+, CPU idle ~0%.
- Fitur baru = modul `FeatureModule` atau opsi di modul yang ada, **default mati**, mati = tanpa timer, observer, atau hotkey.
  Satu-satunya timer yang boleh: sekali jalan untuk pengingat yang dinyalakan pengguna.
- Tanpa dependensi baru, tanpa layanan internet baru, tanpa menyimpan teks pengguna ke disk kecuali yang sudah ada.
- Logika dipisah menjadi fungsi murni dan dites. Teks UI Indonesia, tanpa tombol bawaan macOS yang abu-abu.
- Komit atomik, satu perubahan kecil satu komit, pesan komit bahasa Inggris format `type(scope): ...`.
- Satu paket = satu branch di worktree sendiri dari `main`. Jangan push atau merge tanpa diminta. Selesai satu paket, tambahkan
  bagian "Hasil" di bawah, jujur soal yang belum diuji, lalu berhenti dan lapor.
- Jangan mengubah file di `Sources/` saat kompilasi tes atau build sedang berjalan (kompilator menolak: "modified during the build").
- Build untuk memeriksa kompilasi: `./build.sh --no-install`. Memasang ke `/Applications` dilakukan pemilik atau Claude, karena
  penandatanganan memunculkan dialog Keychain yang tidak bisa dijawab agen. Salinan ad-hoc (`KEYNOTCH_SIGN_ID=-`) bisa macet di
  startup Bluetooth, jangan dijadikan bukti.

## Paket 1: tes satu perintah (kerjakan pertama)
Masalah: tes dijalankan dengan perintah panjang yang mengompilasi seluruh `Sources/` untuk tiap file tes, lambat, dan dua kali
tersendat saat ada kompilasi lain berjalan.
- Buat `Tests/run.sh`: kompilasi `Sources/` (kecuali `main.swift` dan `Sources/BuildTools/`) **sekali** menjadi objek, lalu tautkan tiap
  `Tests/*.swift` dengan `-parse-as-library` (tes yang memakai `@main`). Ukur waktunya dibanding cara lama; bila pustaka objek tidak
  bisa dipakai bersama `@main`, pakai satu kompilasi per tes tetapi paralel dengan batas 2 proses.
- Tiap tes jalan dengan `HOME` dan `CFFIXED_USER_HOME` sementara agar tidak menyentuh preferensi asli.
- Keluar non-nol bila ada tes gagal. Cetak ringkasan satu baris per tes dan total waktu. Skrip lain (`claude-keychain.sh`) ikut dijalankan.
- Tambahkan batas waktu per tes (misalnya 120 dtk) supaya tes yang macet tidak menggantung.
- Tambahkan bagian pengujian singkat di `AGENTS.md` (belum ada): cara menjalankan `Tests/run.sh` dan aturan tidak mengubah `Sources/` saat berjalan.
Selesai bila: `Tests/run.sh` lulus dari keadaan bersih, dan sengaja merusak satu `assert` membuatnya gagal dengan pesan yang jelas.

## Paket 2: kebersihan kode
- Hapus `Sources/Views/Tabs/MarketTabView.swift` bila benar tidak dipakai (cek dengan pencarian: tidak ada pemakai selain deklarasinya,
  dan `IslandTab.market` tidak ada). Bila ada pemakai tersembunyi, jangan hapus; laporkan.
- Periksa `Sources/` untuk `NSScreen.main` yang tersisa selain di `NotchScreen`; ganti ke `NotchScreen.shared.current` bila untuk notch.
- Terjemahkan teks Inggris yang masih terlihat pengguna di `Sources/Views` dan `Sources/Services` (judul HUD, tooltip, pesan galat).
  Jangan menyentuh nilai yang disimpan (rawValue enum, kunci preferensi, nama preset) dan istilah teknis (CPU, RAM, OCR, Bluetooth, Wi-Fi).
- Satu komit per area. Tidak ada perubahan perilaku.
Selesai bila: pencarian string Inggris di tampilan hanya menyisakan istilah teknis, tes lulus, build berhasil.

## Paket 3: pengingat di garis waktu Agenda
Masalah: pengguna mencatat di satu tempat lalu mencarinya di tab lain. Agenda hanya menampilkan acara; pengingat jatuh tempo hari ini
ada di tab Pengingat.
- Bila modul Pengingat Apple menyala dan izinnya ada, tab Agenda juga menampilkan pengingat hari ini yang belum selesai:
  - pengingat dengan jam: baris kecil di garis waktu pada jamnya (lingkaran kosong, judul), tanpa blok durasi;
  - pengingat tanpa jam: satu baris "Tanpa jam" di atas jadwal, di bawah acara sepanjang hari;
  - pengingat terlambat: tidak dicampur ke garis waktu; cukup satu baris "n pengingat terlambat" yang membuka tab Pengingat.
- Centang dari Agenda memakai `AppleRemindersModule.complete` yang sudah ada (animasi sama seperti di tab Pengingat).
- Fungsi murni: perluas `AgendaDay.make` (atau tipe baru yang membungkusnya) agar menerima daftar `AppleReminderItem` dan
  menghasilkan baris campuran terurut. `nowIndex(at:)` tetap benar. Tes: urutan, pengingat tanpa jam, jam yang sama dengan acara,
  hari berganti, modul mati (hasil sama persis dengan sekarang).
- `AppleRemindersModule.setVisible` sudah punya parameter halaman (`enum Page { notes, tasks }`): tambahkan `agenda` supaya data hanya diambil saat
  tab Agenda terlihat, dan berhenti saat tidak.
- Tidak menambah timer. Garis "sekarang" tetap hanya berubah saat tab dibuka atau acara berganti.
Selesai bila: tes murni lulus; render jendela uji dengan data contoh memperlihatkan acara, pengingat berjam, dan "Tanpa jam"; modul mati =
tampilan Agenda tidak berubah.

## Paket 4: pengingat cepat dengan pintasan
- Opsi baru di modul Pengingat Apple: "Pintasan pengingat cepat", **default mati**. Menyala = mendaftarkan ⌥⇧R lewat Carbon
  `RegisterEventHotKey` (pola `TasbihModule`, tanpa izin Aksesibilitas). Mati = tidak ada hotkey terdaftar. ⌥Space tetap pembuka island.
  Bila ⌥⇧R sudah dipakai aplikasi lain, tampilkan pesan di Pengaturan dan jangan gagal diam-diam.
- Pintasan membuka island ke tab Pengingat dengan kolom isian terfokus (ikuti aturan `canBecomeKey` di `NotchPanel` dan
  `IslandState.acceptsTaskInput`). Enter menyimpan lalu menutup island; Esc menutup tanpa menyimpan. Fokus keyboard aplikasi
  sebelumnya dikembalikan.
- Penguraian tanggal dan jam dari teks, fungsi murni dan dites, tanpa `NSDataDetector` (tidak andal untuk bahasa Indonesia):
  `hari ini`, `besok`, `lusa`, nama hari (`senin`..`minggu`, berarti hari itu berikutnya), `jam 9`, `jam 14.30`, `jam 14:30`, `pukul 9`.
  Bagian yang dikenali dibuang dari judul ("kirim invoice besok jam 9" menjadi judul "kirim invoice", besok, 09.00). Tanpa kata
  tanggal = hari ini tanpa jam. Judul kosong setelah dibuang = tolak dengan pesan.
- Pengingat dengan jam dibuat dengan `dueDateComponents` yang menyertakan jam, agar tampil di garis waktu Paket 3 dan `ReminderSections.detail`.
- Pengingat dengan jam mendapat satu alarm EventKit biasa saat jatuh tempo (milik Pengingat Apple, bukan timer KeyNotch).
Selesai bila: tes penguraian lulus (termasuk batas tengah malam dan akhir pekan), hotkey terdaftar hanya saat opsi menyala
(buktikan lewat tes yang memeriksa status pendaftaran), render menunjukkan kolom isian, dan ditulis jujur bahwa fokus keyboard
belum diuji di aplikasi asli bila memang begitu.

## Paket 5: pencarian papan klip
- Kolom cari kecil di sub-tab Papan klip (`ShelfClipboardTabView`), menyaring `clipboard.history` di memori. Tanpa menyimpan
  kata kunci, tanpa mengubah cara riwayat disimpan. Kosong = tampilan sekarang.
- Pencocokan tidak peka huruf besar dan diakritik. Fungsi murni + tes. Hasil kosong menampilkan "Tidak ada yang cocok".
- Jangan menambah pemantauan papan klip baru; tetap pola berbasis perubahan `changeCount` yang sudah ada.
Selesai bila: tes lulus, render memperlihatkan kolom cari dan hasil tersaring.

## Paket 6: Translate
Kerjakan sesuai "Tahap 3: Translate" di `docs/PLAN-widgets.md`, **paling akhir**. Gerbang pertama: buktikan di Mac Intel ini bahwa Apple
Translation benar-benar jalan. Bila tidak, laporkan dan berhenti.

## Paket 7: volume per aplikasi saat telepon
Masalah pemilik: saat telepon WhatsApp di Mac, suara YouTube dan aplikasi lain tiba-tiba mengecil (audio ducking oleh macOS), dan
tidak ada pengatur volume per aplikasi seperti Volume Mixer di Windows. Tidak bergantung pada paket lain. Kerjakan bertahap.

### Tahap A: prototipe (gerbang, jangan lewati)
- Alat terpisah di `Tools/` (bukan di `Sources/`, tidak ikut `build.sh`): memakai Core Audio process tap (`CATapDescription`,
  `AudioHardwareCreateProcessTap`, macOS 14.2+) untuk satu aplikasi yang dipilih, lalu memutar ulang suaranya dengan gain 0-150%.
  Izin rekam suara sistem butuh `NSAudioCaptureUsageDescription`, jadi alat dibungkus sebagai `.app` kecil.
- Buktikan di Mac Intel pemilik, dengan telepon WhatsApp sungguhan (dijalankan pemilik):
  1. volume satu aplikasi (YouTube di browser) bisa dinaikkan dan diturunkan tanpa gema atau suara dobel;
  2. seberapa besar ducking tanpa prototipe, dan apakah gain bisa mengimbanginya tanpa pecah;
  3. apakah suara yang diputar ulang prototipe ikut dikecilkan; bila ya, apakah ada cara menghindarinya (misalnya perangkat
     keluaran agregat terpisah);
  4. suara lawan bicara tidak berubah dan mikrofon tidak terganggu (tidak ada gema di sisi lawan bicara);
  5. alat dimatikan paksa (`kill -9`): suara aplikasi yang di-tap kembali normal.
- Proyek lain seperti CallGuard boleh dibaca sebagai referensi; jangan salin kode tanpa memeriksa lisensinya.
- Tulis hasil tiap butir di "Hasil" lalu **berhenti dan lapor**. Pemilik memutuskan lanjut atau tidak. Bila ducking tidak bisa
  dicegah, katakan begitu: volume per aplikasi saja masih boleh ditawarkan, tanpa menjanjikan anti-ducking.

### Tahap B: modul (hanya bila pemilik bilang lanjut)
- Modul `FeatureModule` "Volume aplikasi", **default mati**, `@available(macOS 14.2, *)`; di versi lebih lama tidak muncul atau
  diberi keterangan. Target build tetap macOS 12.0.
- Panel: satu baris per aplikasi yang sedang bersuara (nama, slider 0-150%, tombol bisu), gaya sama seperti tab lain.
- Tap hanya dibuat untuk aplikasi yang slidernya diubah dari 100%; kembali ke 100% atau modul mati = tap dihapus.
  Daftar aplikasi dibaca lewat pemberitahuan Core Audio, hanya saat panel terlihat, tanpa timer.
- Audio tidak pernah disimpan atau dikirim. Izin diminta saat slider pertama digeser, bukan saat aplikasi dibuka.
- Opsi "jangan kecilkan suara lain saat telepon" hanya ada bila Tahap A membuktikannya.
- Ganti perangkat keluaran (speaker, earphone Bluetooth, monitor) harus tetap bersuara.
Selesai bila: tes murni (gain, daftar aplikasi, aturan buat/hapus tap) lulus, modul mati = tanpa tap dan tanpa listener, dan uji
telepon sungguhan oleh pemilik dicatat apa adanya.

## Tidak dikerjakan Codex (butuh keputusan atau izin pemilik)
- Hook Codex dan pet Codex: menyentuh `~/.codex/hooks.json` dan `config.toml`; hanya dengan izin eksplisit dan cadangan dulu.
- Status GitHub Actions di notch: butuh token GitHub dan jaringan; pemilik memutuskan cara menyimpan token (Keychain) dulu.
- Merapikan worktree dan branch lama, serta menggabungkan dua branch website: dilakukan Claude bersama pemilik.
- Notarisasi dan distribusi unduhan di website: pemilik memutuskan jalurnya.

## Uji manual oleh pemilik (agen tidak mencentang ini)
Sepuluh menit di aplikasi yang terpasang. Tiap baris punya hasil yang harus terlihat.
- [ ] Notch ikut ke Space lain: geser 4 jari bolak-balik 5 kali, juga ke aplikasi layar penuh lalu kembali. Notch tetap tampil di desktop biasa.
- [ ] Pengaturan > Perilaku dan ukuran notch > "Tampilkan notch di layar": pilihan tampil; dengan monitor kedua, "Ikuti kursor" memindahkan notch.
- [ ] Tab Agenda: garis biru "sekarang" di jam yang benar; acara sepanjang hari tetap terlihat di atas; "Gabung" hijau hanya di acara bertautan rapat.
- [ ] Tab Pengingat: ketik judul lalu Enter masuk daftar; centang satu, lalu cek di iPhone bahwa pengingat itu ikut selesai (sertakan satu pengingat berulang).
- [ ] Tab Perangkat: baris Bluetooth tidak terpotong ("Hubungkan", "Terhubung · 80%"); tab Musik kosong terbaca "Tidak ada yang diputar".
- [ ] Ikon menu bar berupa bentuk notch dan ikut gelap/terang; header Pengaturan menampilkan ikon aplikasi.
- [ ] Waktu sholat asli: musik diputar, tidak menyentuh apa pun, HUD "mode tenang" muncul dan musik berhenti.
- [ ] Kuota Claude: tab AI menampilkan angka; setelah dialog Keychain dijawab "Always Allow", dialog tidak muncul lagi setelah aplikasi dibuka ulang.
- [ ] Aktivitas Monitor: CPU KeyNotch ~0% saat island tertutup selama 1 menit.
- [ ] Catat hasilnya di bagian "Hasil uji manual" di bawah, termasuk yang gagal.

## Hasil
(Diisi Codex per paket, dan pemilik untuk uji manual.)
