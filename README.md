# MyAbsensi 292 — Portal Absensi Siswa

Aplikasi absensi multi-platform (**Android APK & Web**) untuk **SMP Negeri 292 Jakarta Barat** (`v1.2.1`), dibangun dengan Flutter, Express + TypeScript + Prisma, Supabase (PostgreSQL & Private Storage), Vercel, dan Firebase Cloud Messaging (FCM HTTP v1).

---

## Fitur Utama
- **Presensi GPS & Geofence Sekolah:** validasi koordinat, akurasi, dan anti mock location berbasis server (zona waktu `Asia/Jakarta`).
- **Foto Alternatif & Verifikasi Wali/Admin:** pengajuan foto wajah saat GPS bermasalah, dengan tinjauan langsung oleh Wali Kelas/Admin.
- **Pengajuan Sakit & Izin dengan Periode Kalender:** mendukung `Surat Dokter`, `Surat Rawat Inap`, `Surat Orang Tua/Wali`, dan `Pemberitahuan Tertulis`.
- **Push Notifikasi Prioritas Tinggi:** mendukung **Firebase Cloud Messaging (FCM HTTP v1)** untuk APK Android dan **Web Push (VAPID)** untuk browser/PWA.
- **Panel Operator & Pimpinan:** manajemen kelas, rotasi akun siswa/wali kelas/admin (audit-logged), peta konfigurasi Google Maps, dan ekspor laporan.

---

## Struktur Repository

```text
absensi-smpn292/
├── .github/workflows/
│   └── build-apk.yml          # Build & rilis APK Android otomatis (GitHub Actions)
├── app/                       # Aplikasi Flutter multi-platform (Android APK & Web)
├── backend/                   # REST API Express + TypeScript + Prisma (Vercel)
├── database/
│   ├── schema_production.sql  # Skema database produksi (RLS aktif, tanpa data demo)
│   └── migrations/            # Migrasi SQL inkremental
├── docs/                      # Kontrak API & panduan deploy produksi
└── scripts/
    ├── android_icons/         # Ikon launcher Android SMPN 292
    ├── patch_android_firebase.py
    └── patch_android_signing.py
```

---

## Unduh APK Android
Unduh APK rilis terbaru (bertanda tangan release keystore & terhubung Firebase Cloud Messaging) melalui halaman **[Releases](https://github.com/ahmrifkii/absensi-smpn292/releases/latest)**.

---

## Konfigurasi Secrets (Tidak Disimpan di Repository)

### GitHub Secrets & Variables (untuk Build APK)
- **Secret:** `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `GOOGLE_SERVICES_JSON_BASE64`
- **Variable:** `API_BASE_URL` (wajib HTTPS, berakhiran `/api`)

### Vercel Backend Environment Variables
Lihat daftar lengkap di [`backend/.env.example`](backend/.env.example). Wajib diisi di dashboard Vercel tanpa pernah di-commit ke Git:
- `DATABASE_URL`, `DIRECT_URL`, `JWT_SECRET`, `CRON_SECRET`
- `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_BUCKET_FOTO`, `SUPABASE_BUCKET_LAMPIRAN`
- `CORS_ORIGIN`, `APP_MIN_VERSION`, `APP_LATEST_VERSION`, `APP_DOWNLOAD_URL`
- `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY`, `VAPID_SUBJECT`
- `FIREBASE_SERVICE_ACCOUNT_JSON`

---

## Dokumentasi
- Kontrak REST API: [`docs/API_CONTRACT.md`](docs/API_CONTRACT.md)
- Checklist Deploy Produksi: [`docs/CHECKLIST_DEPLOY_PRODUKSI.md`](docs/CHECKLIST_DEPLOY_PRODUKSI.md)
- Ringkasan Arsitektur Gratis: [`docs/DEPLOY_RP0.md`](docs/DEPLOY_RP0.md)
