# Spesifikasi Redesign UI: Emerald Liquid Glass (v5, Setelah Review Kode)

**Proyek:** Sistem Absensi Online SMPN 292 Jakarta Barat (`absensi_smpn292`)
**Stack:** Flutter **3.27.4** (Dart 3.6.2; di-pin di CI), `flutter_riverpod ^2.6.1`, `go_router ^14.6.2`
**Dependency relevan:** `flutter_map ^7.0.2` (tile OSM), `camera ^0.11.0+2`, `geolocator`, `file_picker`, `url_launcher`
**Workspace:** folder `app\`. Path kode ditulis `lib\...`. Dokumen ini ada di `docs\`.
**Tujuan:** hanya mengubah **gaya** elemen yang sudah ada menjadi dark emerald liquid glass. Logika, provider, rute, model, dan API tidak berubah. **Jangan menambah elemen atau fitur baru** (lihat 0.1).

---

## Perubahan v4 → v5 (dari review kode terhadap v4)

| # | Temuan review | Keputusan di v5 |
|---|---|---|
| 1 | Blur pada kartu di konten yang bergulir dihitung ulang tiap frame; tanpa `extendBody`, blur hanya mengaburkan gradien statis (hampir tanpa efek visual) | **Kebijakan blur diubah (0.2):** kartu, navbar, dan sidebar memakai kaca **tanpa blur** (`blur: 0`). Blur nyata hanya untuk bottom sheet. Satu konstanta (`kCardBlur`) bisa dinaikkan nanti setelah diuji di perangkat |
| 2 | Larangan "kaca di dalam ListView" bertabrakan dengan kartu tunggal di dalam `ListView(children:)` | Larangan diperjelas: yang dilarang hanya `BackdropFilter`; kaca tanpa blur boleh di mana saja |
| 3 | Beberapa elemen di Bagian 3–5 tidak ada di kode (shutter di atas kamera, area unggah di kendala, badge jam masuk, pratinjau surat, kartu metrik total, header kelas baru) | Aturan baru 0.1: hanya restyle elemen yang ada. Instruksi elemen fiktif dihapus |
| 4 | `siswa_shell`, `wali_shell`, `admin_antrean_foto_screen` mengimpor `app_theme` hanya untuk `pageBg` → warning `unused_import` menggagalkan CI | Wajib hapus impor (0.3, Bagian 3–5) |
| 5 | Konstanta harus `static const` literal (dipakai di default parameter dan banyak `const`) | Aturan const (0.3) |
| 6 | `absensi_screen:121` mengisi pill hero dengan `forestSidebarActive` → pill `BELUM_ABSEN` tetap hijau | Ditambahkan di Bagian 3 dan Lampiran A |
| 7 | Dua chip `Colors.white` berteks `textPrimary` (pengajuan_foto:400, verifikasi_foto:366) → putih di atas putih | Ditambahkan di Lampiran A |
| 8 | Teks putih di atas emerald `#10B981` kontrasnya ±2,5:1 | Teks gelap di atas emerald (1.2, 1.4) |
| 9 | Glow otomatis bentrok dengan aturan satu glow per layar | Parameter `glow` (default `true`); daftar memakai `glow: false` |
| 10 | Halaman yang di-push kini transparan; saat transisi halaman di bawahnya bisa tembus | Uji di gerbang Tahap 1; fallback tersedia (Lampiran B) |
| 11 | Beberapa klaim keliru di v4: tombol (tidak semua lewat Primary/Secondary), `ListView.builder` (ada 5), 14 string status (bukan 9), dropdown 8 (bukan 31), `SmpnCard` 30 (bukan ±35), bottom sheet 2 (bukan 3), dialog master_data 2 (bukan 4), "frame ganda", contoh jam/countdown | Semua dikoreksi (Lampiran A) |
| 12 | `SegmentedButton`, `ChoiceChip`, `Tooltip`, `showDatePicker` bergantung warna skema M3 yang belum diatur | Ditambahkan ke tema (1.2) |
| 13 | Notasi bukan Dart (`padding: 24`, `ClipRRect(20)`, `border: cardBorder`) | Semua potongan kode ditulis dalam Dart yang valid |
| 14 | `tabBarTheme` tidak berlaku karena `master_data:338` mengatur warna langsung | Sesuaikan warna langsung (Bagian 5) |
| 15 | `SecondaryActionButton` hanya punya `textColor`; `SmpnCard` mengabaikan `borderColor` di cabang kaca | Parameter ditambah (1.4) |

> **Revisi setelah Tahap 1:** semua `.a(x)` pada dokumen ini diganti `.withValues(alpha: x)` karena `Color.a` adalah getter bawaan Flutter 3.27.4 (extension bernama `a` tidak berfungsi). Tabel di atas tetap 15 baris.

---

## 0. Aturan Wajib

