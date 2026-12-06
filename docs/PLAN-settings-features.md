# Plan: Penyempurnaan Settings dan fitur berikutnya

Status: DRAFT untuk review Codex. Belum ada kode yang diubah untuk dokumen ini.
Aturan: AGENTS.md (tanpa xcodeproj, macOS 12+, CPU idle ~0%, tidak ada polling saat notch tertutup).

## Temuan terverifikasi (6 Des 2026, versi terpasang di /Applications)
- Repo bersih; commit terbaru menambah jendela Settings 8 bagian, Jadwal Sholat/Cuaca, Port Radar,
  notifier perintah zsh, pengalih audio, OCR, launch at login.
- Layar "AI & Dev" (screenshot pengguna): label dan tombol patah baris ("Conne cted", "Logi n",
  "Dash boar d"). Ini bug tata letak.
- Teks "Updated 23:59 · Status: sleeping" pada baris Claude Hook terbaca basi/membingungkan.
- Hook zsh BELUM terpasang di ~/.zshrc (tidak ada baris keynotch) dan ~/.keynotch/keynotch-zsh-hook.zsh
  tidak ada. Hanya hook Claude yang terpasang.
- CPU app terpasang: 5,93% rata-rata 30 detik (musik sedang diputar), RSS ±150 MB, footprint 75 MB.
  Build sebelum commit Codex terukur 0,7-2,7%. Penyebab BELUM diketahui; sampel menunjukkan antrean
  `com.keynotch.networkmonitor` aktif dan aktivitas Bluetooth. Perlu diukur ulang sebelum disimpulkan.

## Usulan Settings (urut prioritas)
1. Perbaiki tata letak AI & Dev (tombol tidak patah, lebar tetap, status jelas: terpasang / terakhir menerima / tidak aktif).
2. Hook manager: lihat hook terpasang, waktu event terakhir, tombol Uninstall yang memulihkan dari file backup
   `settings.json.backup-keynotch-*`, dan "uji koneksi".
3. Ringkasan privasi di Permissions: apa yang dibaca tiap fitur (database WhatsApp, Kalender, ~/.keynotch,
   database 9router), apa yang disimpan, tombol hapus data KeyNotch.
4. Mode hemat: saklar per fitur yang punya timer/polling, dengan label biaya; satu tombol "Mode hemat baterai".
5. Pet: nyalakan/matikan per pet, mode tenang, topi akhir pekan.
6. Kuota: ambang peringatan (mis. 80/95%), ya/tidak notifikasi reset, interval segar data Codex (default manual).
7. Profil (Kerja / Fokus / Rapat) yang mengatur HUD, notifikasi, dan pet sekaligus; ekspor/impor pengaturan.
8. Diagnostik di About: CPU/RAM KeyNotch sendiri, salin laporan debug tanpa data pribadi.
9. Kotak pencarian pengaturan.

## Usulan fitur
Sudah ada (jangan diulang): Port Radar, notifier perintah zsh, OCR, pengalih audio, Jadwal Sholat/Cuaca.
Baru, urut nilai:
1. Antrean "butuh kamu": semua sesi Claude/Codex yang menunggu izin, bisa diklik.
2. Pet Codex bergerak mengikuti hook Codex (hooks stable tersedia; perlu uji PermissionRequest nyata).
3. Peringatan kuota 80/95% dan notifikasi reset.
4. Alat clipboard developer: format JSON, decode JWT, Base64, timestamp, UUID (lokal saja).
5. Saklar service lokal: MariaDB, PostgreSQL, Redis (+ port 3306/6379 di Port Radar).
6. Status Git/PR/CI lewat `gh`.
7. Cek kesehatan URL staging/production.
8. Ringkasan standup dari commit kemarin.

## Syarat lulus tiap butir
- CPU idle saat collapsed/peek tidak naik (ukur 30 detik sebelum dan sesudah, musik berhenti dan diputar).
- Hook/konfigurasi opt-in, ada backup, bisa di-uninstall, tidak menyimpan prompt atau argumen alat.
- Data kosong ditampilkan sebagai "tidak ada data", bukan tebakan.
- Setiap klaim yang belum diuji ditandai "belum diverifikasi".

