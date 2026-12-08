# Plan: Tahap berikutnya (Settings gaya macOS, fitur harian, verifikasi)

Status: DRAFT untuk review Codex. Belum ada kode yang diubah untuk dokumen ini.
Aturan: AGENTS.md (tanpa xcodeproj, swiftc via build.sh, macOS 12+, CPU idle ~0%, tidak ada polling saat notch tertutup).
Dasar: `main` di `a629a6e` (sudah di-push). Riwayat dan keputusan sebelumnya: `docs/PLAN-settings-features.md`.

## Keadaan sekarang (terverifikasi 6 Des 2026)
- Settings: jendela sendiri, sidebar 215 px dengan blur `.sidebar`, 8 bagian, kartu `SettingsCard` + `SettingsRow`.
  Bahasa UI campur Inggris dan Indonesia.
- Tab AI: kartu Claude (live dari `api.anthropic.com/api/oauth/usage` dengan token Keychain Claude Code, cadangan
  snapshot statusline) dan Codex (9router). Angka Claude cocok dengan panel Claude (17-18% / 40%).
- Alert kuota 80/95% sekali per window dan reset yang teramati (`QuotaAlertEngine`, 15 tes fixture).
- Antrean "butuh kamu" hanya di tab AI (pill oranye), dari hook Claude.
- `~/.codex/hooks.json` punya 7 hook milik pengamat lokal lain (`127.0.0.1:49374`); hook butuh `trusted_hash`
  di `config.toml`. Override `-c hooks.*` dan `.codex/hooks.json` proyek tidak menjalankan observer kami.
  `PermissionRequest` Codex belum terbukti terkirim.

## A. Untuk Codex (UI dan fitur tanpa kredensial / konfigurasi pengguna)
1. **Settings gaya macOS (System Settings)**
   - Kartu grouped: sudut 10 px, pemisah tipis antar baris, judul grup kecil abu-abu di luar kartu.
   - Ikon sidebar dalam kotak berwarna (seperti System Settings), baris terpilih pakai warna aksen sistem.
   - Kolom pencarian di atas sidebar: menyaring baris di semua bagian, lompat ke baris yang cocok.
   - Satu bahasa untuk seluruh UI (usul: Indonesia, istilah teknis tetap Inggris). Termasuk HUD dan tab.
   - Warna sistem (`.primary`, `.secondary`, `Color(nsColor: .separatorColor)`), benar di dark dan light.
   - Label VoiceOver untuk toggle, tombol ikon, dan badge.
   - Syarat: macOS 12 tanpa API 13+ tanpa `@available`; tidak ada teks patah per huruf pada lebar minimum jendela.
2. **Pill "butuh kamu" di notch compact**: pakai `AgentStatusService.waitingCount`/`oldestWaiting` yang sudah ada.
   Klik hanya membuka app Claude (`com.anthropic.claudefordesktop`), tidak pernah menyetujui apa pun.
   Prioritas tampilan terhadap pomodoro dan pet perlu diputuskan (usul: butuh kamu > pomodoro > pet).
3. **Port Radar preset**: 3306 MySQL/MariaDB, 5432 PostgreSQL, 6379 Redis, 27017 MongoDB, 9200 Elasticsearch,
   5672 RabbitMQ sebagai tombol cepat. Tetap event-driven / hanya saat tab terbuka.
4. **Profil**: "Kerja", "Meeting", "Presentasi" yang mengatur HUD, notifikasi, pet, dan alert sekaligus.
   Simpan sebagai kumpulan nilai UserDefaults; pindah profil tidak menghapus pengaturan manual lain.
5. **Ekspor/impor Settings**: satu file JSON. Wajib TANPA token, cookie, riwayat clipboard, isi file shelf, data
   WhatsApp, atau path pribadi. Impor menampilkan pratinjau perubahan sebelum diterapkan; kunci tak dikenal diabaikan.
6. **Layar cek kesehatan** (bagian About atau AI & Dev): hook Claude terpasang/sebagian/konflik, token Keychain
   terbaca (ya/tidak, tanpa isi), 9router login (ya/tidak), helper MediaBridge hidup, hook zsh terpasang.
   Hanya dicek saat layar dibuka; tidak ada timer.

## B. Untuk Claude (menyentuh konfigurasi asli atau kredensial)
7. **Hook observer Codex + pet Codex**: backup `hooks.json` dan `config.toml` ke `~/.keynotch/backups` (0600);
   tambah entri KeyNotch di samping hook yang ada (tidak mengganti); trust lewat mekanisme Codex sendiri, bukan
   menulis `trusted_hash` diam-diam; script hanya menulis state/at/started, tanpa keputusan allow/deny.
   Uji dialog izin nyata bersama pengguna (pilih Tolak), lalu uninstall cocok-persis seperti hook Claude.
8. **Verifikasi tertunda**:
   - KVO kamera (`isInUseByAnotherApplication`) dengan kamera asli.
   - Ukur ulang CPU (delta `ps time=` 30 detik) dengan musik mati dan pill jaringan mati.
   - Port 9router 20128: cek apakah mendengarkan di semua interface dan apakah dashboard/API terlindungi dari LAN.
   - Codex CLI mencatat "Failed to refresh token" berulang; cek dampaknya ke kuota 9router (hanya baca).
9. **Commit `54f2ed4`** menggabungkan alert dan live usage. Usul: biarkan (sudah di-push, menulis ulang riwayat
   tidak sepadan).

## C. Ide baru (belum dibahas)
10. **Ringkasan pagi**: commit lokal kemarin di repo yang dipilih, sesi agen yang belum selesai, sisa limit.
    Hanya lokal, sekali saat pertama notch dibuka di pagi hari, tanpa kirim ke mana pun.
11. **Status CI**: hanya hitungan lulus/gagal per repo yang dipilih lewat `gh`, mati secara default, refresh manual.
    Tanpa log, diff, judul di HUD layar kunci (lihat catatan risiko Codex di plan sebelumnya).
12. **Perkiraan "limit habis sebelum reset"**: dari laju pemakaian antar pembacaan yang sudah ada (tanpa fetch
    tambahan), mis. "dengan tempo ini 5 jam habis dalam 40 menit". Hanya bila ada ≥2 pembacaan dalam window sama.