### 0.1 Lingkup
- Ubah **gaya** (warna, kaca, border, bayangan, radius) elemen yang **sudah ada**. Jangan menambah widget, fitur, teks, tombol, atau layout baru. Jika instruksi tampak meminta elemen yang tidak ada di layar, **lewati dan laporkan**.
- Jangan mengubah logika, callback, `mounted` check, urutan navigasi, penanganan error, provider, rute, model, atau API.

### 0.2 Kebijakan Blur dan Performa
1. **Kaca tanpa blur adalah default.** `LiquidGlassBox` memakai gradien putih tipis + border 1px + `Container` biasa (`blur` default = `kCardBlur` = `0`). Boleh dipakai di mana saja, termasuk di dalam `ListView`.
2. **`BackdropFilter` hanya untuk bottom sheet** (`kOverlayBlur` = 22). **Dilarang** di kartu, navbar, sidebar, `MobileFrameWrapper`, daftar, di atas `flutter_map`, dan di atas `CameraPreview`. Alasannya: tidak ada konten di belakang kartu selain gradien statis (efek visual hampir nol), tetapi biayanya dibayar tiap frame, apalagi di HP Android menengah ke bawah.
3. Peta (`flutter_map`) dan `CameraPreview` hanya dipotong radius dengan border; tidak ada kaca berblur di atasnya.
4. Bayangan/glow dengan `blurRadius` besar jangan diulang untuk setiap item daftar (pakai `glow: false`).
5. Jika nanti ingin blur nyata, ubah satu konstanta (`kCardBlur`) setelah diuji di perangkat. Itu bukan bagian tugas ini.

### 0.3 Keamanan Kompilasi (CI = Flutter 3.27.4, `flutter analyze --no-fatal-infos`)
- Info tidak menggagalkan build; **warning dan error menggagalkan**. Setelah mengganti `AppTheme.pageBg`, `forestDark`, dsb., **hapus impor dan variabel yang menjadi tidak terpakai**. Khusus: `siswa_shell.dart` (impor di baris 3), `wali_shell.dart` (baris 4), dan `admin_antrean_foto_screen.dart` (baris 4) hanya memakai `AppTheme` untuk `pageBg`; hapus impor `app_theme.dart` jika tidak ada pemakaian lain.
- `test\widget_test.dart` memuat `AbsensiApp` dan mengecek `MaterialApp`. Jangan ubah nama/konstruktor `AbsensiApp`.
- **Aturan const:** semua konstanta `AppTheme` tetap `static const` dengan literal `Color(0x...)` (dipakai sebagai default parameter dan di banyak `const StatusPill`, `const BoxDecoration`, `const TextStyle`, `const BorderSide`). `Color.withValues` dan `BorderRadius.circular` **tidak const**. Jika kode baru memakainya di dalam konteks `const`, hapus `const` pada induknya, atau pakai literal `Color(0x...)` / `BorderRadius.all(Radius.circular(n))`.
- Gunakan hanya API yang ada di Flutter 3.27.4. Tipe tema yang dipakai: `DialogThemeData`, `TabBarThemeData`, `DatePickerThemeData`, `TimePickerThemeData`, `SegmentedButtonThemeData`, `TooltipThemeData`, `ChipThemeData`, `SnackBarThemeData`, `BottomSheetThemeData`, `PopupMenuThemeData`. Jika ragu soal suatu API, **berhenti dan tanya**.
- `Color.withValues(alpha:)` aman di 3.27.4; pakai langsung. **Jangan** membuat extension `Color.a(...)`: `Color.a` adalah getter bawaan di 3.27.4 sehingga extension tidak akan pernah terpanggil dan menimbulkan error `invocation_of_non_function_expression`.
- **Dilarang menyentuh:** `pubspec.yaml`, `build_web.sh`, `vercel.json`, `lib\models\`, `lib\core\network\`, `lib\core\auth\`, `lib\core\services\`, `lib\core\routing\`, `lib\core\config\`.
- Pertahankan nama kelas, konstanta/static method `AppTheme` (termasuk `AppTheme.light()`), dan parameter publik widget yang ada.
- **Dilarang** menambah dependency baru.
- `change_password_screen.dart` sudah dikeluarkan dari branch; abaikan semua rujukannya.

### 0.4 Pola Shell Nyata
`SiswaShell` dan `WaliShell` adalah `ConsumerStatefulWidget` dengan `_index` dan daftar `pages`; `OperatorShell` mengirim `items` ke `DesktopSidebarShell` yang memilih `items[activeIndex]`. `DesktopSidebarShell` juga dipakai `AdminAntreanFotoScreen` pada lebar ≥ 900. Navbar bawah dan sidebar ada di `lib\core\widgets\smpn_widgets.dart` (`FigmaBottomNav`, `DesktopSidebarShell`), bukan di file shell. Semua `Scaffold` memakai `backgroundColor: Colors.transparent`. Jangan mengubah `_index`/`pages`/`items` dan router. Tanpa `extendBody`; navbar tetap di slot `bottomNavigationBar`.

---

## 1. Tahap 1: Fondasi (`core\`, `main.dart`)

### 1.1 `lib\core\widgets\liquid_glass.dart` (File Baru)
```dart
const double kCardBlur = 0;      // kaca kartu/navbar/sidebar: tanpa blur
const double kOverlayBlur = 22;  // hanya bottom sheet
```
Jangan membuat extension pada `Color` bernama `a`, `r`, `g`, atau `b`: di Flutter 3.27.4 keempatnya sudah menjadi getter bawaan (`double`) dan membayangi extension. Pakai `.withValues(alpha: ...)` langsung.
**`LiquidAppWrapper`** (opak, `Stack`): (1) `Container` penuh dengan `LinearGradient` (`begin: Alignment.topLeft`, `end: Alignment.bottomRight`) `Color(0xFF04130E)` → `Color(0xFF0A2920)` → `Color(0xFF0E3B2E)`; (2) orb kiri atas diameter 380 di `Positioned(top: -140, left: -140)`, `RadialGradient` dari `Color(0xFF10B981)` alpha 0.24 ke transparan; (3) orb kanan bawah diameter 340 di `Positioned(bottom: -120, right: -120)`, dari `Color(0xFF34D399)` alpha 0.16 ke transparan; orb dibungkus `IgnorePointer`; (4) `child`.

**`LiquidGlassBox`:**
```dart
const LiquidGlassBox({
  super.key,
  required this.child,
  this.borderRadius = 20,
  this.blur = kCardBlur,
  this.padding,
  this.margin,
  this.tint,          // Color? aksen gradien
  this.borderColor,   // default AppTheme.cardBorder
  this.width,
  this.height,
  this.constraints,   // BoxConstraints?
});
```
- Bila `blur <= 0`: `Container(margin, width, height, constraints, padding, clipBehavior: Clip.antiAlias, decoration: ...)` saja, **tanpa** `BackdropFilter`.
- Bila `blur > 0`: `Container(margin)` → `ClipRRect(borderRadius: BorderRadius.circular(borderRadius))` → `BackdropFilter(filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur))` → `Container(padding, decoration)`.
- `decoration`: gradien putih alpha 0.14 → 0.05 (`topLeft` → `bottomRight`); jika `tint` ada, jadikan warna awal gradien; `border: Border.all(color: borderColor ?? AppTheme.cardBorder)`; `borderRadius: BorderRadius.circular(borderRadius)`.

### 1.2 `lib\core\theme\app_theme.dart`
`AppTheme.light()` **tetap bernama `light()`** (dipakai `main.dart`) tetapi mengembalikan tema gelap. Tambahkan komentar: `/// Nama dipertahankan demi kompatibilitas; mengembalikan tema Emerald Liquid Glass (gelap).`

