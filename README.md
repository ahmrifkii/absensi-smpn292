# Sistem Absensi Online SMP Negeri 292 Jakarta Barat (Opsi B — Rp 0)

Implementasi penuh mengikuti **SKPL_SMPN_292_Verifikasi_Prototype_Figma.docx** dan **23 mockup Figma** (`UX_Murid`, `Wali_Kelas_Mobile`, `Operator_Desktop_web`) menggunakan arsitektur **Opsi B (1 Codebase Multi-Platform + 1 REST API — Rp 0)**:

- **1 Codebase Flutter (`app/`)** untuk seluruh 6 stakeholder:
  - **Mobile Android APK** (dibangun otomatis via **GitHub Actions Cloud** tanpa perlu install Android Studio / Flutter di laptop!) + **Web Mobile-Frame** untuk Siswa (`SISWA`), Wali Kelas (`WALI_KELAS`), dan Admin Verifikator (`ADMIN`).
  - **Web Desktop (`Vercel`)** untuk Operator Sekolah (`OPERATOR`), Kepala Sekolah (`KEPALA_SEKOLAH`), Wakil Kepala Sekolah (`WAKIL_KEPALA_SEKOLAH`), dan Admin (`ADMIN`).
- **1 Backend REST API (`backend/`)**: Express + TypeScript + Prisma + PostgreSQL (Supabase) + Supabase Private Storage + cron-job.org.
- **Database & Seed Siap Pakai (`database/`)**: `schema_and_seed_supabase.sql` & `DAFTAR_AKUN_STAKEHOLDER.csv` untuk **30 akun di 6 stakeholder** (mendukung login via Username, NIS Siswa, atau NIP Wali Kelas; password akun demo diatur lewat `SEED_DEFAULT_PASSWORD` saat seed; **jangan pakai seed demo di production**).
- **1 PDF Tutorial Lengkap**: `TUTORIAL_LENGKAP_IMPLEMENTASI_DAN_DEPLOY_SMPN292.pdf` di folder siap deploy (format berpasangan **1. Lakukan ini → 2. Hasilnya ini**).

---

## Struktur Folder Siap Deploy

```text
absensi-smpn292-siap-deploy/
├── TUTORIAL_LENGKAP_IMPLEMENTASI_DAN_DEPLOY_SMPN292.pdf   # Panduan PDF lengkap A-Z
├── README.md
├── .gitignore
├── .github/
│   └── workflows/
│       └── build-apk.yml          # Build Android .apk gratis di GitHub Actions Cloud
├── database/
│   ├── schema_and_seed_supabase.sql  # 1-klik DDL 15 tabel + 30 akun di Supabase SQL Editor
│   └── DAFTAR_AKUN_STAKEHOLDER.csv   # Daftar lengkap Username/NIS/NIP semua stakeholder
├── backend/                       # REST API Express + TypeScript + Prisma (Vercel)
├── app/                           # 1 Codebase Flutter (Android APK + Web Vercel)
└── docs/
    ├── API_CONTRACT.md
    └── DEPLOY_RP0.md
```

---

## Ringkasan Akun Demo (Multi-ID Login) — HANYA UNTUK UJI

> **Production:** gunakan `database/schema_production.sql` (tanpa akun demo) lalu `npm run create:operator`. Lihat `docs/CHECKLIST_DEPLOY_PRODUKSI.md`.

| Role | Username | ID Alternatif (NIS/NIP) | Contoh Nama | Platform Utama |
| :--- | :--- | :--- | :--- | :--- |
| `SISWA` | `aditya.pratama` | `292001` | Aditya Pratama (VII A) | APK Android / Web |
| `WALI_KELAS` | `wali_7a` | `198501012010011001` | Ibu Rina Sari, S.Pd. (VII A) | APK Android / Web |
| `ADMIN` | `admin_piket_1` | - | Siti Rahma (VII A, VII B, VIII A) | Web / APK Android |
| `OPERATOR` | `operator1` | - | Operator Utama SMPN 292 | Web Desktop |
| `KEPALA_SEKOLAH` | `kepsek` | - | Drs. H. Ahmad Fauzi, M.Pd. | Web Desktop |
| `WAKIL_KEPALA_SEKOLAH` | `wakasek` | - | Dra. Ratna Kusuma | Web Desktop |

*(Total 30 akun lengkap tersedia di [DAFTAR_AKUN_STAKEHOLDER.csv](database/DAFTAR_AKUN_STAKEHOLDER.csv) dan Bab 8 pada PDF Tutorial.)*

---

## Panduan Lanjutan
- Buka **`TUTORIAL_LENGKAP_IMPLEMENTASI_DAN_DEPLOY_SMPN292.pdf`** untuk panduan rinci instalasi & deploy dengan format langkah `1. Lakukan ini` → `2. Hasilnya ini`.
- Kontrak REST API: [docs/API_CONTRACT.md](docs/API_CONTRACT.md)
- Ringkasan Deploy Rp 0: [docs/DEPLOY_RP0.md](docs/DEPLOY_RP0.md)
