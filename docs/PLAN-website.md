# Plan: Website KeyNotch (5 halaman, EN + ID)

Status: SIAP DIKERJAKAN CODEX. Claude hanya mengaudit tiap PR/commit (lihat "Checklist audit").
Dasar: `main` di `1cdc938`. Prototipe acuan: `website/prototype/index.html` (scroll story, sudah dicek di browser).
Aturan repo tetap berlaku untuk app (AGENTS.md). Website hidup terpisah di `website/` dan tidak boleh menyentuh
`Sources/`, `build.sh`, atau `Resources/`.

## Keputusan yang sudah dikunci (7 Des 2026)

| Topik | Keputusan | Alasan |
|---|---|---|
| Hosting | **Cloudflare Pages**, domain `keynotch.luthfimirza.cloud` | DNS `luthfimirza.cloud` sudah di Cloudflare; paket gratis tanpa batas bandwidth; SSL otomatis; tiap branch/PR dapat URL preview sendiri (dipakai untuk audit). |
| Stack | **Astro** (output statis) + **GSAP + ScrollTrigger** + **Lenis**, CSS biasa (custom properties), TypeScript kecil | Hasilnya HTML statis seringan web vanilla, tapi ada komponen, i18n routing, dan konten Markdown. Tanpa React/Vue/Tailwind. |
| Halaman v1 | Home, Download, What's New, Help, Privacy | Pilihan user: lengkap 5 halaman. |
| Bahasa | EN di `/`, ID di `/id/`, dari awal | Pilihan user. SEO per bahasa, `hreflang`. |
| Distribusi app | GitHub Releases `.dmg`, ad-hoc signed (belum ada Apple Developer) | Halaman Download wajib punya panduan membuka app yang belum dinotarisasi. |
| Distribusi dan kontak situs | Kode sumber tersedia di GitHub, donasi disembunyikan, tanpa analytics, kontak melalui GitHub Issues. | Default W3–W6. Repo belum memiliki lisensi. |

## Struktur folder target

```
website/
  package.json            # astro, gsap, lenis, @astrojs/sitemap. Tidak ada dependency lain tanpa alasan tertulis.
  astro.config.mjs        # site: https://keynotch.luthfimirza.cloud, i18n { defaultLocale: 'en', locales: ['en','id'], routing: { prefixDefaultLocale: false } }
  .nvmrc                  # versi Node LTS yang dipakai Cloudflare
  public/                 # favicon.svg, og-en.png, og-id.png, robots.txt
  src/
    styles/tokens.css     # warna, font, radius, spacing (ambil dari :root prototipe)
    styles/global.css
    i18n/en.ts, id.ts     # kamus string; kunci HARUS identik di kedua file
    i18n/index.ts         # t(lang, key), localizedPath(lang, path)
    layouts/Base.astro    # <head> (title, description, canonical, hreflang en/id/x-default, OG, twitter), Nav, Footer
    components/
      Nav.astro, Footer.astro, LangSwitch.astro (pindah bahasa di halaman yang sama)
      home/Laptop.astro, home/NotchStates.astro, home/Chapters.astro, home/Bento.astro, home/Stats.astro, home/Cta.astro
      DownloadButton.astro  # ambil versi terbaru dari GitHub API, fallback statis
      Steps.astro, Faq.astro, ShortcutTable.astro
    scripts/story.ts      # timeline GSAP (port dari prototipe)
    scripts/reveal.ts     # reveal bento, marquee, statement
    content/changelog/    # satu file .md per versi, frontmatter: version, date, en/id ringkas
    pages/
      index.astro, download.astro, whats-new.astro, help.astro, privacy.astro, 404.astro
      id/index.astro, id/download.astro, id/whats-new.astro, id/help.astro, id/privacy.astro
```

Halaman `id/*` hanya pembungkus tipis: render komponen halaman yang sama dengan `lang="id"`. Konten tidak
diduplikasi.