**Konstanta (22 nilai; tetap `static const` literal):**

| Konstanta | Lama | Baru |
|---|---|---|
| `forestDark` | `0xFF13382B` | `Color(0xFF061A14)` |
| `forestSidebarActive` | `0xFF285243` | `Color(0x3310B981)` |
| `emeraldPrimary` | `0xFF146C53` | `Color(0xFF10B981)` |
| `pageBg` | `0xFFF6F9F7` | `Color(0xFF071E17)` |
| `webOuterBg` | `0xFFEDF2EF` | `Color(0xFF04120E)` |
| `cardBg` | `0xFFFFFFFF` | `Color(0x1AFFFFFF)` |
| `cardBorder` | `0xFFE3EAE6` | `Color(0x33FFFFFF)` |
| `inputBorder` | `0xFFDCE4E0` | `Color(0x2EFFFFFF)` |
| `sageSoft` | `0xFFE5F0EA` | `Color(0x2910B981)` |
| `detailPanelBg` | `0xFFE8F1EC` | `Color(0x1A10B981)` |
| `oliveSoft` | `0xFFE8EFE2` | `Color(0x1FA3E635)` |
| `mutedSurface` | `0xFFEBF0ED` | `Color(0x14FFFFFF)` |
| `rowHighlight` | `0xFFF3F6F4` | `Color(0x12FFFFFF)` |
| `amberSoft` | `0xFFFDF0D5` | `Color(0x33F59E0B)` |
| `amberText` | `0xFF8C5B0A` | `Color(0xFFFCD34D)` |
| `roseSoft` | `0xFFFCE6E4` | `Color(0x33EF4444)` |
| `roseText` | `0xFF9F2D27` | `Color(0xFFFCA5A5)` |
| `infoBlueSoft` | `0xFFE4F0F8` | `Color(0x3338BDF8)` |
| `infoBlueText` | `0xFF0E5A8A` | `Color(0xFF7DD3FC)` |
| `textPrimary` | `0xFF13382B` | `Color(0xFFF8FAFC)` |
| `textMuted` | `0xFF697772` | `Color(0xFF94A3B8)` |
| `navDotInactive` | `0xFFC5CFCB` | `Color(0x59FFFFFF)` |

