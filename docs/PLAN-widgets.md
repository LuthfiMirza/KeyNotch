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

## Hasil Tahap 1 — halaman Widget

Dua kartu tampil setelah Widget dinyalakan di Pengaturan → Fitur → Produktivitas. Kartu awal Tanggal dan cuaca serta Minggu ini. Pilihan klik kanan dan Pengaturan tersimpan lokal. Jika jenis yang dipilih sudah ada di sisi lain, kedua kartu bertukar posisi.

Minggu ini berjalan Senin–Minggu dan mengikuti filter kalender Agenda. Jam dunia memakai London dan Tokyo. Fase bulan memakai pendekatan rata-rata siklus sinodis. Jam sholat ditulis absolut. Jika jadwal esok belum dimuat, jamnya diberi label perkiraan. Kartu menampilkan petunjuk saat sumber data mati atau belum tersedia. Pembacaan mingguan dan pembaruan tampilan kartu berjalan saat kartu terkait terlihat. Jam dunia merender per menit tanpa mengambil data eksternal.

### Sudah diuji

- Harness Widget lulus untuk pilihan kartu dan persistensi, titik lintas hari dan agenda berikutnya, batas sholat, zona waktu termasuk DST, fase bulan, respons cuaca H/L, dan cache lama tanpa H/L. Tes Agenda dan delapan tes CompactLayout juga lulus.
- Open-Meteo mengembalikan H/L untuk tanggal prakiraan yang cocok. Di aplikasi, cache lama tanpa H/L tetap menampilkan suhu.
- Build awal `./build.sh run` bertanda tangan pengembang berjalan di macOS 26.6.2 Intel. Keenam kartu tampil, termasuk titik acara Kalender. Pada preset 520 pt, pemilihan klik kanan dan Pengaturan bekerja. Tombol `+1 gelas` menambah satu gelas yang tersimpan. Pengaturan dan hitungan uji dikembalikan.
- Uji AppKit terisolasi memakai tampilan dan pengendali panel final pada notch virtual 520 pt. Aplikasi penerima mencatat klik di sisi luar dan sudut transparan. Klik di sisi luar juga menutup island.

### Batas verifikasi

- Kode final terkompilasi dengan target macOS 12 dan lulus tes. Penandatanganan ulang dengan identitas pengembang tertahan di Keychain. Salinan ad-hoc tertahan di inisialisasi Bluetooth, sehingga `/Applications/KeyNotch.app` dikembalikan ke build bertanda tangan yang diuji lebih awal. Uji hit-test final memakai proses QA terisolasi tanpa startup perangkat.
- H/L dari respons baru belum dilihat langsung pada kartu. Notch fisik, runtime macOS 12, perubahan Kalender langsung saat kartu terbuka, indikator izin Kalender yang ditolak, klik langsung ke tab browser, dan pemakaian CPU idle seluruh app belum diuji.

Jalankan ulang harness dari root worktree.

```sh
mkdir -p build
swiftc Sources/Features/{FeatureModule,WidgetsModule,WidgetValues}.swift \
  Sources/Services/{AgendaDay,MeetingItem,DailyInfoModels}.swift \
  Tests/WidgetTests.swift -o build/widget-tests
./build/widget-tests
```

## Hasil Tahap 2 — halaman Tugas

Tugas default mati dan tampil setelah Tugas serta Pengingat Apple aktif. Halaman memakai penyimpanan EventKit yang sama dengan Pengingat Apple. Ringkasan menghitung tugas yang diselesaikan hari ini dari gabungan tugas terbuka yang jatuh tempo hari ini atau terlambat dan tugas yang sudah selesai hari ini. Bagian selesai menyediakan batal centang. Form menambah tugas ke daftar yang bisa ditulis dan menyunting judul serta tanggal.

Kalender Senin–Minggu memakai filter Agenda dan menyediakan tampilan Minggu/Bulan serta panah antarperiode. Pada preset 520 dan 540 pt, kalender disembunyikan agar ukuran teks tetap. Pada 600 pt, tiga kolom muat. Pembacaan Pengingat dan Kalender saat halaman terkait terlihat memakai notifikasi sistem tanpa polling. Panel mengizinkan input keyboard saat form Tugas terbuka.

### Sudah diuji

- Harness Tugas lulus untuk ringkasan, centang-batal, batas hari, rentang minggu dan bulan, DST, serta lebar. Tes Widget, Agenda, dan CompactLayout juga lulus.
- `./build.sh run` pada build awal selesai dengan identitas pengembang. Opsi Tugas dan Pengingat Apple terlihat di Pengaturan pada macOS 26.6.2 Intel.
- Uji AppKit terisolasi memakai data fixture. Ringkasan berubah saat dicentang dan kembali saat batal centang. Tugas baru tersimpan di fixture. Judul bisa disunting dengan input keyboard. Pemilih Minggu/Bulan dan panah periode bekerja.
- Pada layout final, 520 pt menampilkan daftar tanpa kalender. Pada 600 pt, baris tanggal pertama dan titik acara terlihat. Aplikasi penerima mencatat klik di sudut transparan dan sisi luar. Klik sisi luar juga menutup island.

### Batas verifikasi

- Kode final terkompilasi dengan deployment target macOS 12. Penandatanganan ulang identitas pengembang tertahan di Keychain. `./build.sh run` memakai ad-hoc dan proses berhenti di startup Bluetooth. Aplikasi terpasang dikembalikan ke build awal yang bertanda tangan. Cek layout dan hit-test final memakai proses AppKit terisolasi.
- Dialog izin Pengingat, baca-tulis EventKit dengan data sungguhan, dan sinkronisasi iPhone belum diuji. Uji interaksi memakai data fixture. Notch fisik, macOS 12, klik langsung ke tab browser, dan CPU idle seluruh aplikasi belum diuji.

```sh
mkdir -p build
swiftc Sources/Features/TaskValues.swift Tests/TaskTests.swift -o build/task-tests
./build/task-tests
```