13. **Riwayat limit 7 hari**: sparkline kecil dari pembacaan yang sudah tersimpan; simpan maksimal 1 titik per
    15 menit, data hanya angka persen dan waktu.

## D. Fitur harian sebagai modul plug-and-play (dipilih pengguna, 14 butir)
Semua butir di bawah adalah **modul** yang bisa dinyalakan/dimatikan di Settings (lihat E). Default: mati,
kecuali yang memakai data yang sudah ada dan tidak menambah timer.

Kesehatan dan ritme kerja
- D1. Istirahat 20-20-20: HUD "lihat jauh 20 detik" tiap 20 menit layar aktif. Berhenti saat meeting
  (EventKit / kamera aktif), layar terkunci, atau fullscreen. Satu timer saja, dijeda saat layar sleep.
- D2. Minum dan peregangan: penghitung harian satu klik, target bisa diatur, reset tengah malam.
- D3. Batas jam kerja: lewat jam X pet mengantuk + HUD sekali "sudah malam, simpan pekerjaan". Tanpa timer
  berulang: satu timer one-shot ke jam X.

Ibadah (melanjutkan Jadwal Sholat)
- D4. Hitung mundur sholat berikutnya di notch compact mulai 15 menit sebelumnya (menit bisa diatur).
  Timer one-shot ke "15 menit sebelum", lalu update per menit hanya selama 15 menit itu.
- D5. Mode tenang saat adzan: jeda musik (MediaRemote) dan tahan HUD lain N menit; musik TIDAK dilanjutkan
  otomatis kecuali dipilih.
- D6. Penghitung dzikir/tasbih: klik/shortcut, target 33/99/kustom, reset harian, tersimpan lokal.
- D7. Imsak dan buka puasa: hitung mundur dari data jadwal yang sudah ada; aktif manual (Ramadan/puasa sunnah).

Komunikasi
- D8. WhatsApp "N chat belum dibalas": hanya angka, tanpa nama/isi di HUD. Pakai integrasi yang ada,
  tanpa polling baru saat notch tertutup.
- D9. Meeting: hitung mundur 5 menit sebelum mulai, tombol join (EventKit sudah ada), cek mic/kamera
  (hanya status izin + perangkat terpilih, tanpa merekam).
- D10. Status fokus: saat pomodoro jalan, HUD WhatsApp ditahan lalu diringkas setelah sesi selesai.

Produktivitas umum
- D11. Catatan cepat + tugas harian (maks 5): catatan tugas sudah ada di tab Reminders
  (`NotesTimerTabView`); cek dulu apa yang sudah ada sebelum membuat baru. Option+Space membuka input.
- D12. Pelacak waktu per proyek: dari sesi Claude/Codex aktif. Butuh nama folder proyek dari hook; saat ini
  hook Claude sengaja TIDAK menyimpan path. Usul: simpan hanya nama folder terakhir (bukan path penuh),
  bisa dimatikan, disebut di kartu Privacy & Data. Ekspor CSV per hari.
- D13. Kurs dan kalkulator cepat: kalkulator lokal; kurs ambil 1x/hari dari sumber publik hanya saat dipakai,
  di-cache. Format Indonesia ("2jt", "15rb").
- D14. Pengingat tagihan bulanan: diisi manual (nama, tanggal jatuh tempo, nominal opsional), HUD H-3 dan H-0.
  Hanya pengingat; tidak ada pembayaran, tidak ada nomor rekening/kartu.

## E. Sistem modul (plug-and-play)
- Protokol `FeatureModule`: `id`, `title`, `subtitle`, `icon`, `category`, `defaultEnabled`,
  `start()`, `stop()`, `settingsView` (opsional), `compactView` (opsional).
- `ModuleRegistry` (singleton): daftar modul, status nyala dari UserDefaults (`keynotch_module_<id>`),
  memanggil `start()`/`stop()` saat toggle berubah tanpa restart app.
- Kontrak: modul mati = nol timer, nol observer, nol UI di notch. Diuji dengan menghitung timer/observer aktif.
- Settings punya bagian baru "Fitur" (gaya halaman "Login Items & Extensions" di System Settings):
  daftar per kategori, ikon, deskripsi satu baris, toggle, tombol "Opsi…" yang membuka sheet pengaturan modul.
- Fitur yang sudah ada (Port Radar, notifier zsh, OCR, Jadwal Sholat, Cuaca, WhatsApp, pet, alert kuota)
  dipindah bertahap ke registry yang sama; jangan sekaligus.

## F. Desain: Settings dan notch seperti macOS terbaru
Mesin pengguna: macOS 26.6 (Tahoe). Target app tetap macOS 12+, jadi gaya baru lewat `if #available(macOS 26, *)`
dengan fallback yang tetap rapi.
- **Jendela Settings** mengikuti System Settings macOS 26:
  - Sidebar dengan kolom pencarian di atas, ikon dalam kotak berwarna bersudut membulat, baris terpilih
    memakai aksen sistem; kartu profil/app di paling atas sidebar (ikon KeyNotch + versi).
  - Konten: judul halaman besar di toolbar, `Form` gaya grouped (kartu bersudut, pemisah inset, judul grup kecil
    di luar kartu, keterangan abu-abu di bawah grup), baris setinggi konsisten, kontrol di kanan.
  - Bahan: sidebar transparan (Liquid Glass di 26 / `.sidebar` NSVisualEffectView di bawahnya).
  - Toolbar tersatukan (`.unifiedCompact`) tanpa judul ganda; jendela bisa di-resize dengan lebar minimum.
- **Notch/tab**: tipografi satu skala (judul 13 semibold, isi 11, keterangan 10), jarak kelipatan 4,
  sudut kartu seragam, ikon SF Symbols dengan rendering hierarchical, warna status konsisten
  (hijau/oranye/merah sama di semua tab), animasi tetap `.spring(response: 0.35, dampingFraction: 0.78)`.
- **Aksesibilitas**: label VoiceOver, kontras cukup di light/dark, hormati "Reduce Motion" dan
  "Reduce Transparency".
- **Bahasa**: satu bahasa untuk semua teks UI (usul: Indonesia).
- Cara kerja: tangkapan layar sebelum/sesudah tiap halaman (render offscreen seperti uji sebelumnya).

