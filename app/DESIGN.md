---
name: "SMP Negeri 292 — Portal Absensi Design System"
description: "Sistem desain Royal Sapphire & Gold Crystal Liquid Glass (Light & Dark Mode) untuk Web Desktop, Mobile Web, dan Mobile App Portal Absensi SMP Negeri 292 Jakarta Barat."
source: "https://stitch.google.com/projects/7644382585641549077"
references:
  desktop-navbar: "https://dribbble.com/shots/26361614-Liquid-Glass"
  mobile-tab-navigation: "https://dribbble.com/shots/26298309-Liquid-Glass-UI-Tab-Navigation"
  theme-switcher: "https://dribbble.com/shots/26315882-Liquid-Glass-Theme-Switcher"
---

## 1. Overview & Visual Theme

Design system ini dirancang untuk **Portal Absensi SMP Negeri 292 Jakarta Barat** dengan estetika **Royal Sapphire & Gold Crystal Liquid Glass** yang mendukung **Light Mode** (default siang hari) dan **Dark Mode** secara penuh dengan keselarasan penuh terhadap logo resmi sekolah (**Royal Navy `#02457D`**, **Sovereign Gold `#FCC220`**, **Academic Amber `#F3831C`**).

- **Platform & Adaptasi:**
  - **Web Desktop (`1280px` — Login & Ruang Operator):** Navbar kaca cair mengambang mengikuti referensi `Liquid Glass` (`dribbble.com/shots/26361614-Liquid-Glass`) dan container header atas kanan yang memuat **Logo SMPN 292 + Nama Role + Liquid Glass Theme Switcher**.
  - **Mobile Web & Mobile App (`390px` — Ruang Wali Kelas & Portal Siswa):** Navigasi bawah mengambang mengikuti referensi `Liquid Glass UI Tab Navigation` (`dribbble.com/shots/26298309-Liquid-Glass-UI-Tab-Navigation`) dan tombol ubah tema `Liquid Glass Theme Switcher` (`dribbble.com/shots/26315882-Liquid-Glass-Theme-Switcher`) pada header atas kanan.

---

## 2. Brand Identity & Logo Visibility Rules

Logo resmi **SMP Negeri 292 Jakarta** berbentuk perisai biru tua (`#02457D`) berbingkai oranye (`#F3831C`) dengan burung hantu & bintang emas (`#FCC220`), buku terbuka, dan dua pena.

### Aturan Wadah Logo (`.logo-crest-badge`)
1. **Penggantian Badge Teks `"292"`:** Seluruh placeholder `"292"` diganti dengan aset logo perisai resmi SMP Negeri 292 Jakarta (ekspor PNG/SVG transparan tanpa latar krem `#EDE8E2` dan tanpa ikon lensa di sudut kanan bawah).
2. **Kontras Tinggi di Kedua Tema:**
   - **Light Mode (Porcelain Medallion):** Latar `rgba(255, 255, 255, 0.94)`, border `1px solid rgba(2, 69, 125, 0.14)`, bayangan `0 8px 20px -6px rgba(2, 69, 125, 0.16)` (kontras perisai `9.77:1`).
   - **Dark Mode (Illuminated Pearl Medallion — WAJIB):** Latar `rgba(245, 247, 250, 0.96)` (`#F5F7FA`), border `1.5px solid rgba(252, 194, 32, 0.50)`, *ambient halo* `0 0 22px -2px rgba(96, 178, 255, 0.28)` (kontras perisai `9.10:1`). **Jangan pernah menempelkan perisai `#02457D` langsung di permukaan gelap tanpa medallion terang.**
3. **Skala Ukuran:**
   - **Login Hero (Desktop):** Wadah `80×80px` (logo `64×64px`, `rounded-2xl`).
   - **Header Atas Kanan / Sidebar Desktop:** Wadah `40×40px` – `48×48px` (logo `32×32px` – `38×38px`, `rounded-xl`).
   - **Header Mobile (Web & App):** Wadah `40×40px` (logo `30×30px`, `rounded-xl`).
   - **Batas Minimum Absolut:** Tinggi perisai tidak boleh `< 28px`.

