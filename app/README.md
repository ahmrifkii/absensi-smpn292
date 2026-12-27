# Aplikasi Multi-Platform SMPN 292 (Flutter APK + Web)

Satu codebase Flutter ini menghasilkan:
1. **APK Android** untuk Siswa, Wali Kelas, Admin Verifikator, dan Pejabat Sekolah.
2. **Aplikasi Web Desktop (Vercel)** untuk Operator, Kepala Sekolah, dan Wakil Kepala Sekolah (tampilan responsif + peta lokasi GPS interaktif OpenStreetMap).

---

## Cara Menyiapkan di Laptop Developer (Windows)

1. **Instal Flutter SDK (minimal v3.24+):**
   Unduh dari [docs.flutter.dev/get-started/install/windows](https://docs.flutter.dev/get-started/install/windows/mobile), ekstrak (misal ke `C:\src\flutter`), lalu tambahkan `C:\src\flutter\bin` ke Windows `PATH`.
2. **Generate file platform (`android/` dan `web/`) tanpa menimpa `lib/` dan `pubspec.yaml`:**
   ```powershell
   cd app
   flutter create . --platforms=android,web --org id.sch.smpn292
   flutter pub get
   ```
3. **Konfigurasi Izin Android (`android/app/src/main/AndroidManifest.xml`):**
   Tambahkan izin lokasi & kamera (hanya diminta secara *runtime* saat siswa memakai fitur terkait):
   ```xml
   <uses-permission android:name="android.permission.INTERNET" />
   <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
   <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
   <uses-permission android:name="android.permission.CAMERA" />
   ```
4. **Jalankan di Browser (Mode Web Operator):**
   ```powershell
   flutter run -d chrome --dart-define=API_BASE_URL=https://backend-amber-five-31.vercel.app/api
   ```
5. **Jalankan / Build APK Android:**
   - Untuk APK rilis (terhubung ke backend produksi Vercel & database Supabase):
     ```powershell
     flutter build apk --release --dart-define=API_BASE_URL=https://backend-amber-five-31.vercel.app/api --dart-define=PREVIEW_MODE=false
     ```
     Hasil APK berada di `build/app/outputs/flutter-apk/app-release.apk`.

---

## Hardening Keamanan Android (Wajib untuk Rilis APK)

1. **`android/app/src/main/AndroidManifest.xml`:**
   Tambahkan atribut keamanan berikut pada tag `<application>`:
   ```xml
   android:usesCleartextTraffic="false"
   android:allowBackup="false"
   android:fullBackupContent="false"
   android:networkSecurityConfig="@xml/network_security_config"
   ```
2. **`android/app/src/main/res/xml/network_security_config.xml`:**
   ```xml
   <?xml version="1.0" encoding="utf-8"?>
   <network-security-config>
     <base-config cleartextTrafficPermitted="false" />
   </network-security-config>
   ```
3. **`MainActivity.kt` (Layar Sensitif):**
   Aktifkan `FLAG_SECURE` untuk mencegah tangkapan layar pada tampilan verifikasi foto wajah siswa dan reset kata sandi:
   ```kotlin
   window.addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
   ```
