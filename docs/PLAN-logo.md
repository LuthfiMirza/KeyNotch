# Pasang logo baru KeyNotch

Branch: `website/w8-notch-real`. Commit kecil, push tiap commit, jangan merge.
Sumber gambar: `docs/brand/icon.svg` dan `docs/brand/icon-small.svg`. Jangan ubah gambarnya.

## 1. Website: logo
- Favicon pakai `icon-small.svg`. Header memakai lockup G3 (lihat bagian 2).
- Tambah apple-touch-icon dari `icon.svg`, perbarui `og-en.png` dan `og-id.png`.

## 2. Website: karakter, hanya di dua tempat
Ambil path karakter dari `icon.svg` sebagai SVG inline, tanpa library.
- Header (lockup G3, menggantikan versi 1x): notch `#c3d0ff` 48 × 15 px, karakter utuh skala 0,5 duduk di atasnya (tepi pangkuan di tepi atas notch, kaki menjuntai di depan notch), diam. Jarak 10 px, lalu tulisan "Key" putih + "Notch" `#c3d0ff`, 20 px, tebal 600, `letter-spacing: -0.02em`. Tengah tulisan sejajar dengan tengah gabungan karakter + notch. Header tetap 64 px. Warna hijab di header `#62626a` agar terlihat di latar gelap. CTA download tidak berubah.
- CTA download: skala 3x, duduk di atas notch putih, mengunyah dua frame (CSS, 1,4 detik, acuan `Sources/Characters/EatingScene.swift`), diam saat `prefers-reduced-motion`.
- Dekoratif (`aria-hidden`), tanpa nama karakter, tidak menutupi teks atau tombol di mobile, CLS tetap < 0.05.

## 3. App
- Buat `AppIcon.icns` lewat `build.sh` (sips/iconutil, tanpa Xcode project) dan daftarkan di Info.plist.
- Ukuran 64 px ke bawah pakai `icon-small.svg`, di atasnya `icon.svg`. Beri margin sesuai grid ikon macOS.
- Notch di dalam app tidak diubah.

## Selesai bila
- [ ] `build.sh`, `npm run build`, dan `npm run check` lulus.
- [ ] Header dan CTA dicek di 1440 px dan 390 px, EN dan ID.
