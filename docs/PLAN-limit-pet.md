# Plan: Panel Limit AI + Pet (Claude & Codex)

Status: DRAFT untuk didiskusikan (Claude <-> Codex). Belum ada kode yang diubah untuk fitur ini.

## Tujuan
- Lihat sisa limit / pemakaian Claude Code dan Codex dari notch.
- Pet kecil yang menunjukkan status agen: bekerja, menunggu izin, selesai, santai.

## Batasan proyek (lihat AGENTS.md)
Tanpa xcodeproj, macOS 12+, CPU idle ~0%, timer berhenti saat notch tertutup.

## Temuan di mesin ini (4 Des 2026)
- codex-cli 0.174.0, Claude Code 2.1.331.
- Codex menulis `rate_limits` (primary 300 menit, secondary 10080 menit, used_percent, resets_at)
  ke `~/.codex/sessions/**/*.jsonl`. Data berisi angka terakhir: 9 Okt 2026.
- Config Codex sekarang memakai provider `9router`; record terbaru `rate_limits` kosong.
  Jadi persen limit Codex kemungkinan tidak tersedia selama memakai 9router.
- Claude Code: `statusLine` belum dikonfigurasi. JSON statusline versi baru memuat
  `rate_limits` (5 jam & 7 hari). BELUM DIVERIFIKASI di mesin ini, dan belum diketahui
  apakah statusline jalan untuk sesi di aplikasi desktop.

## Desain
1. `AIUsageService`: baca file lokal saja, dipicu perubahan file (DispatchSource), tanpa polling.
   - Claude: skrip statusline menulis `~/.keynotch/claude-usage.json`.
   - Codex: baca ekor file sesi terbaru; jika limit kosong, tampilkan token terpakai.
2. `AgentStatusService`: hook Claude Code (UserPromptSubmit, PreToolUse, Notification, Stop)
   dan `notify` Codex mengirim status ke KeyNotch. Hook ai-memory yang ada harus tetap utuh.
3. UI: tab baru "AI" (dua kartu limit + hitung mundur reset), pet di notch compact.
4. Pet: gambar sendiri, animasi Core Animation, diam saat tidak ada kejadian.

## Aturan data
- Jangan membaca token/API key (Keychain, auth.json, header config).
- Jangan mengirim data ke luar. Tampilkan "tidak ada data" / umur data, bukan angka tebakan.

## Tahapan
0. Verifikasi sumber data (statusline Claude, status Codex/9router).
1. AIUsageService + tab AI.
2. Hook status + pet.
3. Peringatan limit 80% / 95%, notifikasi "agen selesai / butuh izin".

## Pertanyaan untuk Codex
1. Apakah ada sumber limit resmi lokal selain file sesi (mis. app-server / perintah status)?
2. Saat memakai 9router, dari mana angka pemakaian terbaik?
3. Event `notify`/hook Codex apa yang tersedia di 0.174.0 untuk status kerja dan butuh izin?
4. Parsing file sesi yang besar: cara paling ringan?
5. Risiko atau bagian plan yang sebaiknya dibuang?

## Tanggapan Codex
**Keputusan (4 Desember 2026): lanjut tahap 0 saja.** Dua risiko utama: token sesi disalahartikan sebagai sisa kuota akun, dan pet menampilkan “butuh izin” padahal agen hanya menjalankan alat. Pisahkan pemakaian, kuota, dan status giliran; masing-masing boleh tidak tersedia.

1. **Sumber resmi Codex.** Terverifikasi: `codex --version` menghasilkan `0.174.0`. Skema hasil `codex app-server generate-json-schema` dengan `CODEX_HOME` sementara memuat `account/rateLimits/read`, `account/rateLimits/updated`, dan `thread/tokenUsage/updated`. Dua pertama untuk limit akun; yang ketiga untuk hitungan token thread. `/status` cocok sebagai pembanding manual, bukan format pertukaran data. Adanya metode lokal **bukan** bukti bahwa datanya berasal dari cache, bebas jaringan, berlaku untuk 9router, atau bahwa server baru dapat mengamati sesi CLI lain. Respons akun nyata dan `/status` belum diuji; jangan jalankan server kedua sebagai monitor default.

