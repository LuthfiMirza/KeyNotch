# Spesifikasi W8: notch website harus sama dengan app

Masalah: mockup notch di website adalah desain karangan (300–380 px, tanpa header, tab, atau titik halaman), tidak mirip app yang terpasang.
Acuan kebenaran: kode di `Sources/` dan screenshot lokal di `/Users/mac/KeyNotch/docs/private-ref/`.

**Screenshot itu berisi data pribadi. Jangan di-commit, jangan disalin ke `website/`.** Folder sudah dikecualikan lewat `.git/info/exclude`.

## Git
- Branch `website/w8-notch-real` dari `website/w7-polish` (W7 belum diaudit; diaudit bersama W8).
- Commit kecil `*(website): ...`, push tiap commit, jangan merge sendiri.

## 1. Bentuk dan ukuran
Gambar dalam ukuran asli (1 pt = 1 px), lalu perkecil dengan satu variabel `--notch-scale` (mulai 0.8 di desktop, setel sesuai tampilan).

| Keadaan | Lebar × tinggi | Radius bawah / bahu |
|---|---|---|
| Tertutup | ±300 × 36 (lihat `CompactLayout.swift`) | 18 / 7 |
| Micro-lip (fullscreen) | 180 × 4 | 2 / 0 |
| Terbuka (default) | 540 × 282 | 24 / 9 |
| Music | 540 × 204 | 24 / 9 |
| Music + lirik | 680 × 204 | 24 / 9 |
| HUD umum (volume) | 280 × 46 | 20, bahu lihat `NotchRootView.swift` |
| HUD baterai | 370 × 52 | 22 / 8 |

- Bentuk: port path dari `Sources/Window/NotchShape.swift` (bahu cekung Bézier) ke SVG atau `clip-path`. Bukan `border-radius` biasa.
- Isi hitam `#000`, garis tepi 1 px putih 14%, bayangan `0 8px 18px rgba(0,0,0,.5)` saat terbuka.
- Animasi pindah keadaan mengikuti rasa spring app (response 0.35, damping 0.78).

## 2. Kerangka saat terbuka (`NotchRootView.swift`)
- Header (tidak ada di Music): ikon + nama tab 12 bold; pil cuaca/salat 9.5; tombol bulat 22: kiri, kanan, tutup. Padding samping 16, atas 9.
- Isi: tinggi 212 (Music 146).
- Bawah: 6 titik halaman (aktif kapsul putih 18 × 5.5, lainnya 5.5 putih 28%) dan tombol gear 24 di kanan.
- Urutan tab: Controls, Music, Reminders, Devices, Shelf, AI.

## 3. Isi per tampilan
Baca file Swift terkait untuk spasi, ukuran huruf, dan warna. Tampilkan hanya yang ada di app.

| Chapter (id tetap) | Tampilan | Sumber |
|---|---|---|
| `music` | Music: artwork 48, judul 15, scrubber, kontrol, tombol Lyrics, AirPlay, cahaya ambient | `MusicTabView.swift`, `ambientLightView` |
| `lyrics` | Music melebar: kiri 310, garis pemisah, kanan 3 baris lirik, tombol Lyrics merah muda | `MusicTabView.swift` |
| `vol` | HUD volume | `HUDToastView.swift` |
| `mag` | HUD baterai/charger | `HUDToastView.swift` |
| `shelf` | Tab Shelf: sub-tab Files, Clipboard, Queue, Ports; area drop putus-putus | `ShelfClipboardTabView.swift` |
| `daily` | Tab Controls: kartu Wi-Fi/Bluetooth, Mirror/OCR/Awake/Timer, CPU/RAM, slider volume, pil cuaca/salat di header disorot | `ControlsMediaTabView.swift` |
| `full` | Micro-lip | `NotchShape.swift` |

- Keadaan awal hero: notch tertutup (karakter di kiri, jam di tengah, kecepatan jaringan di kanan).
- Tombol "Simulate DL" di screenshot Shelf adalah alat uji: jangan ditampilkan.
- Sesuaikan teks caption bila isinya berubah, EN dan ID.

## 4. Tab yang tidak punya chapter
Tambah satu bagian setelah story: "Enam tab" berisi mockup yang bisa diklik (titik, panah, dan nama tab) untuk Controls, Music, Reminders, Devices, Shelf, AI. Pakai komponen notch yang sama, jangan menggambar dua kali.
Tombol harus bisa dipakai keyboard, tanpa library baru. Tanpa JS, tampilkan semua tab berurutan.

## 5. Data contoh
- Semua data fiktif dan berlabel contoh. Perangkat: "Studio Display", "Headphones". Tanpa alamat Bluetooth.
- Lagu, artis, lirik, dan artwork buatan sendiri. Jangan pakai lagu asli.
- Ikon SVG buatan sendiri; jangan pakai SF Symbols, logo, atau maskot milik pihak lain.
- Teks UI app yang berbahasa Inggris tetap Inggris di kedua bahasa; teks AI tab yang berbahasa Indonesia mengikuti app.

## 6. Perbaikan lain
- Klaim salah: Bento menyebut "Market tab", padahal `IslandTab` tidak punya tab itu dan `MarketTabView` tidak dipakai. Ganti dengan: kutipan bisa disematkan di notch tertutup (cek `CompactNotchView.swift` dan Settings). EN dan ID.
- Zoom story: seluruh notch terbuka selalu terlihat utuh dengan konteks layar di sekelilingnya; tidak ada bidang kosong besar atau bingkai laptop yang tinggal garis.
- Cek Privacy/Help masih sesuai setelah perbaikan Keychain (`main` terbaru): kuota Claude langsung mati secara default.

## Batas
- Teks di dalam mockup boleh kecil mengikuti app (dekoratif, `aria-hidden` di story); caption tetap membawa informasinya. Mockup yang interaktif di bagian 4 harus punya label yang terbaca pembaca layar.
- Mobile: notch diskalakan agar muat (`lebar layar - 18`), tanpa scroll horizontal.
- Anggaran tetap: JS Home ≤ 80 KB gzip, LCP < 2 s, CLS < 0.05. `prefers-reduced-motion` dan tinggi < 540 tetap punya fallback.

## Selesai bila
- [x] `npm run build` dan `npm run check` lulus.
- [x] Semua keadaan dibandingkan berdampingan pada 1440 dan 390 px dalam EN/ID. Tujuh memakai screenshot privat. Music tanpa lirik, HUD volume, HUD baterai, dan micro-lip memakai render SwiftUI dengan data contoh.
- [x] Laporan menyebut perbedaan yang sengaja dibiarkan.

Mockup memakai artwork, ikon, karakter, dan desktop ilustrasi. Perangkat, tugas, serta angka diganti data contoh. Di galeri, jarak antartitik cukup untuk target sentuh 24 px. Kontrol fitur berupa ilustrasi dan animasi meniru rasa spring SwiftUI dengan easing web.