**Tambahan (konstanta baru):** `dialogBg = Color(0xFF0C2B22)`, `successSnackBg = Color(0xFF0F3D2E)`, `errorSnackBg = Color(0xFF3F1515)`, `onEmerald = Color(0xFF04120E)` (teks gelap di atas emerald; kontras ±7:1, sedangkan putih di atas `#10B981` hanya ±2,5:1).

**Status** (`statusColor`, `statusBgColor`; `statusLabel` tidak berubah). Metode menangani **14 string**, dibandingkan `toUpperCase()`:

| Status | `statusBgColor` | `statusColor` |
|---|---|---|
| `HADIR`, `APPROVED`, `DISETUJUI`, `DITINDAKLANJUTI` | `Color(0x2910B981)` | `Color(0xFF34D399)` |
| `TELAT`, `PENDING`, `MENUNGGU`, `BARU` | `Color(0x33F59E0B)` | `Color(0xFFFCD34D)` |
| `SAKIT`, `IZIN` | `Color(0x3338BDF8)` | `Color(0xFF7DD3FC)` |
| `ALPA`, `REJECTED`, `DITOLAK` | `Color(0x33EF4444)` | `Color(0xFFFCA5A5)` |
| `BELUM_ABSEN` | `Color(0x29FFFFFF)` (±16%) | `Colors.white` |
| lainnya | `mutedSurface` | `textMuted` |

> **Perangkap:** kode lama mengembalikan `forestSidebarActive` untuk `BELUM_ABSEN`. Nilai itu kini hijau transparan, jadi harus diganti `Color(0x29FFFFFF)`. `StatusPill` untuk status ini diberi border putih alpha 0.4.

**`ThemeData`** (di `light()`):
- `useMaterial3: true`; `colorScheme: ColorScheme.fromSeed(seedColor: emeraldPrimary, brightness: Brightness.dark).copyWith(primary: emeraldPrimary, onPrimary: onEmerald, secondary: Color(0xFF34D399), surface: dialogBg, onSurface: textPrimary, error: roseText)`.
- `scaffoldBackgroundColor: Colors.transparent`. `canvasColor: dialogBg` (menu `DropdownButton`/`DropdownButtonFormField` memakai `canvasColor`; ini menggantikan perubahan per-dropdown).
- `appBarTheme`: `backgroundColor: Colors.transparent`, `elevation: 0`, `scrolledUnderElevation: 0`, `foregroundColor: textPrimary`.
- `dialogTheme: DialogThemeData(backgroundColor: dialogBg, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: cardBorder)), titleTextStyle/contentTextStyle berwarna textPrimary)`.
- `bottomSheetTheme: BottomSheetThemeData(backgroundColor: Colors.transparent, modalBackgroundColor: Colors.transparent)`.
- `snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: successSnackBg, contentTextStyle putih, shape radius 14 + border emeraldPrimary)`.
- `popupMenuTheme: PopupMenuThemeData(color: dialogBg)`; `datePickerTheme`/`timePickerTheme`: ikut skema gelap; `tabBarTheme: TabBarThemeData(indicatorColor: emeraldPrimary, labelColor: textPrimary, unselectedLabelColor: textMuted)`.
- `chipTheme: ChipThemeData(backgroundColor: Colors.white.withValues(alpha: 0.08), side: BorderSide(color: cardBorder), labelStyle textPrimary, selectedColor: emeraldPrimary.withValues(alpha: 0.25))`.
- `segmentedButtonTheme: SegmentedButtonThemeData(style: ButtonStyle(...))`: terpilih berlatar `emeraldPrimary.withValues(alpha: 0.25)` + teks `textPrimary`; tidak terpilih transparan + teks `textMuted`; border `cardBorder`.
- `tooltipTheme: TooltipThemeData(decoration: BoxDecoration(color: dialogBg, borderRadius: ...), textStyle putih)`.
- `floatingActionButtonTheme`: `backgroundColor: emeraldPrimary`, `foregroundColor: onEmerald`.
- `inputDecorationTheme`: `filled: true`, `fillColor: Colors.white.withValues(alpha: 0.08)`, radius **14**, border `inputBorder`, border fokus `emeraldPrimary` 1.5, hint/label `textMuted`.
- `filledButtonTheme`: `backgroundColor: emeraldPrimary`, `foregroundColor: onEmerald`; pertahankan `minimumSize` dan radius 12. `outlinedButtonTheme`: `backgroundColor: Colors.white.withValues(alpha: 0.06)`, `foregroundColor: emeraldPrimary`, `side: BorderSide(color: cardBorder)`.
- Pertahankan `textTheme` dan `pageTransitionsTheme` yang ada.

### 1.3 `lib\main.dart`
`builder: (context, child) => LiquidAppWrapper(child: child ?? const SizedBox.shrink())` pada `MaterialApp.router`. Tidak ada perubahan lain.