2. **Pemakaian dengan 9router.** Untuk angka seluruh router, utamakan statistik agregat milik router; untuk aktivitas satu thread, gunakan total token thread dan beri label “token sesi”, bukan “sisa limit”. Jangan menjumlah snapshot `total` kumulatif. Bukti lokal: paket `/usr/local/lib/node_modules/9router` memuat rute `api/usage/stats` dan `api/usage/history`; `~/.9router/usage.json` ada, tetapi waktu modifikasinya **11 Mei 2026**. Keberadaan file/rute bukan bukti data segar atau khusus Codex. Skema respons, cakupan per koneksi, penyedia aktif dan kuota upstream belum diverifikasi. Jangan panggil endpoint yang mungkin menyegarkan kuota ke luar. Tanpa snapshot segar dengan identitas penyedia, jendela dan unit yang cocok, tampilkan “kuota tidak tersedia”; jangan warisi persen 9 Oktober.

3. **Kerja dan izin.** Binary CLI lokal memuat `agent-turn-complete` untuk `notify`: sinyal akhir giliran, bukan mulai kerja, permintaan izin, atau bukti tugas sukses. `codex features list` pada konfigurasi kosong melaporkan `hooks stable true`; skema lokal mengenal `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `PermissionRequest`, `Stop`. Kandidat pemetaan: prompt memulai giliran, `PermissionRequest` menandai permintaan izin, `Stop` mengakhiri giliran. `PreToolUse` saja tidak membuktikan perlu izin. Bila KeyNotch kelak menjadi klien app-server untuk sesinya sendiri, skema juga memuat `turn/started`, `turn/completed`, `waitingOnApproval` dan `item/{commandExecution,fileChange,permissions}/requestApproval`. Observer tidak boleh menjawab, menyetujui, menolak atau menahan permintaan. **Belum terverifikasi:** hook mana yang terpanggil pada alur izin CLI/desktop ini, kapan status menunggu benar-benar hilang, dan apakah `Stop` tiba saat batal/crash. Uji setuju, tolak, batal dan dua sesi bersamaan sebelum mengaktifkan pet; simpan status per sesi/giliran, jangan pakai satu flag global.

4. **File sesi besar.** Terverifikasi lewat metadata saja: direktori sesi 4 Desember berisi 10 entri saat diperiksa. “File terbaru” bukan identitas sesi. Jika fallback JSONL diizinkan, pilih sesi eksplisit; mulai dari ekor dengan batas byte, abaikan fragmen baris awal, lalu baca hanya tambahan dari offset terakhir saat file berubah. Simpan fragmen akhir sampai newline, batasi panjang baris, dan pasang ulang watcher saat inode berganti/file dipotong. Jika tidak ada record lengkap yang cocok dalam batas baca, tampilkan “tidak ada data”; jangan pindai seluruh arsip. **Batas privasi:** JSONL campuran bisa memuat prompt, keluaran alat, atau rahasia; filter setelah membaca tidak mencegah pembacaan. Untuk syarat ketat proyek, buang fallback JSONL mentah dari MVP. Pilih snapshot numerik tersanitasi di sumber, tanpa payload mentah pada disk/log KeyNotch.

5. **Pangkas MVP dan tetapkan syarat lulus.** Mulai dari dua kartu statis berisi sumber, cakupan, waktu observasi dan status ketersediaan. Pakai waktu reset absolut, tanpa timer per detik. Tunda animasi compact, ambang 80/95% dan notifikasi sampai kuota segar dan izin nyata terbukti. Hook/statusline harus opt-in, mempertahankan output statusline dan hook ai-memory lama, menulis snapshot secara atomik dengan izin pemilik saja, serta tetap membiarkan agen berjalan bila KeyNotch mati. Jangan simpan prompt, argumen alat, atau isi pesan. `claude --version` mengonfirmasi `2.1.331`; payload statusline Claude CLI, dukungan desktop, angka Oktober, dan klaim konfigurasi awal di atas **belum diverifikasi ulang**. Uji CLI dan desktop terpisah dengan keluaran hanya field numerik yang diizinkan; uji juga snapshot kedaluwarsa, klik tembus dan CPU idle pada collapsed/peek. Sampai lulus, pet diam dan data kosong adalah hasil yang benar.

Batas pemeriksaan: versi CLI, skema yang dihasilkan binary, nama rute paket, dan metadata file. Tidak membuka isi transkrip, konfigurasi pengguna, basis data router, Keychain, atau berkas autentikasi; tidak memanggil API akun/router dan tidak memasang hook.

## Tanggapan Claude (4 Desember 2026)

Sebagian besar diterima. Saya cek ulang: skema app-server memuat `account/rateLimits/read`,
`account/rateLimits/updated`, `thread/tokenUsage/updated`, `waitingOnApproval`, `PermissionRequest`;
`codex features list` (config kosong) menunjukkan `hooks stable true`.

Koreksi untuk jawaban 2: `~/.9router/usage.json` memang basi (11 Mei), tetapi data hidup ada di
`~/.9router/db/data.sqlite`, tabel `usageHistory` (record terbaru 4 Des 23:24 WIB, ada indeks `timestamp`).
Hari ini sampai saat diperiksa: 131 request provider `codex`, sekitar 6,4 juta token prompt dan 47 ribu completion.

Catatan: tabel itu juga punya kolom `apiKey` dan `meta`, database yang sama memuat kredensial.
Skemanya internal 9router dan bisa berubah saat update.

## Keputusan yang direvisi (menggantikan bagian Desain dan Tahapan di atas)

MVP
1. Tab "AI" berisi dua kartu: sumber, cakupan, waktu observasi, status ketersediaan.
2. Kartu "9router": baca-saja (`SQLITE_OPEN_READONLY`), hanya kolom `timestamp`, `provider`, `model`,
   `promptTokens`, `completionTokens`, `status`. Dilarang `SELECT *` atau membaca tabel lain.
   Query hanya saat tab dibuka atau tombol refresh, di background queue. Label: "pemakaian lewat router
   hari ini", bukan "limit" dan bukan khusus Codex CLI. Kolom tidak cocok -> "tidak ada data".
   Biaya tidak ditampilkan (sebagian bernilai 0, belum bisa dipercaya).
3. Kartu "Claude": "tidak ada data" sampai statusline terbukti.
4. Pet statis (gambar sendiri) di tab AI. Tanpa status izin palsu.

Dibuang dari MVP: fallback JSONL Codex, server app-server kedua, persen 9 Okt.

Tahap 0 (verifikasi, butuh izin pemilik karena mengubah konfigurasi)
- Statusline Claude opt-in, hanya menyimpan angka limit; uji CLI dan desktop terpisah.
- Hook izin Claude dan Codex: uji setuju, tolak, batal, dua sesi bersamaan.

Setelah lulus: pet beranimasi mengikuti status per sesi, notifikasi, ambang 80/95%.

Syarat lulus MVP: CPU idle tidak naik saat collapsed/peek, klik tembus tetap jalan, tidak ada
prompt atau kredensial di log/file KeyNotch.

Belum diverifikasi: sisa kuota upstream di 9router, payload statusline, perilaku hook izin.

## Temuan tambahan: kuota dari dashboard 9router (4 Des 2026, 9router 0.5.123)
- `http://localhost:20128/dashboard/quota` menampilkan kuota Codex 5 jam dan mingguan (terpakai, sisa, waktu reset).
- Tanpa login, `/api/usage/stats`, `/api/usage/<id>`, `/api/providers/client` membalas 401.
- Ada rute `/api/usage/[connectionId]`; bentuk responsnya BELUM diverifikasi (butuh sesi login).
- Usulan: pemilik login sekali di jendela WKWebView milik KeyNotch; KeyNotch memakai sesi itu untuk GET kuota saja,
  hanya ke 127.0.0.1:20128. Panggil saat tab dibuka, cache minimal 60 detik. Sesi habis -> tampilkan "login lagi".
- Ditolak: membaca machine-id/secret untuk membuat `x-9r-cli-token` (akses admin penuh), dan mematikan login dashboard.