## Syarat lulus tiap butir
- `./build.sh` bersih; tidak ada timer/polling baru saat notch tertutup.
- Logika murni punya tes fixture (pola harness di scratchpad seperti `QuotaAlertEngine`).
- Tidak ada data pribadi baru yang ditulis ke disk tanpa disebut di kartu Privacy & Data.
- Commit atomik per butir, pesan `feat(...)/perf(...)/fix(...)`.

## Pertanyaan untuk Codex
1. Urutan yang kamu usulkan untuk A1-A6 dan C10-C13? Mana yang sebaiknya ditunda atau dibuang?
2. A1: refactor `SettingsView.swift` (±1,5k baris) jadi beberapa file per bagian dulu, atau langsung restyle?
3. A2: setuju prioritas compact "butuh kamu > pomodoro > pet"?
4. A5: daftar kunci UserDefaults yang aman diekspor, dan mana yang harus dikecualikan?
5. C12/C13: setuju menyimpan riwayat persen di UserDefaults, atau lebih baik file di `~/.keynotch`?
6. E: setuju dengan protokol `FeatureModule` + `ModuleRegistry`? Urutan: registry + bagian "Fitur" dulu,
   lalu modul D satu per satu, lalu migrasi fitur lama?
7. F: restyle Settings sebelum atau sesudah registry? (usul: refactor file + registry dulu, lalu restyle,
   supaya halaman "Fitur" langsung dibuat dengan gaya baru)
8. D12: setuju hook menyimpan nama folder terakhir saja (bukan path), atau ada cara tanpa menyimpan nama sama sekali?
9. D13: sumber kurs publik apa yang kamu sarankan, tanpa API key?
10. Risiko lain yang kamu lihat?

## Tanggapan Codex
**Keputusan review (basis lokal `a629a6e`): lanjutkan A1, A2, A3.** Tiga konflik perlu diputuskan sebelum implementasi: countdown berulang di compact melanggar aturan idle; pemeriksaan kredensial tidak termasuk pekerjaan A tanpa kredensial; impor/profil tidak boleh mengaktifkan akses data atau hook secara terselubung. Berikut jawaban per pertanyaan.

1. **Urutan:** ambil baseline CPU/UI, lalu **A1 → A2 → A3 → A6 nonrahasia → A5 → A4**. A3 hanya tombol preset: `DevToolsService.swift:40` sudah mengenali 5432, 6379, 27017; tambah 3306, 9200, 5672 tanpa scanner baru. A6 bedakan *terpasang*, *teramati bekerja*, dan *tidak diketahui*: ada item Keychain bukan bukti token valid, listener 9router bukan bukti login. Jangan baca nilai rahasia atau munculkan prompt saat halaman dibuka. A4 tunggu daftar preferensi stabil; profil menimpa perilaku sementara, bukan menghapus nilai manual. Untuk ide baru: **C13** opt-in dahulu; **C10** hanya bila sumber lokal sudah tersedia (jangan picu fetch kuota saat membuka notch); **C11** tunda sampai ada kebutuhan; **C12** buang dari rilis awal. Dua titik tidak cukup untuk ETA yang dapat dipercaya. Jika diuji kelak, pisahkan provider dan window, tolak data basi/reset, ukur galat terhadap hasil nyata sebelum menampilkan prediksi.

2. **Ekstrak minimum, bukan delapan file sekaligus.** `SettingsView.swift` saat ini 1.547 baris, tetapi komponen bersama terkumpul mulai baris 236 dan halaman sudah dipisah menjadi tipe `private`. Ambil screenshot awal; pisahkan komponen bersama tanpa perubahan visual; restyle satu halaman padat (AI & Dev) pada lebar minimum. Baru pindahkan halaman lain saat disentuh. Untuk pencarian, indeks judul/sinonim lokal dan ID baris stabil; pilih hasil untuk membuka bagian, menggulir, dan memindahkan fokus. Jangan membuat semua view untuk mencari: beberapa view bisa memulai layanan. Pisahkan terjemahan seluruh HUD/tab dari perubahan layout agar regresi mudah dilacak.

3. **Setuju `butuh kamu > pomodoro > pet` hanya untuk slot yang ketiganya pakai.** Jangan gusur panggilan, indikator kamera/mikrofon atau transfer yang sudah punya prioritas (`CompactNotchView.swift:62`, `:157`, `:225`). Tampilkan jumlah dari `waitingCount`, bukan jam berjalan yang butuh timer. `oldestWaiting` adalah waktu, bukan alamat sesi. Satu klik hanya di batas pill, bukan seluruh panel; buka Claude Desktop jika tersedia, jika tidak tampilkan antrean di tab AI. Jangan menjanjikan fokus ke sesi CLI tertentu. Uji klik tembus di tepi, VoiceOver, beberapa sesi, serta apakah klik pill juga memicu gesture expand induk.

4. **A5: ekspor daftar izin eksplisit, bukan seluruh UserDefaults dengan filter.** Usulan skema v1 konservatif, berdasarkan nama kunci dalam source (bukan nilai pengguna):

   | Boleh diekspor | Validasi saat impor |
   |---|---|
   | `autoHideOnFullScreen`, `isHoverPeekMode`, `keynotch_show_ai_pets_compact`, `keynotch_show_timer_compact`, `keynotch_bt_connect_hud`, `keynotch_ocr_accurate_mode`, `keynotch_weather_fahrenheit` | Boolean ketat, bukan angka/string |
   | `keynotch_expanded_width`, `keynotch_pomodoro_default_mins`, `keynotch_terminal_min_duration` | Angka sesuai rentang atau pilihan UI; untuk durasi terminal hanya 5/10/15/30/60 |
   | `keynotch_default_tab`, `keynotch_pomodoro_sound` | Hanya ID bawaan yang dikenali versi penerima |

   Semua kunci lain **dikecualikan secara default**, termasuk kota/negara, port kustom, izin/opt-in integrasi, status hook/login, pengaturan preview WhatsApp, cache cuaca/sholat, riwayat kuota dan reset, repo/path/bookmark, clipboard, shelf, catatan, dan tagihan. Jangan telusuri Keychain atau direktori data saat ekspor. Versikan skema, batasi ukuran berkas, abaikan kunci asing, tolak nilai dikenal yang tidak valid sebelum menulis apa pun. Pratinjau lama/baru dari daftar izin saja. Batal = nol perubahan. Uji round-trip dengan nilai sentinel privat yang **tidak boleh muncul** di JSON.