```yaml
brand:
  crest-navy: "#02457D"
  crest-gold: "#FCC220"
  crest-amber: "#F3831C"
  crest-ivory: "#EDE8E2"
  logo-medallion-light-bg: "#FFFFFF"
  logo-medallion-dark-bg: "#F5F7FA"
  logo-medallion-dark-rim: "#FCC220"
```

---

## 3. Color Palette (Light Mode & Dark Mode)

Seluruh pasangan warna terverifikasi **WCAG AA / AAA**. Status absensi (`Hadir`, `Telat`, `Sakit/Izin`, `Alpa`) dipisahkan tegas dari warna brand utama agar tidak menimbulkan ambiguitas.

```yaml
colors:
  light:
    primary: "#02457D"
    on-primary: "#FFFFFF"
    primary-container: "#D6E7FA"
    on-primary-container: "#012B50"
    secondary: "#A65200"
    on-secondary: "#FFFFFF"
    secondary-container: "#FEF0C7"
    on-secondary-container: "#6B3400"
    tertiary: "#0369A1"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#E0F2FE"
    on-tertiary-container: "#0C4A6E"
    success: "#0D7A56"
    on-success: "#FFFFFF"
    success-container: "#D1F7E5"
    on-success-container: "#064E37"
    warning: "#9A6300"
    on-warning: "#FFFFFF"
    warning-container: "#FEF0C3"
    on-warning-container: "#4A2F00"
    error: "#B4232C"
    on-error: "#FFFFFF"
    error-container: "#FEE4E2"
    on-error-container: "#7A1219"
    background: "#F3F6FA"
    on-background: "#0B1F33"
    surface: "#F3F6FA"
    surface-dim: "#DCE4EF"
    surface-bright: "#FFFFFF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F8FAFD"
    surface-container: "#EEF3F9"
    surface-container-high: "#E4ECF5"
    surface-container-highest: "#D7E3F0"
    on-surface: "#0B1F33"
    surface-variant: "#DFE7F1"
    on-surface-variant: "#425469"
    outline: "#6F8299"
    outline-variant: "#C5D2E1"
  dark:
    primary: "#60B2FF"
    on-primary: "#012545"
    primary-container: "#02457D"
    on-primary-container: "#E8F3FF"
    secondary: "#FCC220"
    on-secondary: "#3A2500"
    secondary-container: "#4A3304"
    on-secondary-container: "#FFE394"
    tertiary: "#7DD3FC"
    on-tertiary: "#00344C"
    tertiary-container: "#0C4A6E"
    on-tertiary-container: "#E0F2FE"
    success: "#34D399"
    on-success: "#003826"
    success-container: "#0A4634"
    on-success-container: "#A7F3D0"
    warning: "#FCC220"
    on-warning: "#3D2700"
    warning-container: "#523600"
    on-warning-container: "#FFE394"
    error: "#FDA4AF"
    on-error: "#680619"
    error-container: "#7F1D28"
    on-error-container: "#FFE4E6"
    background: "#071321"
    on-background: "#E8F0FA"
    surface: "#071321"
    surface-dim: "#050D18"
    surface-bright: "#1A324D"
    surface-container-lowest: "#040B14"
    surface-container-low: "#0B1B2E"
    surface-container: "#10243C"
    surface-container-high: "#17304E"
    surface-container-highest: "#203E62"
    on-surface: "#E8F0FA"
    surface-variant: "#273E59"
    on-surface-variant: "#A9BDD4"
    outline: "#6F87A3"
    outline-variant: "#273E59"
```

---

## 4. Typography & Iconography

- **UI & Display Font:** `Belanosima` (`400`, `600`, `700`) untuk seluruh judul, label, tombol, dan teks isi.
- **Monospace / Tabular Font:** `Red Hat Mono` (`400`, `500`, `600`) untuk NIS, NIP, koordinat GPS, jarak geofence, dan stempel waktu `HH:MM WIB`.
- **Icon Set:** `Material Symbols Outlined` (`wght 100..700`, `FILL 0..1`).