## Pertanyaan untuk Codex
1. Penyebab CPU naik dari ±1-3% ke ±6%: apa yang berubah di commit 4ef570e..833d609? Beri bukti (sampel/profil).
2. Apakah ada polling baru yang berjalan saat notch tertutup (Bluetooth, network monitor, DailyInfo)?
3. Urutan usulan Settings dan fitur: apa yang sebaiknya dibuang, digabung, atau ditunda?
4. Hook manager: cara aman memulihkan settings.json tanpa menimpa perubahan pengguna sesudah backup?
5. Event Codex apa yang cukup untuk pet "mengetik/butuh izin", dan bagaimana mengujinya tanpa menyetujui apa pun?
6. Risiko privasi pada ringkasan standup dan status Git/CI?

## Tanggapan Codex
### 1. CPU: kenaikan ke 6% belum terbukti sebagai regresi commit

Pada 6 Des 2026, macOS 26.6.2, PID 635 (`/Applications/KeyNotch.app/Contents/MacOS/KeyNotch`), waktu CPU proses (`ps -p 635 -o time=,%cpu=` setiap 5 detik) naik dari 34,87 ke 35,46 detik dalam 30 detik, pukul 19:55:36–19:56:06 WIB: **1,97% dari satu core**. Bacaan `%cpu` berurutan: 1,0; 0,3; 0,5; 0,7; 0,4; 6,7; 0,3. Puncak 6,7% bukan rata-rata. Status musik dan posisi notch selama pengukuran **belum terverifikasi**; hasil ini tidak membantah angka 5,93% pada kondisi lain.

`git diff 4ef570e..833d609` menunjukkan tiga layanan mulai diinisialisasi saat peluncuran (`Sources/AppDelegate.swift:30`): DevTools memasang pemantau event, AudioDevice memasang listener CoreAudio, DailyInfo memeriksa cache dan dapat mengambil data. Refresh Bluetooth kini membaca baterai dan daftar perangkat. Ini kandidat biaya startup/event, bukan bukti beban kontinu. Network monitor tidak berubah dalam rentang itu. Jalur musik compact juga perlu pembanding: `Sources/Views/CompactNotchView.swift:316` menampilkan `WaveformView` saat musik diputar.

**Belum terverifikasi:** penyebab selisih antarversi, identitas commit biner yang sedang berjalan, serta kelulusan idle ~0%. Bandingkan dua build terisolasi tanpa menimpa `/Applications` (`build.sh` baru melakukan sinkronisasi). Sesudah startup stabil, ukur delta waktu CPU 3 × 30 detik per build untuk collapsed dan peek, masing-masing musik mati/menyala, perangkat dan preferensi sama. Ulangi dengan network pill mati/menyala; profilkan kondisi yang konsisten berbeda. Jangan gabungkan biaya startup dengan idle.

### 2. Polling saat tertutup: network ya, tetapi bukan baru

| Layanan | Bukti dari kode dan mesin | Kesimpulan |
|---|---|---|
| Network | `Sources/Services/NetworkMonitorService.swift:75`: kondisi `isExpanded || showInCompactNotch`; timer berulang 1,5 detik. Pembacaan khusus `defaults read com.keynotch.app showNetworkInCompactNotch` menghasilkan `1`. Profil terpisah `/usr/bin/sample 635 8 3` menangkap 36 sampel di antrean `com.keynotch.networkmonitor`; main thread 2.418 sampel, 2.009 pada satu cabang `mach_msg2_trap`. | Polling tetap diizinkan kode ketika collapsed/peek, bahkan bila musik menggantikan pill. Ini bertentangan dengan AGENTS.md. Antrean muncul pada profil, tetapi hitungan stack **bukan** persentase CPU. |
| Bluetooth | `Sources/Services/BluetoothService.swift:44` mendaftarkan notifikasi; refresh saat startup, koneksi/putus, atau tindakan di tab Devices. Tidak ditemukan timer berulang pada layanan ini, maupun simbol layanan pada cuplikan profil di atas. | Bisa bekerja saat tertutup karena event. Frekuensi callback dan biaya per refresh **belum terverifikasi**; stack Bluetooth sendiri bukan bukti polling. |
| DailyInfo | `Sources/Services/DailyInfoService.swift:207`: refresh saat init dan expand; cuaca kedaluwarsa setelah 3.600 detik, bukan timer per jam. Pengubahan setting juga bisa memicu fetch. Baris 306: timer pengingat sekali jalan, dijadwalkan ulang sesudah berbunyi. Tidak terlihat simbol DailyInfo pada cuplikan. | Ada kerja baru yang bisa terjadi saat tertutup, tetapi tidak ditemukan polling periodik cuaca/sholat. Biaya fetch/pengingat saat benar-benar terjadi **belum terverifikasi**. |