## Aturan git untuk Codex (wajib)
1. **Satu branch per fase**, dibuat dari `main` terbaru: `website/w0-setup`, `website/w1-layout`, `website/w2-home`,
   `website/w7-polish`. W3–W6 memakai branch gabungan `website/w3-w6-content`.
   Jangan commit langsung ke `main` (push ke `main` = deploy produksi di Cloudflare).
2. **Commit kecil**: satu perubahan logis per commit, sekecil apa pun (ganti satu teks juga satu commit).
   Jangan menumpuk banyak perubahan tak terkait dalam satu commit.
3. **Format pesan** (Conventional Commits, bahasa Inggris, scope `website`):
   `feat(website): ...`, `fix(website): ...`, `style(website): ...`, `content(website): ...`, `chore(website): ...`, `docs(website): ...`.
   Baris pertama ≤ 72 karakter; badan pesan menjelaskan *kenapa* bila tidak jelas dari judulnya.
4. **Push setelah setiap commit**: `git push -u origin <branch>`. Tiap push memberi URL preview Cloudflare.
5. Sebelum commit: `npm run build` di `website/` harus sukses. Jangan commit `node_modules/`, `dist/`, `.env`.
6. Fase selesai: centang fase di bagian "Progres" di bawah (commit `docs(website): mark Wn done`), push, lalu
   berhenti dan minta audit. Untuk branch gabungan, lanjutkan setiap fase secara urut dan minta audit setelah W6. **Jangan merge ke `main` sendiri**; merge setelah audit lolos dan user setuju.
7. Temuan audit diperbaiki di branch yang sama, satu commit per temuan: `fix(website): <temuan> (audit Wn)`.

## Progres
- [x] W0 Kerangka + deploy
- [x] W1 Design system, layout, SEO
- [x] W2 Home
- [x] W3 Download
- [x] W4 What's New
- [x] W5 Help
- [x] W6 Privacy
- [x] W7 Polish & peluncuran
- [x] W8 Notch sama dengan app, enam tab interaktif, logo baru (sudah di main, diaudit)

## Fase kerja (urut)

### W0. Kerangka Astro + deploy
- Scaffold Astro minimal di `website/` (bukan template contoh yang penuh file).
- Script: `npm run dev`, `npm run build`, `npm run preview`.
- Tambah `website/node_modules` dan `website/dist` ke `.gitignore`.
- `.claude/launch.json` diganti ke `npm run dev` di `website/` (port 4321).
- **Selesai bila**: `npm run build` sukses tanpa warning, halaman kosong "KeyNotch" tampil di `/` dan `/id/`.

### W1. Design system, layout, SEO
- Pindahkan token dari prototipe ke `tokens.css`. Font: system stack (`-apple-system, ...`); jangan load font web.
- Nav: logo, Features (anchor di Home), Download, What's New, Help, LangSwitch, tombol Download.
  Di bawah 900px: menu jadi tombol + panel.
- Footer: GitHub, Privacy, "Made in Indonesia", tahun dinamis. Donasi disembunyikan.
- `Base.astro`: `lang` di `<html>`, canonical, `hreflang` en/id/x-default, OG/Twitter per bahasa, `@astrojs/sitemap`.
- 404 dua bahasa sederhana.
- **Selesai bila**: semua 10 rute ada (konten boleh placeholder), LangSwitch di `/download/` membawa ke `/id/download/` dan sebaliknya.

### W2. Home (port prototipe)
- Pecah prototipe jadi komponen; GSAP & Lenis dari npm, bukan CDN.
- Semua teks lewat `t()`; versi ID ditulis natural, bukan terjemahan kaku.
- Pertahankan urutan bab: Music → Lyrics → HUD → MagSafe → Shelf → Daily → Full screen/Hover Peek → outro.
- **Reduced motion** (`prefers-reduced-motion: reduce`): tanpa pin dan tanpa Lenis; tampilkan bab sebagai kartu
  statis bertumpuk (laptop kecil + notch dalam state final + teks).