```yaml
typography:
  display-lg:
    fontFamily: "Belanosima"
    fontSize: 36px
    fontWeight: 400
    lineHeight: 44px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Belanosima"
    fontSize: 28px
    fontWeight: 400
    lineHeight: 34px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Belanosima"
    fontSize: 24px
    fontWeight: 400
    lineHeight: 32px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Belanosima"
    fontSize: 20px
    fontWeight: 400
    lineHeight: 28px
    letterSpacing: 0px
  title-md:
    fontFamily: "Belanosima"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Belanosima"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Belanosima"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Belanosima"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Belanosima"
    fontSize: 11px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.3px
  mono-sm:
    fontFamily: "Red Hat Mono"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0px
```

---

## 5. Layout, Spacing, Placement & Shapes

### Penempatan Navigasi & Tombol Tema
- **Web Desktop (`1280px` — Ruang Operator & Login):**
  - **Container Atas Kanan (Identity & Theme Cluster):** Berisi **Logo Medallion SMPN 292 (`.logo-crest-badge`) + Nama Role / Identitas (mis. `Operator Utama · SMPN 292`) + Tombol Liquid Glass Theme Switcher (`26315882`)** secara sejajar di sisi kanan header atas (`flex items-center gap-3`).
  - **Desktop Navbar (`.liquid-desktop-nav`):** Sidebar/navbar kaca mengambang dengan indikator lensa cair sesuai referensi `26361614`.
- **Mobile Web & Mobile App (`390px` — Wali Kelas & Siswa):**
  - **Header Atas:** Kiri menampilkan Logo Medallion SMPN 292 (`40×40px`) + Nama & Role; kanan menampilkan **Tombol Liquid Glass Theme Switcher (`26315882`)** berdampingan dengan aksi keluar/profil bila ada.
  - **Bottom Tab Navigation (`.liquid-mobile-tabbar`):** Kapsul kaca cair mengambang (`fixed bottom-4 left-4 right-4`, `safe-area-inset-bottom`) sesuai referensi `26298309`.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 16px
  gutter-lg: 24px
  gutter-xl: 32px
  section: 24px
  page-margin: 20px

rounded:
  sm: 10px
  DEFAULT: 16px
  md: 16px
  lg: 22px
  xl: 28px
  full: 9999px
```

---

## 6. Signature Liquid Glass Navigation & Theme Switcher Specs

Seluruh komponen kaca cair memakai fisika *spring* elastis, tepi kilau *specular highlight*, refraksi latar (`backdrop-filter`), serta fallback ramah aksesibilitas untuk `@media (prefers-reduced-motion: reduce)`.

### A. Desktop Navbar Animation — Ref: [Dribbble 26361614 (Liquid Glass)](https://dribbble.com/shots/26361614-Liquid-Glass)
- **Berlaku untuk:** Navbar Desktop (Ruang Operator Web Desktop).
- **Struktur Visual:**
  - Wadah navbar kaca buram (`backdrop-filter: blur(26px) saturate(170%)`, `rounded-xl` / `rounded-full`).
  - **Active Liquid Lens (`.liquid-nav-pill`):** Kapsul kaca melayang di belakang item aktif dengan gradasi specular atas-bawah dan border kilau tipis:
    - *Light Mode:* `linear-gradient(180deg, rgba(255,255,255,0.92), rgba(214,231,250,0.72))`, border `1px solid rgba(2,69,125,0.22)`, shadow `inset 0 1px 0 #FFFFFF, 0 8px 20px -6px rgba(2,69,125,0.20)`.
    - *Dark Mode:* `linear-gradient(180deg, rgba(96,178,255,0.24), rgba(2,69,125,0.68))`, border `1px solid rgba(96,178,255,0.42)`, shadow `inset 0 1px 0 rgba(232,240,250,0.34), 0 10px 24px -6px rgba(2,69,125,0.50)`.
- **Fisika Animasi:**
  - Saat berpindah item menu (klik atau hover-preview): lensa kaca meluncur ke posisi & ukuran item target dengan kurva *spring* `380ms cubic-bezier(0.34, 1.56, 0.64, 1)`, disertai **efek stretch/morph ringan** (`scaleX(1.06) scaleY(0.96)` di pertengahan gerak lalu kembali `scale(1)`) sehingga terasa seperti tetesan kaca cair.
  - Item aktif: teks berubah ke `primary` (`#02457D` Light / `#E8F3FF` Dark) dan ikon beralih ke `FILL: 1` (`200ms ease`).
  - Item hover: pergeseran mikro `translateX(2px)` (vertikal) atau `translateY(-1px)` (horizontal) + pendar kaca halus.