### 1.4 `lib\core\widgets\smpn_widgets.dart`
- **`StatusPill`:** bentuk tetap; jika `fg == Colors.white`, tambahkan `border: Border.all(color: Colors.white.withValues(alpha: 0.4))`.
- **`SmpnCard`:** tambahkan `final bool glass;` (default `false`). `glass == false`: pertahankan `Container` (default `color` kini `cardBg`, border `cardBorder`, radius 16). `glass == true`: render `LiquidGlassBox(borderRadius: radius, padding: padding, tint: ...)` (tanpa blur). Teruskan `borderColor` pada kedua cabang. Parameter lama (`padding`, `color`, `borderColor`, `radius`, `onTap`) tidak dihapus; `onTap` tetap `InkWell`. Baris daftar memakai `SmpnCard` standar (satu gaya "baris ringan").
- **`PrimaryActionButton`:** tambahkan `final bool glow;` (default `true`). Bila `glow && onPressed != null && !loading`, bungkus dengan `DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Color(0xFF10B981).withValues(alpha: 0.45), blurRadius: 24, offset: Offset(0, 8))]))`. Teks dan spinner memakai `AppTheme.onEmerald` (periksa style eksplisit di dalam widget, bukan hanya tema).
- **`SecondaryActionButton`:** tambahkan parameter opsional `backgroundColor` dan `borderColor` (default `null` = perilaku lama sesuai tema). Dipakai untuk tombol **Tolak**.
- **`FigmaPageHeader`:** tidak berubah.
- **`MobileFrameWrapper`:** latar luar `Colors.transparent`; bingkai (baris ±361, `color: AppTheme.pageBg`) → `Colors.white.withValues(alpha: 0.04)`, border `cardBorder`, bayangan `Colors.black.withValues(alpha: 0.35)` blur 32 offset `Offset(0, 12)`, `clipBehavior: Clip.antiAlias`, **tanpa blur**.
- **`FigmaBottomNav`** (dipakai `SiswaShell`, `WaliShell`, dan cabang mobile `DesktopSidebarShell`): pertahankan API (`currentIndex`, `labels`, `onTap`) dan desain titik + label. Bungkus: `SafeArea(top: false)` → `Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 12))` → `LiquidGlassBox(borderRadius: 28, padding: EdgeInsets.symmetric(vertical: 10))` berisi `Row` item yang sama. Titik aktif `emeraldPrimary` dengan `boxShadow` emerald alpha 0.6 blur 8; titik tidak aktif `navDotInactive`; label aktif `emeraldPrimary` `w700`, tidak aktif `textMuted`.
- **`DesktopSidebarShell`:**
  - Desktop (`≥ 900`): `Scaffold(backgroundColor: Colors.transparent)` (baris ±468); sidebar dalam `Padding(padding: EdgeInsets.all(12))` → `SizedBox(width: 240)` → `LiquidGlassBox(borderRadius: 24, padding: EdgeInsets.symmetric(horizontal: 16, vertical: 28))` dengan isi yang sama (judul `SMP NEGERI 292`, menu, `Keluar`). Item aktif: `color: forestSidebarActive` + `Border.all(color: emeraldPrimary.withValues(alpha: 0.6))` radius 12; teks aktif putih, tidak aktif `Colors.white.withValues(alpha: 0.78)`.
  - Header 64 px: ganti `Colors.white` menjadi `Colors.transparent` dengan border bawah `cardBorder`; badge nama pengguna berupa kapsul `Colors.white.withValues(alpha: 0.08)` + border `cardBorder`, teks `textPrimary`.
  - Mobile: `Scaffold(backgroundColor: Colors.transparent)` (baris ±586), `AppBar` transparan (dari tema), `FigmaBottomNav` hanya bila `menuLabels.length > 1` (seperti sekarang). **Tidak ada `Drawer` baru.**

**Kriteria selesai Tahap 1 (gerbang):**
1. `flutter analyze --no-fatal-infos` = 1 info (baseline), 0 warning, 0 error; `flutter test` lulus.
2. Aplikasi berjalan di Chrome: gradien + orb terlihat, teks terbaca di Login, Siswa, Wali, Operator.
3. **Uji transisi:** buka halaman yang di-push (mis. detail riwayat, /siswa/foto) dan perhatikan apakah halaman di bawahnya tembus saat animasi. Catat hasilnya (lihat Lampiran B).

---

## 2. Tahap 2: Autentikasi, Sheet, Dialog, Snackbar

### 2.1 `lib\features\auth\login_screen.dart`
- `Scaffold` (baris ±248/249) → `backgroundColor: Colors.transparent`.
- Kartu login: pertahankan `ConstrainedBox(maxWidth: 380)` yang sudah ada (baris ±255); isinya dibungkus **satu** `LiquidGlassBox(borderRadius: 28, padding: EdgeInsets.all(24))`. Banner `forestDark` (baris ±266) → `LiquidGlassBox`/`Container` dengan `tint` emerald alpha 0.25; teks putih tetap.
- `_openDemoPicker` (baris ±124): `showModalBottomSheet(backgroundColor: Colors.transparent, isScrollControlled: true)`; isi dibungkus `LiquidGlassBox(blur: kOverlayBlur, borderRadius: 28)`. Baris 126: latar putih diganti transparan. `ActionChip` (baris ±204): `backgroundColor: Colors.transparent`, `side: BorderSide(color: AppTheme.cardBorder)`.
- Tombol Masuk = `PrimaryActionButton` (glow otomatis); tombol Unduh APK = `SecondaryActionButton` (kaca otomatis; logika `launchUrl` tidak diubah).