- **Mobile < 700px**: pin lebih pendek (≤ 6 layar), teks dalam notch minimal 10px efektif; cek di 390×844.
- Teks klaim fitur: setiap klaim harus ada dasarnya di `Sources/` (lihat "Aturan konten").
- Angka contoh (harga saham, kuota) wajib diberi label "Sample"/"Contoh".
- **Selesai bila**: lolos budget kinerja, tidak ada error console, scroll mulus di MacBook M1 dan iPhone Safari.
- **Verifikasi W2**: Chromium dan WebKit lulus untuk urutan bab, reduced motion, nav, dan viewport 390×844.
  Uji kelancaran di MacBook M1 dan iPhone fisik masih terbuka untuk audit.

### W3. Download
- Kartu unduhan: versi, ukuran, tanggal, SHA-256, syarat (macOS 12+, Apple Silicon & Intel).
  Browser memilih rilis stabil terbaru yang punya DMG dari API GitHub Releases (tanpa token), lalu cache
  `sessionStorage`. Daftar kosong atau API gagal memakai tautan Releases dan pesan fallback.
- **Panduan membuka app (wajib, karena belum dinotarisasi)**, langkah bergambar (ilustrasi HTML/CSS, bukan
  screenshot yang menampilkan UI Apple berhak cipta secara utuh):
  1. Buka `.dmg`, seret KeyNotch ke Applications.
  2. Buka KeyNotch, muncul peringatan, klik Done.
  3. System Settings → Privacy & Security → gulir ke bawah → **Open Anyway** → konfirmasi.
  4. Alternatif Terminal: `xattr -dr com.apple.quarantine /Applications/KeyNotch.app` (tombol salin).
  Catatan: di macOS 15 Sequoia jalan pintas Control-klik → Open sudah tidak berlaku; jangan dijadikan langkah utama.
- Penjelasan jujur kenapa ada peringatan (belum notarisasi Apple, kode sumber tersedia di GitHub, bisa dicek checksum).
- Cara uninstall dan lokasi data lokal (ambil dari kode, lihat W6).
- Bagian Homebrew disembunyikan sampai tap benar-benar ada.

### W4. What's New
- Content collection `changelog`. Tiap entri: versi, tanggal, kelompok New / Improved / Fixed, EN + ID.
- Isi awal: `v1.0.0` disusun dari fitur yang benar-benar ada (README + `git log`), tanggal dikosongkan/"TBA" sampai rilis.
- Link "Lihat di GitHub" per versi.

### W5. Help
- **Izin macOS**: daftar dari kode nyata (grep `NS*UsageDescription` di Info.plist yang dibuat `build.sh`,
  pemakaian EventKit, kamera, mikrofon, Accessibility, Full Disk Access bila ada). Untuk tiap izin: dipakai fitur
  apa, wajib atau opsional, cara memberi/mencabut.
- **Shortcut global**: tabel dari kode (`RegisterEventHotKey` dan monitor key lain). Jangan menulis shortcut dari ingatan.
- **Integrasi opsional** (Claude Code, Codex/9router, WhatsApp, pet): diberi label opsional, cara mengaktifkan, dan
  apa yang terjadi kalau tidak dipasang.
- FAQ (minimal 8): kenapa ada peringatan keamanan, Mac tanpa notch, monitor eksternal, konsumsi CPU/baterai,
  data yang dikirim, cara update, cara uninstall, cara lapor bug.
- Link lapor bug ke GitHub Issues.

### W6. Privacy
- **Daftar endpoint jaringan diambil dari kode** (grep URL/host di `Sources/`), dikelompokkan per fitur, dengan
  keterangan kapan dipanggil (mis. hanya saat tab terbuka) dan data apa yang dikirim.
- Lokasi penyimpanan lokal (UserDefaults suite, Application Support, Keychain) dari kode.
- Pernyataan: tanpa analytics, tanpa akun, tanpa server KeyNotch. Website tidak memakai
  analytics, termasuk Cloudflare Web Analytics.