### B. Mobile Web & App Tab Navigation — Ref: [Dribbble 26298309 (Liquid Glass UI Tab Navigation)](https://dribbble.com/shots/26298309-Liquid-Glass-UI-Tab-Navigation)
- **Berlaku untuk:** Mobile Web & Flutter Mobile App (Ruang Wali Kelas & Portal Siswa).
- **Struktur Visual:**
  - **Floating Glass Dock (`.liquid-pill`):** Kapsul melayang (`height: 64px`, `padding: 6px`, `rounded-full`, `backdrop-filter: blur(28px) saturate(180%)`):
    - *Light Mode:* `rgba(255, 255, 255, 0.78)`, border `1px solid rgba(2, 69, 125, 0.14)`, shadow `inset 0 1px 0 #FFFFFF, 0 14px 34px -8px rgba(2, 69, 125, 0.18)`.
    - *Dark Mode:* `rgba(11, 27, 46, 0.76)`, border `1px solid rgba(96, 178, 255, 0.22)`, shadow `inset 0 1px 0 rgba(232, 240, 250, 0.26), 0 16px 36px -8px rgba(4, 11, 20, 0.78)`.
  - **Refractive Active Bubble (`.liquid-tab-bubble`):** Lensa gelembung kaca cair di dalam dock yang menyelimuti tab aktif (ikon + label) dengan efek kaca cembung (*inner top sheen* + *bottom caustic rim*):
    - *Light Mode:* `linear-gradient(180deg, rgba(255,255,255,0.95), rgba(214,231,250,0.68))`, border `1px solid rgba(2,69,125,0.24)`, shadow `inset 0 1.5px 0 #FFFFFF, 0 6px 16px -4px rgba(2,69,125,0.20)`.
    - *Dark Mode:* `linear-gradient(180deg, rgba(96,178,255,0.28), rgba(2,69,125,0.65))`, border `1px solid rgba(96,178,255,0.48)`, shadow `inset 0 1.5px 0 rgba(232,240,250,0.40), 0 6px 20px -4px rgba(2,69,125,0.55)`.
- **Fisika Animasi (Web & Flutter Parity):**
  - Perpindahan tab menggeser gelembung kaca secara elastis (`400ms cubic-bezier(0.34, 1.56, 0.64, 1)` di CSS / `SpringDescription(mass: 1, stiffness: 280, damping: 22)` di Flutter).
  - Selama transisi, gelembung memanjang elastis ke arah gerak (*liquid drag stretch* `scaleX(1.12) scaleY(0.92)`) lalu memantul halus saat mengunci pada tab tujuan.
  - Ikon & label tab aktif membesar ringan (`scale(1.05)`), beralih ke `FILL: 1`, dan memunculkan aksen warna `primary` (`#02457D` Light / `#60B2FF` Dark).

### C. Light / Dark Theme Switcher Button — Ref: [Dribbble 26315882 (Liquid Glass Theme Switcher)](https://dribbble.com/shots/26315882-Liquid-Glass-Theme-Switcher)
- **Penempatan:**
  - **Desktop:** Container atas kanan, berdampingan langsung dengan **Logo Medallion SMPN 292** dan **nama Role**.
  - **Mobile Web & App:** Header atas kanan, sejajar dengan Logo Medallion dan identitas pengguna.
