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
   flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000/api
   ```
5. **Jalankan / Build APK Android:**
   - Untuk emulator Android yang terhubung ke backend lokal (`localhost:3000`), gunakan `10.0.2.2`:
     ```powershell
     flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api
     ```
   - Untuk APK rilis (mengarah ke backend Vercel):
     ```powershell
     flutter build apk --release --dart-define=API_BASE_URL=https://<backend-anda>.vercel.app/api
     ```
     Hasil APK berada di `build/app/outputs/flutter-apk/app-release.apk`.
