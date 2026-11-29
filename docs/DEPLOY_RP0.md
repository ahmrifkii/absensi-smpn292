# Panduan Deploy Rp 0 (Tanpa Kartu Kredit & Tanpa Wajib Install Android Studio/Flutter)

> Untuk tutorial paling rinci dengan format **`1. Lakukan ini` → `2. Hasilnya ini`**, silakan buka file PDF utama di root folder siap deploy: **`TUTORIAL_LENGKAP_IMPLEMENTASI_DAN_DEPLOY_SMPN292.pdf`**.

---

## Ringkasan Software & Akun Gratis
- **Di laptop Anda cukup install 2 software ringan:** **Git** dan **Node.js LTS** *(Android Studio & Flutter SDK **TIDAK wajib** diinstall karena APK di-build oleh GitHub Actions Cloud dan Web di-build oleh Vercel).*
- **4 Akun Gratis (Tanpa Kartu Kredit):** GitHub, Supabase, Vercel, dan cron-job.org.

---

## Ringkasan Urutan Implementasi & Deploy

1. **Supabase (Database + Private Storage):**
   - Buat project region Singapore (`ap-southeast-1`), catat `DATABASE_URL` (port `6543` + `?pgbouncer=true&connection_limit=3`) dan `DIRECT_URL` (port `5432`).
   - Buat 2 bucket PRIVAT (`Public bucket = OFF`): `bukti-foto` dan `lampiran-surat`.
   - Buat tabel + RLS tanpa data/password demo via **1 klik di Supabase SQL Editor** menggunakan file [`database/schema_production.sql`](../database/schema_production.sql), lalu buat akun operator pertama dengan `npm run create:operator` di `backend/` dan impor siswa massal via `npm run import:siswa` (atau lihat [`CHECKLIST_DEPLOY_PRODUKSI.md`](./CHECKLIST_DEPLOY_PRODUKSI.md)).
2. **GitHub:**
   - Upload seluruh isi folder siap deploy ke repository GitHub **PRIVAT** (wajib privat karena APK ditandatangani keystore sekolah lewat Secrets; untuk distribusi ke siswa, unggah APK hasil build ke Google Drive / portal sekolah).
3. **Vercel Backend (Project 1):**
   - Import repo GitHub → **Root Directory** = `backend` → isi Environment Variables → Deploy → Catat URL Backend (misal `https://absensi-smpn292-api.vercel.app`).
4. **GitHub Actions Cloud Build APK:**
   - Di GitHub tab **Actions** → pilih **Build Android APK (SMPN 292)** → **Run workflow** → masukkan URL backend (`https://.../api`) → download file `absensi-smpn292.apk` dari tab **Releases**.
5. **Vercel Web Portal (Project 2):**
   - Import repo GitHub yang sama → **Root Directory** = `app` → **Build Command** = `bash build_web.sh` → **Output Directory** = `build/web` → isi `API_BASE_URL` dan `APK_DOWNLOAD_URL` → Deploy.
6. **cron-job.org:**
   - Buat 3 cron job timezone `Asia/Jakarta` (`init-harian` 05:30, `tetapkan-alpa` 07:05, `retensi-harian` 00:30) dengan header `Authorization: Bearer <CRON_SECRET>`.