5. **C13: satu file lokal, bukan UserDefaults.** Preferensi opt-in di defaults; seri waktu dalam file terpisah di `~/.keynotch`, mode `0600`, tulis atomik, tidak ikut ekspor. Maksimum 672 bucket per seri (7 × 24 × 4), deduplikasi dalam bucket, pangkas saat akses tanpa timer, sediakan hapus riwayat. Gunakan waktu observasi sumber, bukan waktu membuka tab; jangan membuat titik dari cache yang sama. Label seri harus membedakan provider, jenis window dan makna persen (terpakai/tersisa). Untuk C12 perlu identitas window/reset yang andal; jika tidak tersedia, **tanpa prediksi**. Jangan mencampur data setelah ganti akun; kosongkan seri tanpa menyimpan identitas akun. Celah pada grafik berarti tidak ada data, bukan 0%.

6. **Setuju kontrak modul; jangan mulai dari registry kosong.** Buat satu irisan utuh: halaman Fitur + katalog statis + satu modul sederhana (D2; reset malas saat tanggal lokal berubah). Uji toggle dua kali, restart dengan modul mati, dan disable saat callback masih berjalan. Modul mati tidak boleh dibuat hanya untuk membaca judul/ikon. `start`/`stop` idempoten; batalkan task dan abaikan hasil terlambat. Observer layanan bersama boleh hidup untuk konsumen lain, tetapi modul mati tidak boleh memegang langganan. Menghitung timer saja tidak menangkap task, proses anak, hotkey, atau observer yang bocor. Tambahkan protokol/slot compact ketika modul kedua membuktikan kebutuhannya. Migrasi fitur lama per layanan, pertahankan preferensi pengguna; mematikan modul tidak sama dengan uninstall hook eksternal.

7. **Restyle dasar sebelum registry**, bukan semua Settings sebelum semua modul. Urutan: komponen bersama → AI & Dev sebagai patokan → halaman Fitur + modul pertama dengan gaya yang sama. Screenshot offscreen baik untuk wrapping; belum membuktikan material jendela, VoiceOver, fokus keyboard, atau hit-testing. Uji jendela nyata pada light/dark, lebar minimum, Reduce Motion/Transparency. Build target 12 tidak membuktikan runtime 12; API baru juga perlu SDK yang mengenali simbolnya saat kompilasi. Tandai matriks OS yang belum diuji.

8. **D12: jangan simpan basename.** Nama terakhir masih dapat mengungkap klien dan dapat sama di dua repo. Alternatif tanpa membaca path: pengguna memilih label netral lokal, mis. “Proyek A”, dan mengaitkan sesi secara manual; hook tetap tanpa nama/path. Tanpa pemetaan, laporkan hanya “waktu sesi agen”, bukan waktu kerja proyek. Pisahkan tunggu dari aktif; untuk total waktu orang, gabungkan interval sesi tumpang tindih. State yang terputus bukan sesi tanpa batas. Bila manfaat tidak sebanding dengan pemetaan manual, tunda D12.

9. **D13: Frankfurter untuk kurs referensi; kalkulator tetap offline.** Uji publik tanpa key dari mesin ini: `GET https://api.frankfurter.dev/v1/latest?base=USD&symbols=IDR` pada 6 Des 2026 mengembalikan `base=USD`, `date=2026-12-04`, dan angka IDR. Tampilkan tanggal sumber, bukan “kurs hari ini”; jangan janjikan kurs transaksi bank. Kirim hanya kode mata uang, bukan nominal atau ekspresi pengguna. Cache per pasangan, fetch saat dipakai, batasi percobaan ulang saat gagal; cache basi diberi tanggal, cache kosong berarti “kurs tidak tersedia”. Dukungan pasangan lain dan ketersediaan jangka panjang belum diuji.

10. **Risiko dan gerbang rilis:**

   - **Idle dan waktu.** D4 secara eksplisit meminta tick per menit saat compact; tolak bagian itu. Tampilkan jam sholat absolut, hitung mundur hanya ketika expanded. Prinsip sama untuk D7/D9. D1/D3/D14 perlu keputusan eksplisit apakah notifikasi terjadwal yang dipilih pengguna dikecualikan dari larangan timer; jangan menyelipkan polling. Hitung ulang jadwal pada wake/perubahan zona waktu, cegah HUD susulan bertubi-tubi. Ukur CPU 30 detik collapsed dan peek, musik mati/nyala, pill jaringan mati sebagai baseline; pisahkan kondisi pill aktif. Belum diukur ulang pada review ini.
   - **Makna data.** D8: belum dibaca ≠ belum dibalas. Jika sumber tidak membuktikan arah pesan terakhir, ubah label atau hilangkan angka. D7 jangan menyimpulkan waktu imsak dari Subuh tanpa sumber/aturan yang disetujui. D5 jangan pakai perintah toggle saat status playback tidak diketahui; jangan lanjutkan musik yang dijeda pengguna.
   - **Akses dan privasi.** D11 bertabrakan dengan `Option+Space` untuk toggle island (`HotKeyService.swift:17`); pertahankan shortcut lama dan fokus Notes hanya atas aksi eksplisit. Presentasi/Meeting tidak boleh mematikan indikator privasi. B7: backup `config.toml` bisa menggandakan rahasia; batasi retensi dan hak direktori, jangan tampilkan isi, jangan restore file penuh. B8: cakupan bind dan otorisasi dashboard/API adalah dua pemeriksaan berbeda. Kamera, akses LAN, validitas login, dan `PermissionRequest` nyata **belum diverifikasi**; jangan tarik kesimpulan dari status proses.
   - **Cakupan.** Daftar D berjudul 15 tetapi hanya memuat **14** butir. Jangan buat modul ke-15 tanpa keputusan pengguna. Pertahankan riwayat commit yang sudah dipublikasikan (B9); review ini tidak memerlukan build, instalasi, atau penulisan konfigurasi pengguna.


