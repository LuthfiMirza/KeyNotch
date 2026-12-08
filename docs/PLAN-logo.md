# Pasang logo baru KeyNotch

Branch: `website/w8-notch-real`. Commit kecil, push tiap commit, jangan merge.
Sumber gambar: `docs/brand/icon.svg` dan `docs/brand/icon-small.svg`. Jangan ubah gambarnya.

## 1. Website: logo
- Favicon pakai `icon-small.svg`; header: notch putih + tulisan KeyNotch.
- Tambah apple-touch-icon dari `icon.svg`, perbarui `og-en.png` dan `og-id.png`.

## 2. Website: karakter, hanya di dua tempat
Ambil path karakter dari `icon.svg` sebagai SVG inline, tanpa library.
- Header: duduk di atas logo notch, skala bulat 1x, diam.
- CTA download: skala 3x, duduk di atas notch putih, mengunyah dua frame (CSS, 1,4 detik, acuan `Sources/Characters/EatingScene.swift`), diam saat `prefers-reduced-motion`.
- Dekoratif (`aria-hidden`), tanpa nama karakter, tidak menutupi teks atau tombol di mobile, CLS tetap < 0.05.

## 3. App
- Buat `AppIcon.icns` lewat `build.sh` (sips/iconutil, tanpa Xcode project) dan daftarkan di Info.plist.
- Ukuran 64 px ke bawah pakai `icon-small.svg`, di atasnya `icon.svg`. Beri margin sesuai grid ikon macOS.
- Notch di dalam app tidak diubah.

## Selesai bila
- [ ] `build.sh`, `npm run build`, dan `npm run check` lulus.
- [ ] Header dan CTA dicek di 1440 px dan 390 px, EN dan ID.