- **Struktur Visual (`.theme-switcher`):**
  - **Track Kapsul Kaca (`62×34px`, `padding: 3px`, `rounded-full`):**
    - *Light Mode:* Kaca siang transparan bersemu langit-porselen (`linear-gradient(135deg, rgba(255,255,255,0.82), rgba(214,231,250,0.68))`), border `1px solid rgba(2,69,125,0.18)`, *inner depth* `inset 0 2px 4px rgba(2,69,125,0.10), inset 0 -1px 0 rgba(255,255,255,0.92)`.
    - *Dark Mode:* Kaca malam sapphire dalam (`linear-gradient(135deg, rgba(7,19,33,0.82), rgba(2,69,125,0.58))`), border `1px solid rgba(96,178,255,0.34)`, *inner depth* `inset 0 2px 5px rgba(0,0,0,0.45), inset 0 -1px 0 rgba(232,240,250,0.20)`.
  - **Liquid Glass Thumb (`26×26px`, `rounded-full`):**
    - *Light Mode (posisi kiri, `translateX(0)`):* Lensa kaca putih-emas hangat (`linear-gradient(145deg, #FFFFFF, rgba(254,240,199,0.92))`), border `1px solid rgba(252,194,32,0.55)`, glow `0 4px 12px rgba(243,131,28,0.28)`. Ikon matahari aktif (`light_mode`) berwarna `#F3831C` / `#A65200`.
    - *Dark Mode (posisi kanan, `translateX(28px)`):* Lensa kaca sapphire-perak (`linear-gradient(145deg, rgba(96,178,255,0.45), rgba(2,69,125,0.92))`), border `1px solid rgba(96,178,255,0.65)`, glow `0 4px 14px rgba(96,178,255,0.42)`. Ikon bulan aktif (`dark_mode`) berwarna `#FCC220` / `#E8F3FF`.
- **Fisika Animasi:**
  - Klik/tap memicu luncuran *spring* `380ms cubic-bezier(0.34, 1.56, 0.64, 1)` pada thumb disertai kompresi elastis singkat (*press squeeze* `scaleX(1.14) scaleY(0.90)` saat ditekan).
  - Ikon matahari & bulan melakukan transisi rotasi + skala (`rotate(-35deg) scale(0.75)` → `rotate(0deg) scale(1)`, `300ms ease-out`).
  - Latar halaman dan seluruh permukaan kaca ikut bertransisi halus `280ms ease` tanpa kedipan (*no flicker*), dengan status tersimpan di penyimpanan lokal (`localStorage` / `SharedPreferences`).

```yaml
motion:
  state-change:
    duration: 120ms
    timingFunction: ease-out
  surface-enter:
    duration: 220ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
  theme-transition:
    duration: 280ms
    timingFunction: ease
  liquid-desktop-nav:
    duration: 380ms
    timingFunction: cubic-bezier(0.34, 1.56, 0.64, 1)
  liquid-mobile-tab:
    duration: 400ms
    timingFunction: cubic-bezier(0.34, 1.56, 0.64, 1)
  liquid-theme-switcher:
    duration: 380ms
    timingFunction: cubic-bezier(0.34, 1.56, 0.64, 1)
```

---

## 7. Elevation, Depth & Ambient Glow

- **Light Mode Ambient Glow:**
  - `radial-gradient(circle at 12% 14%, rgba(2, 69, 125, 0.09) 0%, transparent 44%)`
  - `radial-gradient(circle at 88% 82%, rgba(252, 194, 32, 0.14) 0%, transparent 46%)`
  - `radial-gradient(circle at 52% 45%, rgba(56, 189, 248, 0.08) 0%, transparent 50%)`
- **Dark Mode Ambient Glow:**
  - `radial-gradient(circle at 12% 14%, rgba(2, 69, 125, 0.45) 0%, transparent 46%)`
  - `radial-gradient(circle at 88% 82%, rgba(96, 178, 255, 0.16) 0%, transparent 48%)`
  - `radial-gradient(circle at 52% 45%, rgba(252, 194, 32, 0.09) 0%, transparent 50%)`

| Kelas Permukaan | Blur & Saturate | Opasitas (Light / Dark) | Specular Rim & Shadow |
| :--- | :--- | :--- | :--- |
| `.logo-crest-badge` | `blur(12px)` | `#FFFFFF` (`94%`) / `#F5F7FA` (`96%`) | Light: border `rgba(2,69,125,0.14)` · Dark: rim emas `rgba(252,194,32,0.50)` + halo biru |
| `.liquid-glass` | `blur(26px) saturate(165%)` | `surface-container-low/80` / `surface-container/60` | Top specular highlight + soft sapphire depth shadow |
| `.liquid-chip` | `blur(18px) saturate(155%)` | `primary-container/75` / `primary-container/65` | Crisp inner highlight + compact glass lift |
| `.liquid-cta` | Solid fill + specular rim | `#02457D` (Light) · `#02457D` / `#60B2FF` (Dark) | Specular top rim + tinted primary glow shadow |