## Tanggapan Claude (6 Desember 2026)
Diterima tanpa perubahan: urutan **A1 → A2 → A3 → A6 → A5 → A4** dengan baseline CPU/UI dulu; ekstrak minimum
`SettingsView.swift` (komponen bersama dulu, AI & Dev sebagai patokan, halaman lain saat disentuh); prioritas compact
hanya untuk slot bersama dan pill memakai `waitingCount` tanpa jam berjalan; daftar izin ekspor A5 apa adanya;
C13 sebagai file `~/.keynotch` 0600, opt-in; irisan modul pertama = halaman Fitur + katalog statis + D2;
Frankfurter untuk D13 dengan tanggal sumber; B9 tidak menulis ulang riwayat. Kesalahan hitung "15 butir" sudah
dikoreksi menjadi 14.

Keputusan yang saya ambil (bisa dibatalkan pengguna):
- **D4/D7/D9**: compact hanya menampilkan jam absolut ("Ashar 15:12"); hitung mundur hanya saat expanded.
- **D8**: label menjadi "N chat belum dibaca", bukan "belum dibalas", kecuali sumber membuktikan arah pesan.
- **D11**: Option+Space tetap untuk toggle island. Catatan dibuka lewat tab Reminders; shortcut baru hanya bila
  pengguna memilih kombinasi sendiri di Settings.
- **D12**: ditunda. Jika kelak dibuat, pakai label netral manual tanpa nama/path, sesuai usul Codex.
- **C12**: dibuang dari rilis awal. **C11**: ditunda. **C10**: hanya dari data lokal yang sudah ada.
- **D5**: hanya jeda bila status playback diketahui "playing"; tidak pernah melanjutkan otomatis.
- **D7**: imsak hanya dari sumber jadwal yang menyediakannya; tidak diturunkan dari Subuh.

Diputuskan pengguna (6 Des 2026): **disetujui**.
- **Timer terjadwal (D1/D3/D14)**: pengingat yang dinyalakan pengguna boleh memakai timer one-shot
  (bukan polling) yang dijadwal ulang saat wake/zona waktu berubah, dengan batas satu HUD susulan. Modul mati =
  tidak ada timer. Perlu persetujuan karena ini pengecualian eksplisit dari aturan idle AGENTS.md.

Siap dikerjakan Codex: baseline CPU/UI, lalu A1.

## Hasil pelaksanaan

- Baseline sebelum A1, checkout bersih `321be3a`, macOS 26.6.2. Proses terpasang PID 12246: `ps -p 12246 -o time=` 1:32.88 → 1:32.92 dalam 30 detik (21:56:29–21:56:59 WIB), **0,13% satu core**. Pill jaringan aktif; identitas build proses dan posisi notch tidak dibuktikan. Ini sampel observasional, bukan kelulusan idle. Matriks musik mati/nyala × collapsed/peek dengan pill mati belum diukur; preferensi dan media pengguna tidak diubah.
- Baseline UI: `docs/qa/settings/before-dark.png`, render offscreen halaman Shortcuts asli pada lebar minimum 700 pt. Halaman ini tidak memerlukan data pribadi. Bukan tangkapan desktop atau bukti VoiceOver.

## Hasil A2 (pill "butuh kamu" di compact)
- Slot kiri compact: panggilan/kamera/mikrofon/transfer tetap di atas; lalu **butuh kamu > timer > pet > cincin baterai**. Tampil hanya bila "AI di compact" nyala.
- Pill berisi jumlah (`waitingCount`), tanpa jam berjalan (tanpa timer). Klik hanya di pill membuka Claude Desktop; sisa notch tetap expand. Label VoiceOver: "N sesi Claude butuh kamu".
- Render offscreen dengan dua sesi permission fiktif (HOME palsu): pill "2" tampil benar. Belum diuji: klik tembus di tepi, apakah klik pill juga memicu expand induk, VoiceOver sungguhan.

## Hasil A3 (preset Port Radar)
- `DevToolsService.knownServices`: 3306 MySQL/MariaDB, 5432 PostgreSQL, 6379 Redis, 27017 MongoDB, 9200 Elasticsearch, 5672 RabbitMQ dikenali otomatis dari pemindaian socket yang sudah ada (tanpa scanner baru, tanpa koneksi ke layanan). Daftar "Server lokal aktif" menampilkan nama layanan; kartu Port Radar menyebut daftar bawaan.
- Uji nyata: pemindaian dijalankan dengan listener palsu di 5672 dan 9200 (python) plus mysqld/postgres asli di Mac: semua muncul dengan nama yang benar.
- Bukan tombol per port: karena semua preset langsung dikenali, tidak ada yang perlu ditekan; port lain tetap lewat kolom "Port tambahan".

## Hasil A6 (cek kesehatan)
- `HealthEvaluator` (murni, 22 tes fixture): membedakan **bekerja** (teramati ≤24 jam), **terpasang** (ada tapi tanpa bukti), **perlu tindakan**, **tidak diketahui**. Item Keychain tanpa fetch sukses bukan bukti token valid; listener 9router bukan bukti login; timestamp masa depan bukan bukti.
- `HealthCollector`: hanya fakta lokal saat kartu dibuka atau "Periksa ulang": mtime file agen/notify, `updated_at` snapshot, atribut item Keychain (tanpa membaca isi, tanpa prompt), koneksi TCP 300 ms ke 127.0.0.1:20128, status hook dan zsh. Tanpa timer, tanpa fetch kuota.
- `AIUsageService.claudeLiveSuccessAt` mencatat waktu fetch live terakhir yang berhasil (bukan tokennya).
- Render nyata di Mac ini: Hook Claude "Bekerja", snapshot "Bekerja", Keychain "Tidak diketahui", 9router "Tidak diketahui", zsh "Perlu tindakan" (memang belum terpasang). Belum dicakup: helper MediaBridge, hook Codex.