- Tanggal "terakhir diperbarui".

### W7. Polish & peluncuran
- OG image per bahasa (1200×630), favicon SVG bentuk notch.
- Lighthouse (mobile) ≥ 90 untuk Performance, Accessibility, Best Practices, SEO di semua halaman.
- Cek tautan mati, `robots.txt`, `sitemap-index.xml`.
- Domain custom aktif (langkah user di bawah).
- **Verifikasi W7**: 10 halaman konten lulus Lighthouse mobile lokal dengan skor minimal 93.
  LCP Home EN 0,611 dtk dan ID 0,608 dtk; CLS 0 di semua halaman. Aktivasi domain custom masih menunggu Cloudflare Pages.

## Jalur terpisah (bukan bagian plan ini, tapi Download bergantung padanya)
Packaging rilis app: `AppIcon.icns`, universal binary (`lipo`), `.dmg`, SHA-256, GitHub Release `v1.0.0`,
default setting fitur personal OFF. Buat plan sendiri (`docs/PLAN-release.md`). Website harus tetap benar walau
rilis belum ada (fallback W3).

## Aturan konten
1. Setiap klaim fitur di website harus punya file sumber di `Sources/`. Deskripsi PR mencantumkan tabel
   `klaim → file` untuk teks baru.
2. Tidak menyalin kode, teks, gambar, atau tata letak visual situs lain (termasuk Nusa). Konsep umum boleh.
3. Tidak memakai logo Apple, render/foto produk Apple, atau ikon app pihak ketiga. Kata "MacBook" boleh secara deskriptif.
4. Angka ilustratif selalu berlabel contoh. Tidak ada testimoni atau jumlah unduhan palsu.
5. EN dan ID: kunci kamus identik; tidak ada string hardcode di komponen.

## Budget kinerja
- Home: JS ≤ 80 KB gzip total; halaman lain ≤ 15 KB gzip.
- Tanpa video. Gambar raster ≤ 200 KB per file, format WebP/AVIF.
- LCP < 2,0 s, CLS < 0,05 (Lighthouse mobile).
- Animasi hanya `transform`/`opacity` kecuali morph ukuran notch; tidak ada animasi CSS tak berujung yang jalan di
  luar layar (pause via IntersectionObserver).

## Langkah yang harus user lakukan sendiri (butuh login)
1. Cloudflare Dashboard → Workers & Pages → Create → Pages → Connect to Git → pilih `LuthfiMirza/KeyNotch`.
2. Framework preset **Astro**, Root directory `website`, Build command `npm run build`, Output `dist`.
3. Settings → Builds → **Build watch paths**: include `website/*` (supaya commit app tidak memicu build).
4. Custom domains → tambah `keynotch.luthfimirza.cloud` (CNAME dibuat otomatis karena zona ada di Cloudflare).

## Checklist audit (dikerjakan Claude per fase)
- [ ] `npm ci && npm run build` bersih; tidak ada file di luar `website/` (kecuali `.gitignore`, `launch.json`, docs) yang berubah.
- [ ] Screenshot desktop 1440×900 dan mobile 390×844, EN dan ID.
- [ ] Console bersih; tidak ada request ke CDN pihak ketiga.
- [ ] Paritas kunci `en.ts` vs `id.ts`; tidak ada string hardcode.
- [ ] Klaim fitur dicocokkan ke `Sources/` (sampel acak + semua klaim baru).
- [ ] Endpoint di Privacy cocok dengan hasil grep host di `Sources/`.
- [ ] Shortcut dan izin di Help cocok dengan kode.
- [ ] Reduced motion dan keyboard navigation berfungsi; kontras teks cukup.
- [ ] Budget kinerja terpenuhi (ukuran bundle, Lighthouse).

## Pertanyaan terbuka untuk user
1. Tagline utama: tetap "Your notch, finally useful." / "Notch-mu, akhirnya berguna."?
