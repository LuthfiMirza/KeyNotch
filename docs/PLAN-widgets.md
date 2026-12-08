# Rencana: halaman Widgets, Tugas, dan Translate

Dokumen serah terima. Baca ini dan `AGENTS.md`. Teks UI berbahasa Indonesia. Desain dibuat sendiri dengan
gaya KeyNotch; tata letak acuan dari pengguna hanya contoh, jangan menyalin aset atau nama produk lain.

## Keadaan sekarang
- Tab island: `IslandTab` di `Sources/State/IslandState.swift`. Tinggi expanded 282 pt (musik 204), lebar mengikuti `expandedWidthPreset`.
- Cuaca: `DailyInfoService.weather` (suhu dan kode saat ini saja, Open-Meteo). Jadwal sholat: `prayers`.
- Hidrasi: `HydrationModule` (hitungan gelas dan target gelas, bukan liter).
- Kalender: `CalendarMeetingService` (`agendaEvents`, `calendars`, `setAgendaVisible`), logika murni di `AgendaDay`.
- Pengingat Apple: `AppleRemindersModule` (hanya jatuh tempo hari ini dan terlambat; belum membaca yang sudah selesai).

## Aturan
- CPU idle ~0%. Data dan timer hanya hidup saat halamannya terlihat; tanpa polling. Tanpa hitung mundur berdetak.
- Fitur baru sebagai modul `FeatureModule`, default mati. Modul mati = tab tidak tampil, tanpa observer.
- Tanpa dependensi baru. Target macOS 12.0+.
- Logika dipisah sebagai fungsi murni dan dites dengan harness `swiftc` (lihat `Tests/`).

## Tahap 1: halaman Widgets
- Dua kartu berdampingan; klik kanan kartu (atau Settings) untuk memilih jenisnya. Pilihan disimpan lokal.
- Kartu tahap ini: Tanggal + cuaca, Minggu ini (titik warna dari Kalender, agenda berikutnya), Sholat berikutnya
  (nama dan jam absolut), Air minum (dari HydrationModule, tombol +1), Jam dunia (2 kota), Fase bulan (dihitung lokal).
- Cuaca H/L: tambahkan `daily=temperature_2m_max,temperature_2m_min` pada permintaan Open-Meteo yang sudah ada;
  cache lama tanpa H/L tetap terbaca.
- Sumber data mati (cuaca/sholat/hidrasi/kalender tanpa izin): kartu menjelaskan cara menyalakan, bukan angka palsu.

## Tahap 2: halaman Tugas
- Bergantung pada modul Pengingat Apple (satu sumber tugas, tersinkron ke iPhone). Catatan lokal tidak disentuh.
- Kiri: "n/m selesai hari ini" + tombol tambah. Tengah: daftar tugas hari ini dan terlambat, bisa dicentang dan dibatalkan.
  Kanan: kalender bulan dengan titik acara, pindah bulan, pilihan Minggu/Bulan.
- "Selesai hari ini" butuh `predicateForCompletedReminders` untuk rentang hari ini.
- Ukur muat atau tidaknya pada preset lebar terkecil; bila tidak muat, sembunyikan kalender, jangan mengecilkan teks.
- Ubah tugas: cukup judul dan tanggal. Hapus tugas di luar cakupan.

## Tahap 3: Translate
- Apple Translation framework hanya macOS 15+. Pakai `@available` dan weak link; di macOS lama tab tidak tampil.
  Periksa dulu di Mac ini (Intel) apakah framework dan unduhan bahasanya benar-benar jalan. Bila tidak, laporkan
  dan berhenti, jangan pindah ke layanan internet tanpa persetujuan pengguna.
- Dua kolom, deteksi bahasa sumber dengan `NaturalLanguage`, tukar bahasa, Enter menerjemahkan, maksimal 800 karakter.
- Teks tidak disimpan ke disk dan tidak masuk riwayat. Fokus keyboard mengikuti aturan panel di `AGENTS.md`.

## Selesai bila (tiap tahap)
- Tes murni lulus, `./build.sh run` berhasil, tampilan dicek di app, klik di luar island tetap tembus.
- Komit kecil di branch sendiri (worktree), bagian "Hasil" ditambahkan di dokumen ini, jujur soal yang belum diuji.
- Jangan push atau merge tanpa diminta. Kerjakan satu tahap, lalu berhenti dan lapor.