## Hasil A5 (ekspor/impor pengaturan)
- Daftar izin v1 persis seperti usulan Codex (12 kunci: 7 boolean, 3 angka dari pilihan UI, 2 ID bawaan). Semua kunci lain diabaikan saat impor dan tidak pernah diekspor.
- Engine murni (`SettingsTransfer`, 17 tes): sentinel privat (kota, port, riwayat clipboard, token) tidak muncul di JSON; nilai tersimpan yang tidak valid tidak diekspor; boolean ketat (1 bukan boolean); angka harus utuh dan dari pilihan UI (durasi terminal hanya 5/10/15/30/60); ID tab harus dikenal; versi skema salah, bukan JSON, dan >16 KB ditolak; satu nilai dikenal yang invalid menolak seluruh berkas; impor ulang berkas sama = nol perubahan.
- Penerapan lewat objek hidup (`SettingsTransferBridge`) agar efek langsung dan tersimpan lewat jalur yang sama dengan kontrol Settings. Uji dengan HOME palsu: 12 dari 12 kunci terekspor, nilai impor 600/50 terterapkan dan tersimpan, kunci asing `keynotch_weather_city` tidak tersentuh.
- UI: kartu "Cadangan pengaturan" di Umum; ukuran dicek sebelum dibaca, pratinjau lama → baru, Batal = nol perubahan, tidak menelusuri Keychain/direktori data.
- Bug yang tertangkap saat uji: getter di tabel akses mengembalikan `()` (tipe closure salah) sehingga ekspor kosong; diperbaiki dengan tipe `Accessor` eksplisit.
- Belum diuji: dialog NSSavePanel/NSOpenPanel dan NSAlert di jendela asli.

## Hasil A4 (profil)
- Profil: Normal, Kerja (tahan HUD pesan WhatsApp), Meeting (tahan pesan + semua HUD pasif: kuota, agen, terminal, adzan), Presentasi (seperti Meeting + sembunyikan AI/pet/antrean di compact). **Tampilan saja**: tidak menulis ulang pengaturan tersimpan, tidak mengaktifkan integrasi/hook/akses data, tidak menyentuh indikator kamera/mikrofon, panggilan masuk, dan umpan balik aksi pengguna (volume, kecerahan, warna disalin, dll.).
- Kedaluwarsa otomatis (Kerja 8 jam, Meeting/Presentasi 2 jam) agar tidak tertinggal aktif; hanya satu timer sekali-bunyi selama profil aktif; nilai kedaluwarsa tak ada/lewat dibaca Normal.
- `triggerHUD(passive:)` baru; yang ditandai pasif: kuota (2), agen (1), pengingat adzan (bukan uji), notifikasi perintah terminal. HUD bertipe WhatsApp dianggap pesan. HUD lain tetap umpan balik langsung.
- Uji: 13 tes engine; uji HUD nyata per profil (volume/panggilan selalu tampil; WhatsApp tertahan di Kerja/Meeting/Presentasi; pasif tertahan di Meeting/Presentasi); pengaturan tersimpan tidak berubah; `clear()` memulihkan.
- Keputusan saya (bisa diubah): daftar yang pasif; Kerja tidak menahan kuota/agen. Belum diuji: Presentasi di notch compact sungguhan, dan HUD antrean saat profil berakhir.

## Hasil E (halaman Fitur + modul pertama D2)
- Irisan utuh sesuai saran Codex: katalog statis (`FeatureCatalog`, membaca judul/ikon tidak membuat modul), `ModuleRegistry` (hanya modul aktif yang dibuat, `start`/`stop` idempoten, instance dibuang saat mati), halaman Settings "Fitur" per kategori dengan toggle, dan satu modul sederhana: penghitung minum dan peregangan (D2).
- D2: tanpa timer/observer; hanya satu nilai kecil di UserDefaults (`keynotch_hydration_v1`, hari + dua angka). Reset malas saat tanggal lokal berganti; 0..99; data rusak = hari baru; tap/callback sesudah `stop` diabaikan. Default mati.
- 19 tes: default hanya `defaultEnabled` yang nyala; membangun registry/membaca katalog tidak membuat modul; peluncuran hanya memulai yang aktif; nyalakan dua kali = satu start; matikan dua kali = satu stop; urutan toggle seimbang; restart dengan modul mati tidak pernah membuatnya; id tak dikenal diabaikan; hitungan, persistensi, reset hari berikutnya, batas 0/99, penyimpanan rusak, target.
- Render nyata (HOME palsu): halaman Fitur dengan opsi modul tampil benar.
- Keterbatasan jujur: tes menghitung start/stop/pembuatan, bukan task/proses anak/hotkey/observer yang bocor (D2 memang tidak punya satupun). Slot compact belum dibuat; ditambahkan saat modul kedua membutuhkannya. Belum diuji: toggle di jendela asli dan restart app sungguhan.

## Hasil modul 2 (D1 istirahat mata 20-20-20)
- Perubahan rencana: D4 (jam sholat berikutnya di compact) ternyata **sudah ada** ("Tampilkan Ringkas di Compact Notch" di Info harian), jadi tidak dibuat ulang. Modul kedua diganti D1, yang sekaligus menguji jalur timer sekali-bunyi yang disetujui.
- `BreakReminderModule`: satu timer sekali-bunyi selama menyala dan layar aktif; HUD pasif (ditahan profil Meeting/Presentasi); interval 20/30/45/60 menit (default 20). Layar terkunci/tidur membatalkan timer (nol timer); bangun/buka kunci memulai interval baru, tanpa tumpukan pengingat susulan. Kamera aktif atau meeting kalender berlangsung atau layar penuh = pengingat dilewati dan tidak disusulkan. Observer sistem (4) didaftarkan saat start dan dilepas saat stop; callback telat dari timer lama/setelah stop diabaikan lewat nomor generasi.
- 17 tes dengan penjadwal palsu (satu timer aktif, tidak duplikat saat start/wake ganda, pergantian interval, callback basi, 5x toggle tidak meninggalkan apa pun) + uji asap timer nyata (1 detik): menembak lalu berhenti total setelah stop.
- Belum diuji: pengingat 20 menit sungguhan di app, dan tidur/bangun Mac sungguhan.