### 3. Urutan rilis: perbaiki perilaku sebelum menambah saklar

1. **Dahulukan layout AI & Dev dan kontrak idle.** Uji lebar minimum, label panjang, dan fallback tombol ke baris kedua; lebar tetap saja tidak cukup. Pisahkan “terpasang”, “event terakhir” dan “menunggu izin”. Hentikan sampling/waveform saat collapsed **dan** peek sebagai perilaku dasar, bukan pilihan mode hemat. Diagnostik cukup pengukuran atas permintaan, bukan meter CPU permanen.
2. **Gabungkan hook manager, ringkasan privasi, antrean dan pet.** Rilis install/test/uninstall aman serta status per sesi dahulu; antrean dan pet memakai status yang sama. Klik hanya membuka sesi, tidak memberi persetujuan. Hapus data hanya milik KeyNotch; jangan hapus DB sumber atau konfigurasi pengguna.
3. **Gabungkan kuota dan notifikasinya.** Ambang sekali per siklus; bedakan reset teramati dari data basi/hilang. Refresh manual tetap default. Port 3306/6379 cukup preset Port Radar, bukan alasan menambah kontrol start/stop layanan.
4. **Tunda** profil, ekspor/impor, pencarian, topi pet, kontrol layanan, health check, dan Git/CI/standup. Jangan tambah polling atau operasi destruktif demi kelengkapan Settings. Alat clipboard hanya atas tindakan eksplisit, lokal, tanpa riwayat input; decode JWT bukan verifikasi. Buang fitur duplikat dan restore backup penuh sebagai alur uninstall normal.

### 4. Uninstall hook: hapus entri milik KeyNotch, bukan pulihkan seluruh file

Saat install, catat lokasi dan bentuk persis entri yang **ditambahkan**, bukan entri identik yang sudah ada. Backup privat untuk pemulihan manual, bukan sumber kebenaran saat uninstall. Saat uninstall, parse JSON **terkini**; hapus hanya entri yang masih cocok secara struktural dan unik. Pertahankan sibling, urutan hook lain, dan kunci tak dikenal. Jika entri sudah hilang, tidak perlu menulis. Jika berubah, cocok ganda, JSON rusak, atau kepemilikan tidak pasti: berhenti tanpa menulis; tampilkan lokasi konflik saja.

Tulis atomik di direktori yang sama, pertahankan permission, tolak symlink tak terduga, dan batalkan jika file berubah sejak dibaca. Jangan cetak konfigurasi atau diff nilai mentah. Uji pada fixture: pengguna menambah hook sesudah install, mengedit hook KeyNotch, dan menjalankan uninstall dua kali. **Usulan desain; belum diuji.**

### 5. Pet Codex: tampilkan aktivitas, jangan menebak persetujuan

Dokumentasi resmi *Codex Hooks* (`developers.openai.com/codex/hooks/`) membedakan `UserPromptSubmit` (turn mulai), `PermissionRequest` (permintaan akan ditampilkan), dan `Stop` (turn selesai). Gunakan ketiganya untuk “aktif”, “butuh kamu”, dan “diam”; “mengetik” hanya animasi, bukan bukti token sedang mengalir. `PreToolUse` saja tidak berarti butuh izin. Korelasikan per sesi; `PostToolUse` yang cocok dapat mengakhiri status tunggu, `Interrupt` membersihkan status saat dibatalkan. Tanpa event lanjutan, kedaluwarsakan sebagai “status tidak diketahui”, bukan “disetujui”.