### 2.2 Bottom sheet lain
`absensi_screen.dart` (baris ±52–54): latar putih → transparan; isi dibungkus `LiquidGlassBox(blur: kOverlayBlur, borderRadius: 20)`.

### 2.3 Dialog (5 `AlertDialog`: dashboard_kelas 1, verifikasi_izin 1, kendala_kelas 1, master_data 2)
Tidak dibungkus manual; cukup dari `dialogTheme`. Periksa teks, `TextField`, dan dropdown di dalamnya terbaca.

### 2.4 Snackbar (19 pemanggilan `SnackBar(`)
Buat `lib\core\widgets\app_snackbar.dart` berisi `showAppSnackBar(BuildContext context, String message, {bool isError = false})`: sukses memakai `successSnackBg` + border `emeraldPrimary`; error memakai `errorSnackBg` + border `roseText`. Ganti pemanggilan; yang berada di blok `catch` memakai `isError: true`. Pesan dan `mounted` check tidak berubah. Jika dilewati, semua snackbar tampil dengan gaya sukses (dari tema).

---

## 3. Tahap 3: Siswa (`lib\features\siswa\`)

| File | Pekerjaan (hanya restyle elemen yang ada) |
|---|---|
| `siswa_shell.dart` | `Scaffold` (baris ±42) transparan; **hapus impor `app_theme.dart`** bila tidak terpakai |
| `absensi_screen.dart` | Hero (`forestDark`, baris ±236) → `LiquidGlassBox(tint: Color(0xFF10B981).withValues(alpha: 0.25))`. **`heroPillBg` default (baris 121) → `Color(0x29FFFFFF)`** (bukan `forestSidebarActive`), `heroPillFg` tetap putih. Border hardcode `Color(0xFFD6E2CD)` (±363) → `AppTheme.cardBorder`. Kotak "292" (±163) berteks putih di atas emerald → `AppTheme.onEmerald`. Bottom sheet: 2.2 |
| `gps_validasi_screen.dart` | 5 `Scaffold` (baris ±172, 204, 367, 432, 531) transparan. Ilustrasi peta mini berlatar terang (`0xFFDDE7E1`, `0xFFB7CBBF`, putih; baris ±221–278) **tetap terang**; teks/ikon di atasnya yang memakai `textPrimary`/`textMuted`/`emeraldPrimary` diganti literal lama (`Color(0xFF13382B)`, `Color(0xFF697772)`, `Color(0xFF146C53)`). `Paint()..color = Colors.white` (±660) jangan diubah. `wrapInMobileFrame` tetap |
| `pengajuan_foto_screen.dart` | `Scaffold` (±175, 270) transparan. `CameraPreview` (±318): tanpa kaca di atasnya. Chip **"Foto siap" (±400–411): `Colors.white` → `Colors.black.withValues(alpha: 0.45)`, teks → `Colors.white`**. Tombol utama (±322) boleh glow; tombol kedua (±459) `glow: false` |
| `pengajuan_izin_screen.dart` | `Scaffold` (±117) transparan; `SegmentedButton` (±130) mengikuti `segmentedButtonTheme`; field form boleh dibungkus satu `LiquidGlassBox` tanpa menambah elemen |
| `kendala_screen.dart` | `Scaffold` (±70) transparan; dropdown otomatis dari `canvasColor` |
| `riwayat_screen.dart` | `RiwayatScreen` bukan Scaffold; tiga `Scaffold` (±246, 342, 453) milik `_RiwayatDetailScreen` (rute `Navigator.push`, cabang menunggu/ditolak/sukses) → transparan. Baris daftar tetap `SmpnCard` standar; **jangan menambah badge** |
| `siswa_profil_screen.dart` | `Scaffold` (±185) transparan; hero `forestDark` (±35) → `LiquidGlassBox(tint: Color(0xFF10B981).withValues(alpha: 0.25))`; push di ±112 (lihat Lampiran B) |

---

## 4. Tahap 4: Wali Kelas (`lib\features\wali_kelas\`)

| File | Pekerjaan |
|---|---|
| `wali_shell.dart` | `Scaffold` (±41) transparan; **hapus impor `app_theme.dart`** bila tidak terpakai |
| `dashboard_kelas_screen.dart` | Baris ±162 (`forestDark` kondisional untuk `BELUM_ABSEN`) → `AppTheme.statusBgColor(k)`; 1 `AlertDialog`; `FilledButton` (±82) mengikuti tema; `Timer` polling (±26) tidak disentuh |
| `verifikasi_foto_screen.dart` | 3 `Scaffold` (±331, 547, 644) transparan. Chip **"Foto siswa" (±366–379): `Colors.white` → `Colors.black.withValues(alpha: 0.45)`, teks putih**. Tombol di dalam item antrean (±179) `glow: false`. Push di ±65, ±289, ±311, ±515 (Lampiran B) |
| `verifikasi_izin_screen.dart` | `ListView.builder` (±158) tetap; `FilledButton` (±97); lampiran dibuka lewat `launchUrl` di dalam `AlertDialog` (**tidak ada pratinjau, jangan menambah**) |
| `kendala_kelas_screen.dart` | `ListView.builder` (±147); `FilledButton` (±99); 2 dropdown; 1 `AlertDialog` |

