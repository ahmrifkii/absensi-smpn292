# Panduan Deploy Rp 0 (Tanpa Kartu Kredit & Tanpa Wajib Install Android Studio/Flutter)

> Untuk tutorial paling rinci dengan format **`1. Lakukan ini` → `2. Hasilnya ini`**, silakan buka file PDF utama di root folder siap deploy: **`TUTORIAL_LENGKAP_IMPLEMENTASI_DAN_DEPLOY_SMPN292.pdf`**.

---

## Ringkasan Software & Akun Gratis
- **Di laptop Anda cukup install 2 software ringan:** **Git** dan **Node.js LTS** *(Android Studio & Flutter SDK **TIDAK wajib** diinstall karena APK di-build oleh GitHub Actions Cloud dan Web di-build oleh Vercel).*
- **4 Akun Gratis (Tanpa Kartu Kredit):** GitHub, Supabase, Vercel, dan cron-job.org.

---

## Ringkasan Urutan Implementasi & Deploy

1. **Supabase (Database + Private Storage):**
   - Buat project region Singapore (`ap-southeast-1`), catat `DATABASE_URL` (port `6543` + `?pgbouncer=true&connection_limit=1`) dan `DIRECT_URL` (port `5432`).
   - Buat 2 bucket PRIVAT (`Public bucket = OFF`): `bukti-foto` dan `lampiran-surat`.
   - Buat tabel + isi 30 akun stakeholder via **1 klik di Supabase SQL Editor** menggunakan file [`database/schema_and_seed_supabase.sql`](../database/schema_and_seed_supabase.sql) (atau via CLI `npx prisma db push` & `npm run prisma:seed`).
2. **GitHub:**
   - Upload seluruh isi folder siap deploy ke repository GitHub Anda.
3. **Vercel Backend (Project 1):**
   - Import repo GitHub → **Root Directory** = `backend` → isi Environment Variables → Deploy → Catat URL Backend (misal `https://absensi-smpn292-api.vercel.app`).
4. **GitHub Actions Cloud Build APK:**
   - Di GitHub tab **Actions** → pilih **Build Android APK (SMPN 292)** → **Run workflow** → masukkan URL backend (`https://.../api`) → download file `absensi-smpn292.apk` dari tab **Releases**.
5. **Vercel Web Portal (Project 2):**
   - Import repo GitHub yang sama → **Root Directory** = `app` → **Build Command** = `bash build_web.sh` → **Output Directory** = `build/web` → isi `API_BASE_URL` dan `APK_DOWNLOAD_URL` → Deploy.
6. **cron-job.org:**
   - Buat 3 cron job timezone `Asia/Jakarta` (`init-harian` 05:30, `tetapkan-alpa` 07:05, `retensi-harian` 00:30) dengan header `Authorization: Bearer <CRON_SECRET>`.