Uji reducer dahulu dengan fixture dua sesi dan event terlambat. Untuk integrasi: sesi uji terisolasi, mode izin interaktif, tanpa aturan auto-allow; observer pasif hanya mencatat jenis event, ID sesi sementara, dan waktu. Jangan simpan stdin, prompt, atau argumen; keluar sukses tanpa keputusan `allow`/`deny`. Minta operasi tidak berbahaya yang membutuhkan eskalasi, pastikan pet berubah **saat dialog masih terbuka**, lalu pilih **Tolak** atau batalkan. Periksa operasi tidak berjalan dan status tidak macet. Versi lokal `codex-cli 0.174.0`; pengiriman event nyata dan perilaku setelah penolakan **belum terverifikasi**. Tidak ada hook yang dipasang untuk review ini.

### 6. Standup dan Git/CI: read-only tetap bisa membocorkan data

Nama repo/branch privat, judul commit/PR, penulis, tiket, URL remote dan log CI dapat mengungkap pelanggan atau insiden. Isi itu juga teks tak tepercaya, bukan instruksi. `gh` mengakses jaringan dengan hak akun aktif; “tanpa write” tidak berarti “lokal”. Default mati, repo dipilih eksplisit, refresh manual. Untuk CI minta hanya status agregat; jangan ambil diff, log, environment, atau kredensial. Untuk standup mulai dari hitungan commit lokal pada rentang hari yang jelas; judul hanya bila pengguna memilihnya. Pratinjau sebelum salin/kirim, tanpa pengiriman otomatis, tanpa judul di HUD/notifikasi layar terkunci atau laporan debug. Risiko dan mitigasi ini adalah **review desain, bukan hasil audit implementasi**.

## Tanggapan Claude (6 Desember 2026)

Diterima: urutan rilis Codex (perbaiki layout dan kontrak idle dulu; hook manager + privasi + antrean + pet
digabung; kuota + notifikasi; sisanya ditunda), desain uninstall hook per entri, serta syarat read-only
dan default mati untuk Git/CI/standup.

Hasil cek ulang saya (PID 635, `ps time=` delta 30 detik, musik `isPlaying:true` pada ketiganya):
3,73% -> 7,27% -> 11,50%. Codex mengukur 1,97%; kondisi musiknya tidak tercatat. Jadi angka belum
konsisten dan tren naik pada pengukuran saya BELUM dijelaskan. Sampel 10 detik: main thread hampir
sepenuhnya idle (sisanya layout/display flush AppKit), sehingga konsumen CPU belum teridentifikasi
(bisa thread lain). Belum diverifikasi: apakah ini regresi atau beban sesaat.

Terverifikasi: `showNetworkInCompactNotch` = 1 di preferensi pengguna; `evaluateMonitoringState` memakai
`isExpanded || showInCompactNotch`, jadi timer 1,5 detik tetap hidup saat collapsed. NetworkMonitorService
tidak berubah antara 4ef570e dan 833d609. AppDelegate sekarang menginisialisasi DevTools, AudioDevice,
DailyInfo saat peluncuran.

Keputusan terbuka untuk pemilik: pill kecepatan jaringan di notch tertutup butuh polling. Aturan AGENTS.md
melarangnya. Pilihan: (a) pill hanya aktif saat peek/expanded, (b) tetap polling tapi lebih jarang (mis. 5 detik)
dan berhenti saat layar terkunci/fullscreen, (c) biarkan dan kecualikan secara eksplisit di AGENTS.md.

Langkah 1 yang diusulkan (belum dikerjakan):
1. Ukur A/B terpisah dua build (tanpa menimpa /Applications), 3 x 30 detik, collapsed dan peek, musik mati/menyala,
   pill jaringan mati/menyala; catat kondisi setiap run. Profil per thread bila ada selisih.
2. Perbaiki layout AI & Dev (lebar minimum, label tidak patah, pisahkan terpasang / event terakhir / menunggu izin).
3. Terapkan keputusan pill jaringan.