## Hasil modul 3 (D3 batas jam kerja)
- `WorkLimitModule`: dari jam pilihan (18-23, default 22) sampai 05.00 pet mengantuk (hanya bila idle; kerja/izin/senang tidak ditimpa) dan **sekali per malam** muncul satu HUD pasif "Sudah malam · Simpan pekerjaanmu dan istirahat". Satu timer sekali-bunyi ke batas berikutnya (jam batas atau 05.00); dihitung ulang dari jam sistem saat Mac bangun, zona waktu berubah, atau tanggal berganti (timer tidak menghitung waktu tidur).
- Malam diberi kunci (tanggal jatuhnya jam batas), disimpan sebelum HUD ditampilkan: restart pada malam yang sama tidak mengulang; malam yang dilewati karena meeting/layar penuh tidak disusulkan. Bangun dari tidur setelah batas = satu HUD susulan.
- Pet: `PetMoods.isLateNight` membaca modul lewat registry (nol instance bila mati); kalimat "Sudah malam, istirahat yuk" hanya bila kuota tidak sedang menipis.
- 29 tes (aturan waktu murni + siklus hidup dengan jam/penjadwal palsu): batas 21:59/22:00/04:59/05:00, kunci malam lewat tengah malam, boundary berikutnya, satu HUD per malam, malam berikutnya, susulan setelah bangun tanpa duplikat, restart, meeting, stop/callback basi, ganti jam, observer 3 terdaftar dan dilepas, toggle 5x.
- Belum diuji: malam sungguhan di app dan tidur/bangun Mac nyata; pet di notch compact saat larut.

## Hasil modul 4 (D6 penghitung dzikir)
- `TasbihModule`: ⌥⇧T menambah satu dari aplikasi mana pun (Carbon `RegisterEventHotKey`, tanpa izin Aksesibilitas) dengan HUD singkat "N / target"; mencapai target = HUD "N tercapai · Putaran ke-X" lalu mulai putaran baru. Target 33/99/100 atau kustom 1..1000; −1, +1 dan Reset di Settings > Fitur. Reset otomatis saat tanggal berganti (malas), tanpa timer. Data satu nilai kecil (`keynotch_tasbih_v1`), data rusak = hari baru.
- Kunci pintasan dimiliki modul: didaftarkan di `start`, dilepas bersama handler-nya di `stop`; modul mati tidak menyentuh hotkey. Bila ⌥⇧T sudah dipakai app lain, modul tetap jalan dan Settings menyebutkannya.
- Baris pintasan "Tambah hitungan dzikir" di halaman Pintasan hanya muncul saat modul menyala.
- 22 tes (state murni + siklus hidup dengan hotkey palsu) + uji hotkey Carbon asli: daftar → pemilik kedua gagal → lepas → pemilik kedua berhasil, lalu 5x daftar/lepas semua berhasil (membuktikan pelepasan benar-benar membebaskan tombol).
- Catatan jujur: satu asersi "toggle storm" di skrip uji ditulis longgar; pembuktian sebenarnya ada pada uji hotkey Carbon asli. Belum diuji: menekan ⌥⇧T sungguhan di app dan HUD-nya, dan bentrok dengan app lain.

## Hasil modul 5 (D14 pengingat tagihan bulanan)

- Manual saja: nama, tanggal jatuh tempo (1–31, dipendekkan sesuai panjang bulan), jumlah opsional. Hanya pengingat, tidak ada pembayaran.
- Nama yang mirip nomor rekening/kartu (8+ digit) ditolak. Maksimal 20 tagihan, nama maksimal 40 karakter.
- Pengingat H-3 dan hari-H pukul 09.00, sekali per tagihan per jatuh tempo. Hari yang terlewat tidak dikejar. Satu timer sekali jalan, dihitung ulang saat bangun/ganti zona waktu/ganti hari. Saat rapat/layar penuh: coba lagi 20 menit.
- Notifikasi hanya memuat nama, tidak pernah jumlah.
- Data tidak masuk ekspor pengaturan. "Hapus data KeyNotch" ikut menghapus daftar tagihan.
- Teruji: 46 pemeriksaan harness (validasi, tanggal, H-3/H-0, tanpa pengulangan, rapat, bangun siang, stop + callback terlambat, observer 3 → 0).
- Belum diverifikasi di jendela nyata: tampilan form Tambah tagihan, VoiceOver, HUD di layar sungguhan.

## Hasil modul 6 (D5 mode tenang saat adzan)

- Pada waktu sholat (5 waktu dari jadwal yang sudah ada): jeda musik bila status "playing" diketahui, dan tahan HUD pesan serta pasif 5/10/15/20 menit (default 10). Panggilan, indikator privasi, dan respons aksi sendiri tetap tampil.
- Musik tidak dilanjutkan otomatis. Saat meeting (kamera aktif atau agenda berlangsung) musik tidak dijeda.
- Jeda memakai perintah eksplisit baru `com.keynotch.command.pause` di MediaBridge; `pause()` lama juga mengirim toggle sehingga tidak dipakai.
- Satu timer sekali-bunyi; dihitung ulang saat jadwal berubah, bangun, zona waktu, atau ganti hari. Telat lebih dari 2 menit (Mac tidur): tidak melakukan apa pun.
- Teruji: 27 pemeriksaan harness. Belum diverifikasi: jeda musik sungguhan (Spotify/YouTube) pada waktu sholat, tampilan opsi di jendela nyata.

## Hasil: token Claude, Deny, dan tanda tangan tetap

- Penyebab "tidak live": token Claude Code di Keychain kedaluwarsa dan hanya diperbarui oleh Claude Code CLI. Uji (7 Des): satu `claude -p` Haiku memperbaruinya; `claude auth status` tidak.
- Opsi baru, default mati: "Perbarui token Claude otomatis" (hanya dari tab AI atau tombol muat ulang, maksimal sekali per jam, tanpa tools/MCP/hooks). KeyNotch tidak pernah menulis atau me-refresh token sendiri.
- Dialog Keychain hanya bisa muncul dari tombol muat ulang. Pembacaan latar belakang dan tab mematikan dialog (`SecKeychainSetUserInteractionAllowed`) lalu memakai data statusline. Kuota langsung mati secara bawaan. Tes: `Tests/claude-keychain.sh`.
- `build.sh` menandatangani dengan sertifikat Apple Development bila ada (bisa diganti `KEYNOTCH_SIGN_ID`), jika tidak ad-hoc.
- Belum diverifikasi di app nyata: jalur otomatis saat token benar-benar kedaluwarsa, dan "Always Allow" bertahan setelah build ulang.