---

## 8. Core Component Specifications

1. **Badge (`components/badge.html`):** `badge-success` (`Hadir`), `badge-warning` (`Telat` / `Menunggu`), `badge-info` (`Sakit` / `Izin`), `badge-error` (`Alpa` / `Ditolak`), `badge-neutral` (`Belum Absen`), `badge-brand` (peran bernuansa emas-amber), `badge-numeric`, `badge-dot`.
2. **Button (`components/button.html`):** `button-primary` (`rounded-md`), `button-primary-pill` (`rounded-full` + `.liquid-cta`), `button-secondary`, `button-destructive`, `button-icon` (`40×40px` bulat), `button-with-icon`.
3. **Card (`components/card.html`):** `card-elevated`, `card-action`, `card-interactive` dengan permukaan `.liquid-glass` (`rounded-lg` / `rounded-xl`).
4. **Input Field (`components/input-field.html`):** `input-field-text`, `input-field-icon` (`rounded-md`, focus border `primary`).
5. **Modal (`components/modal.html`):** `modal-standard` (`max-w-md rounded-xl`, `.liquid-glass`, header `headline-md`, aksi `Batal` + `Simpan`).
6. **Tabs (`components/tabs.html`):** `tabs-horizontal` & `tabs-with-icon` (garis aktif `border-b-2 border-primary`).

---

## 9. Voice & Content Strategy

- **Nada bicara:** Jelas, ringkas, formal-ramah khas lingkungan sekolah Indonesia.
- **Kapitalisasi:** *Sentence case* untuk judul halaman, label input, dan pesan kosong; *Title Case* untuk nama instansi (`SMP Negeri 292 Jakarta Barat`) dan status resmi (`Hadir`, `Telat`, `Sakit`, `Izin`, `Alpa`, `Belum Absen`).
- **Label aksi:** Spesifik (`Masuk`, `Simpan konfigurasi`, `Absen dengan GPS`, `Ajukan dengan foto`, `Ekspor Excel (Maks 31 Hari)`).
- **Format tanggal & waktu:** Bahasa Indonesia (`Jumat, 25 Desember 2026` / `25 Des 2026`) dan `HH:MM WIB` dalam `Red Hat Mono`.

---

## 10. Screen Inventory (48 Layar · Light & Dark Mode)

| Kelompok | Viewport | Layar (Light Mode / Dark Mode) | Navbar & Theme Switcher |
| :--- | :--- | :--- | :--- |
| **01 · Autentikasi** | Desktop `1280×1024` | Login Portal Absensi (`05.1` / `01`) | Logo Hero `80×80px` + Theme Switcher `26315882` kanan atas |
| **02 · Ruang Operator** | Desktop `1280×1056` | Data Lokasi GPS, Monitoring Sekolah, Kelola Akun, Modal Tambah Akun, Siswa & Device, Hari Libur, Modal Tambah Hari Libur, Konfigurasi Geofence, Audit Log (`05.2.1–05.2.9` / `02.1–02.9`) | Navbar Desktop `26361614` + Container atas kanan: Logo + Nama Role + Theme Switcher `26315882` |
| **03 · Ruang Wali Kelas** | Mobile `390×884` | Antrean Foto, Dasbor Kelas, Modal Ekspor Excel, Pengajuan Sakit & Izin, Laporan Kendala, Data Lokasi GPS (`05.3.1–05.3.6` / `03.1–03.6`) | Tab Navigation `26298309` + Theme Switcher `26315882` kanan atas |
| **04 · Portal Siswa** | Mobile `390×884` | Beranda, Absen dengan GPS, Ajukan dengan Foto, Riwayat Absensi, Profil & Layanan, Pengajuan Sakit & Izin, Laporkan Kendala, Peta Pengalaman (`05.4–05.4.8` / `04.1–04.7` + `24`) | Tab Navigation `26298309` + Theme Switcher `26315882` kanan atas |