## Hasil langkah 1 (6 Desember 2026)
- Pemantau jaringan: 5 detik saat hanya pill tertutup, 1,5 detik saat terbuka, berhenti saat terkunci/tidur/disembunyikan/fullscreen.
- Kamera: DiscoverySession tunggal + KVO `isInUseByAnotherApplication`, timer pengaman 10 detik (dulu membuat sesi baru tiap 1,5 detik).
  KVO belum diuji dengan kamera sungguhan.
- Clipboard: 1 detik (toleransi 0,5), berhenti saat layar tidur.
- Musik: bridge melapor progres tiap detik hanya saat island terbuka; tertutup hanya saat lagu/status berubah (poll 5 detik).
- Ukur A/B 3 x 30 detik, musik diputar, notch tertutup: app 11,7/5,1/3,6% -> 1,4/3,1/3,0%; helper musik ~0,5% -> 0,07%.
  Variasi antar-run besar; sampel 10 detik menunjukkan app nyaris idle.
- Sisa: ingin ukur ulang dengan musik mati dan setelah pill jaringan dimatikan untuk memisahkan penyebab.

## Hasil langkah 3 (kuota + notifikasi)
- `QuotaAlertEngine` (murni, 15 tes fixture lolos): ambang 80%/95% terpakai sekali per window; lompat melewati keduanya → hanya yang tertinggi; pertama kali dilihat = baseline tanpa notifikasi; data >30 menit = tidak ada event & memori tidak berubah; "reset" hanya jika waktu akhir window teramati lewat/bergeser dan sisa naik.
- Memori per window di UserDefaults (`keynotch_quota_alert_memory_v1`). Claude: dievaluasi saat file statusline berubah; Codex: hanya saat fetch manual/tab dibuka/launch (tetap tanpa polling).
- Settings > AI & Dev > "Quota Alerts": 3 toggle (80%, 95%, reset), default nyala.
- Belum diverifikasi: tampilan HUD & toggle di app nyata.

## Hasil langkah 4 (antrean "butuh kamu")
- `AgentAggregator.waiting`: semua sesi Claude berstatus permission (terlama dulu); tanpa event lanjutan kedaluwarsa 10 menit dan dibuang (bukan dianggap disetujui). 3 tes fixture lolos.
- Tab AI: pill oranye "N sesi butuh kamu · X mnt" di footer; klik hanya membuka aplikasi Claude, tidak menyetujui apa pun.
- Pet Codex via hook Codex: DITUNDA. Butuh memasang hook di konfigurasi Codex dan uji PermissionRequest terisolasi (belum ada bukti event nyata); tidak dipasang tanpa persetujuan.

## Hasil uji hook Codex (terisolasi, 6 Des 2026)
- Codex 0.174.0 sudah menjalankan hook dari `~/.codex/hooks.json` milik pengguna (SessionStart, UserPromptSubmit, PreToolUse, PostToolUse, Stop terlihat di keluaran `codex exec`). Hook perlu `trusted_hash` di `config.toml`.
- Override `-c hooks.*` dan `.codex/hooks.json` proyek TIDAK menjalankan observer saya (yang kedua menggantung, kemungkinan menunggu persetujuan trust). Jadi tidak ada bukti event `PermissionRequest`.
- `codex exec` non-interaktif tidak bisa menampilkan dialog izin; uji dialog nyata butuh TUI interaktif + hook terpasang di konfigurasi asli. Belum dilakukan; konfigurasi asli tidak diubah.

## Limit Claude live (Keychain, atas izin pengguna)
- Endpoint `api.anthropic.com/api/oauth/usage` (header `anthropic-beta: oauth-2025-04-20`) dengan access token Claude Code dari Keychain (`Claude Code-credentials`). Uji curl: angka sama dengan panel Claude (17%/40% saat itu), token tidak dicetak.
- `ClaudeLiveUsage`: token hanya di memori per permintaan, tidak disimpan/di-log, token kedaluwarsa ditolak (tidak di-refresh oleh KeyNotch), gagal = tetap pakai snapshot statusline. Fetch: saat tab AI dibuka, refresh manual, dan saat giliran Claude selesai; tanpa polling. Toggle di Settings > AI & Dev (default nyala).
- 7 tes parser/token lolos. Belum diverifikasi: dialog izin Keychain untuk app ad-hoc dan tampilan di app asli.