Tombol **Setujui** = `PrimaryActionButton` (`glow: false` di daftar). Tombol **Tolak** = `SecondaryActionButton(backgroundColor: AppTheme.roseSoft, borderColor: AppTheme.roseText.withValues(alpha: 0.4), textColor: AppTheme.roseText)`.

---

## 5. Tahap 5: Admin, Operator, Kepala Sekolah, Wakasek

> `ADMIN` → `/admin` (`AdminAntreanFotoScreen`). `OPERATOR`, `KEPALA_SEKOLAH`, `WAKIL_KEPALA_SEKOLAH` → `/operator` (`OperatorShell`, satu layar; menu *Master data* hanya untuk `OPERATOR`). Jangan menyentuh logika peran.

| File | Pekerjaan |
|---|---|
| `admin\admin_antrean_foto_screen.dart` | `Scaffold` (±45) transparan; **hapus impor `app_theme.dart`** bila tidak terpakai; memakai `DesktopSidebarShell` pada lebar ≥ 900 |
| `operator_pejabat\operator_shell.dart` | Tidak ada perubahan kode (tampilan dari `DesktopSidebarShell`) |
| `operator_pejabat\monitoring_sekolah_screen.dart` | Baris ±109 (`forestDark` untuk `BELUM_ABSEN`) → `AppTheme.statusBgColor(k)`; `SmpnCard` (±88) berisi `perKelas.map` tetap (tanpa blur, aman); banner antrean = `amberSoft` + border `amberText.withValues(alpha: 0.4)` |
| `operator_pejabat\master_data_screen.dart` | `Scaffold` tab Hari Libur (±507) transparan; `Container(color: Colors.white)` pembungkus `TabBar` (±337) → `Colors.transparent` + border bawah `cardBorder`; warna langsung `TabBar` (±338–342) disesuaikan: `labelColor: AppTheme.textPrimary`, `unselectedLabelColor: AppTheme.textMuted`, `indicatorColor: AppTheme.emeraldPrimary`; 3 `ListView.builder` (±460, 514, 639); 2 `AlertDialog`; `FilledButton` (±164, 282); FAB (±509) berteks `onEmerald`; `ChoiceChip` (±395) mengikuti `chipTheme`; 2 dropdown (±98, 143); ±11 `SnackBar` → 2.4 |
| `operator_pejabat\lokasi_gps_screen.dart` | `SmpnCard` (±197) membungkus filter, baris berulang (±422), dan `FlutterMap` (±525): **struktur dipertahankan**, hanya gaya. `ClipRRect` peta sudah ada (±114, radius 14) dan `FlutterMap` di ±118: tanpa kaca di atasnya. Ikon `Icons.school` (±148) tetap `AppTheme.forestDark` (kini sangat gelap, terlihat di atas tile OSM terang); **jangan diganti putih**. `FilledButton` (±468), `OutlinedButton` (±532), `showDatePicker`, `Tooltip` (±94, 146) mengikuti tema; dropdown (±291). **Layar ini dipakai juga oleh Wali Kelas** (`isWaliKelasScope: true`, tampilan mobile dalam frame 430 px): uji di lebar ±390 dan ±1280 px |

---

## 6. Aturan Pelaporan AI Agent (Akhir Setiap Tahap)
1. Jalankan `C:\dev\flutter-3.27.4\bin\flutter.bat analyze --no-fatal-infos` dan `flutter test`; laporkan hasilnya (target: 1 info baseline, 0 warning, 0 error).
2. Daftar file yang diubah; konfirmasi tidak ada perubahan di area terlarang (0.3) dan tidak ada elemen baru (0.1).
3. Laporkan sisa pemakaian `AppTheme.pageBg`, `AppTheme.forestDark`, dan `Colors.white` sebagai fill yang belum ditinjau (Lampiran A).
4. Jika instruksi bertabrakan dengan kode, **berhenti dan tanya**.
5. Jangan menjalankan git selain membaca (`git grep`, `git status`, `git diff`, `git log`). Jangan commit.

## 7. Urutan Eksekusi