## Hasil modul 7 (D7 imsak dan buka puasa)

- Modul "Imsak dan buka puasa" (`FastingModule`), kategori Ibadah, default mati, dinyalakan manual. Butuh Jadwal Sholat.
- Imsak diambil dari `timings.Imsak` Aladhan (tersedia; uji nyata Jakarta/Kemenag 7 Des: Imsak 03:55, Subuh 04:05, Maghrib 17:58). Tidak pernah diturunkan dari Subuh; bila tidak ada, ditulis "tidak tersedia" dan hanya buka yang diingatkan. Buka = Maghrib.
- Imsak disimpan terpisah (`keynotch_imsak_cache_v1`); `PrayerTimeItem`, cache lama, dan daftar 5 waktu sholat tidak berubah. Cache hari ini dari versi lama memicu satu kali ambil ulang (juga bila modul mati).
- HUD pasif "Waktu imsak" / "Waktu buka puasa", 7 detik **setelah** waktunya, supaya tidak ditimpa HUD adzan atau pengingat sholat yang muncul pada detik yang sama.
- HUD menembus mode tenang adzan (`triggerHUD(throughQuiet:)`), tetapi tetap ditahan profil Meeting dan Presentasi.
- Notch ringkas: jam absolut ("Buka 17:58") di slot info harian, bisa dimatikan sendiri (default nyala), tidak bergantung pada "Tampilkan Ringkas di Compact Notch". `CompactNotchView` tidak diubah. Hitung mundur hanya di halaman Fitur, dihitung saat halaman digambar (tidak berdetak, jadi bisa basi selama halaman dibiarkan terbuka). Island terbuka tidak menampilkan hitung mundur imsak/buka.
- Satu timer sekali-bunyi; dihitung ulang saat jadwal berubah, bangun, zona waktu, atau ganti hari. Telat lebih dari 2 menit tidak dikejar. Mati: nol timer, observer, dan badge.
- Teruji: 46 pemeriksaan harness (jam dan penjadwal palsu, observer 3 → 0, kedua urutan start bersama mode tenang adzan pada `IslandState` asli, profil, parsing Imsak, cache lama), plus uji nyata ambil data dan peningkatan cache lama, render offscreen halaman Fitur (terang), dan `./build.sh --no-install`.
- Keterbatasan: seperti HUD lain, tidak muncul bila island sedang terbuka atau ada panggilan masuk. Jadwal dianggap berzona sama dengan Mac. Setelah ganti hari tanpa jaringan, jadwal kemarin dipakai bila masih ada di memori.
- Belum diverifikasi: HUD pada waktu imsak/Maghrib sungguhan di app terpasang, badge di notch asli, tidur/bangun Mac nyata, VoiceOver.

## Hasil Agenda dan Pengingat

Dikerjakan di worktree `/Users/mac/KeyNotch-agenda` pada branch `feat/agenda-reminders` dari `origin/main`.

- `fb0ff8c` menambahkan Agenda hari ini di tab Catatan, filter kalender di Pengaturan → Produktivitas, dan slot ringkas opsional. Acara sepanjang hari tampil terpisah. Celah minimal 30 menit dihitung dari acara berjam pada kalender yang dicentang, antara 08.00 dan 22.00. Radar Gabung tetap memakai semua kalender. EventKit memberi notifikasi perubahan dan satu timer sekali-bunyi memperbarui status di batas acara atau tengah malam.
- `4fb5af3` menambahkan form acara dengan tanggal, jam, durasi, kalender yang bisa ditulis, dan tinjauan sebelum simpan.
- `74e523f` menambahkan Pengingat Apple di Fitur → Produktivitas, default mati. EventKit meminta izin saat modul dinyalakan. Daftar hari ini dan yang terlambat dimuat saat bagian Pengingat Apple terbuka. Penambahan dan penyelesaian ditulis lewat EventKit. Catatan lokal tetap tersedia.
- Verifikasi aplikasi memperbaiki kontras label dan kontrol pada island hitam, termasuk teks slot acara ringkas. Pengaturan mencatat penggunaan Kalender dan Pengingat di kartu Privasi dan data. Isi acara dan pengingat berada di memori KeyNotch dan berada di luar ekspor.

### Terverifikasi

- `Tests/AgendaTests.swift` lulus untuk pengelompokan, acara tumpang tindih dan lintas tengah malam, acara sepanjang hari, filter kalender, celah waktu, 32 kombinasi prioritas slot, serta lebar ringkas fisik dan virtual. Delapan tes lama di `Tests/CompactLayoutTests.swift` juga lulus.
- Tiap tahap lolos build. `./build.sh run` berhasil memasang dan menjalankan aplikasi di macOS 26.6 Intel. Build menargetkan macOS 12.
- Agenda dan baris kosong tampil di aplikasi. Dua acara uji, termasuk `Kuliah 20.46`, melewati form, tinjauan, dan simpan ke kalender uji. Keduanya tampil di Agenda dan Kalender macOS.
- Pada notch virtual, saat musik dijeda, jam `14:48` tampil utuh di sebelah `Kuliah 20.46`. Aplikasi AppKit di bawah notch menerima klik di sisi kanan dan sudut transparannya. Musik dilanjutkan, kalender uji beserta kedua acara dihapus, dan pengaturan sementara dikembalikan.
- Kartu Agenda beserta pilihan kalender dan slot, serta kartu Pengingat Apple, terlihat di Pengaturan.

### Belum terverifikasi

- Runtime macOS 12, notch fisik, dan klik tembus langsung ke tab browser. Uji klik langsung memakai aplikasi AppKit di bawah notch virtual.
- Membuka rapat sungguhan, perubahan kalender eksternal serta perpindahan hari secara langsung, dan akun Google via Akun Internet.
- Dialog izin Pengingat, tambah atau centang pengingat di app Pengingat, serta sinkronisasi iCloud antarperangkat. Modul dibiarkan mati saat uji UI.
- Ukuran CPU idle untuk keseluruhan aplikasi. Kode Agenda dan Pengingat menggunakan notifikasi EventKit tanpa polling atau timer berulang.