| Tahap | Cakupan | Gerbang |
|---|---|---|
| 0 | Audit (selesai: review Opus) | — |
| 1 | `liquid_glass.dart`, `app_theme.dart`, `main.dart`, `smpn_widgets.dart` | analyze/test bersih; uji Chrome; **uji transisi** |
| 2 | Login, sheet, dialog, snackbar | Review diff |
| 3 | Siswa (8 file) | Review diff + uji Chrome |
| 4 | Wali Kelas (5 file) | Review diff + uji Chrome |
| 5 | Admin, Operator/Pejabat (4 file kode) | Review diff + uji Chrome (390 dan 1280 px) |
| 6 | QA akhir | Uji HP Android |

## 8. Lampiran A: Temuan Audit (terverifikasi pada kode)

**`Scaffold(backgroundColor: AppTheme.pageBg)` → `Colors.transparent` (24 pemakaian `AppTheme.pageBg` di `lib`):**
`admin_antrean_foto_screen` (45), `login_screen` (249), `master_data_screen` (507), `gps_validasi_screen` (172, 204, 367, 432, 531), `kendala_screen` (70), `pengajuan_foto_screen` (175, 270), `pengajuan_izin_screen` (117), `riwayat_screen` (246, 342, 453), `siswa_profil_screen` (185), `siswa_shell` (42), `verifikasi_foto_screen` (331, 547, 644), `wali_shell` (41), `smpn_widgets` (361 bingkai `MobileFrameWrapper`; 468 dan 586 `Scaffold` di `DesktopSidebarShell`). Daftar terkini: `git grep -n "AppTheme.pageBg" -- lib`.

**Fill putih yang harus ditangani (6):** `login_screen` 126 (sheet), 204 (chip); `absensi_screen` 54 (sheet); `master_data_screen` 337 (pembungkus TabBar); `pengajuan_foto_screen` 400–411 dan `verifikasi_foto_screen` 366–379 (chip berteks `textPrimary`). Sisanya adalah teks/ikon putih di atas permukaan gelap (aman) atau `Paint` (aman).

**`forestDark` (6):** `login_screen` 266, `absensi_screen` 236, `siswa_profil_screen` 35, `lokasi_gps_screen` 148 (biarkan), `monitoring_sekolah_screen` 109, `dashboard_kelas_screen` 162.

**Lain-lain:** `absensi_screen` 121 (pill hero), 363 (border hardcode), 163 (kotak "292"); `gps_validasi_screen` 221, 239, 257, 278 (ilustrasi peta terang).

**Jumlah komponen:** 19 `SnackBar(`; 5 `AlertDialog` (dashboard_kelas 1, verifikasi_izin 1, kendala_kelas 1, master_data 2); 2 `showModalBottomSheet` (login, absensi); 8 `DropdownButtonFormField`; 5 `ListView.builder` (verifikasi_izin:158, kendala_kelas:147, master_data:460/514/639); ±30 pemanggilan `SmpnCard`; 14 string status.

## 9. Lampiran B: Risiko yang Harus Diuji Manual
- **Transisi halaman:** halaman yang di-push kini transparan (`context.push` ke /siswa/foto, gps, izin, kendala; `Navigator.push` di riwayat:90, siswa_profil:112, verifikasi_foto:65, 289, 311, 515). Jika halaman di bawahnya terlihat tembus saat animasi, fallback: bungkus `body` halaman yang di-push dengan `LiquidAppWrapper(child: ...)` (gradien yang sama, opak). Router tidak diubah.
- **Renderer web:** `build_web.sh` tidak menetapkan `--web-renderer`; uji di Chrome desktop dan browser HP.
- **Ripple `InkWell`** di bawah kaca bisa tidak terlihat; dapat diterima.
- **Web `index.html`** hasil `build_web.sh` mempunyai `theme_color` lama dan latar putih bawaan; mungkin ada kilat putih sebelum Flutter tampil. File itu tidak boleh diubah; catat saja.
- **`SegmentedButton`, `ChoiceChip`, `Tooltip`, `showDatePicker`, dropdown:** periksa warna nyata setelah tema diterapkan.
- **Posisi snackbar floating** terhadap navbar melayang.

## 10. Daftar Cek QA Akhir
- [ ] Latar gradien + orb terlihat di semua layar (tidak ada Scaffold solid)
- [ ] `BELUM_ABSEN` berupa kaca putih di chip, `StatusPill`, dan pill hero (bukan hijau)
- [ ] Tidak ada teks gelap di atas latar gelap; tidak ada putih-di-atas-putih (dua chip foto)
- [ ] Teks di atas emerald memakai `onEmerald` (tombol, FAB, kotak "292")
- [ ] Tidak ada `BackdropFilter` selain bottom sheet
- [ ] Dialog, bottom sheet, date picker, dropdown, tooltip tidak ada yang putih
- [ ] Navbar melayang tidak menutupi konten di Siswa, Wali Kelas, Operator (mobile)
- [ ] Sidebar kaca di desktop (≥ 900 px) dan AppBar + navbar di mobile
- [ ] Tidak ada elemen baru yang ditambahkan; tidak ada perubahan logika
- [ ] `flutter analyze --no-fatal-infos`: 1 info baseline, 0 warning, 0 error; `flutter test` lulus
- [ ] Scroll mulus di Android menengah ke bawah
