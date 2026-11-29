# Checklist Deploy Produksi — Absensi SMPN 292
Stack: Flutter (APK + Web) · Express/TypeScript/Prisma · Supabase (PostgreSQL + Storage) · Vercel · cron-job.org · GitHub Actions

## A. Persiapan (sekali)
- [ ] Repository GitHub **PRIVAT**. (Release APK dari repo privat tidak bisa diunduh siswa → unggah APK ke bucket Supabase publik khusus `apk` / hosting lain, lalu isi `APP_DOWNLOAD_URL`. APK tidak berisi secret.)
- [ ] Putuskan paket Supabase. **Free**: project dijeda otomatis setelah 1 minggu tanpa aktivitas (libur semester = risiko mati) dan **tanpa backup otomatis**. **Pro** (mulai $25/bulan): tidak dijeda, backup harian 7 hari. Rekomendasi: Pro untuk produksi; jika tetap Free, wajib aktifkan `backup-db.yml` + monitor uptime.
- [ ] Buat secret acak: `node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"` → satu untuk `JWT_SECRET`, satu untuk `CRON_SECRET`. Simpan di password manager.

## B. Supabase
- [ ] Project region **Singapore (ap-southeast-1)**.
- [ ] Storage: buat bucket **privat** `bukti-foto` dan `lampiran-surat` (Public bucket = OFF).
- [ ] SQL Editor: jalankan **`database/schema_production.sql`** (bukan `schema_and_seed_supabase.sql`). *Database lama yang sudah ter-seed demo:* jalankan `database/migrations/001_audit_hardening.sql`.
- [ ] Verifikasi RLS aktif di 15 tabel: `select tablename, rowsecurity from pg_tables where schemaname='public';` → semua `true`.
- [ ] Salin string koneksi: `DATABASE_URL` (transaction pooler :6543, tambahkan `?pgbouncer=true&connection_limit=3&pool_timeout=20`) dan `DIRECT_URL` (session pooler :5432). Cek batas koneksi klien pooler pada paket Anda di dashboard.

## C. Backend di Vercel (Project 1, Root Directory = `backend`)
- [ ] Environment Variables: `DATABASE_URL`, `DIRECT_URL`, `JWT_SECRET`, `CRON_SECRET`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_BUCKET_FOTO`, `SUPABASE_BUCKET_LAMPIRAN`, `CORS_ORIGIN` (= domain web portal), `APP_MIN_VERSION`, `APP_LATEST_VERSION`, `APP_DOWNLOAD_URL`.
- [ ] `vercel.json` sudah berisi `"regions": ["sin1"]` (dekat database). Setelah deploy, cek **Deployment → Resources/Functions** menunjukkan Singapore.
- [ ] Deploy → buka `/api/health` → `dbConnected: true`.
- [ ] (Uji di Preview) hapus `JWT_SECRET` → deploy harus gagal/500: itu perilaku yang benar.
- [ ] Buat operator pertama dari laptop (file `.env` berisi `DIRECT_URL`): `OPERATOR_USERNAME=operator.tu OPERATOR_NAMA="Nama" npm run create:operator`. Catat password sementara; wajib diganti saat login.

## D. Data sekolah
- [ ] Login Operator (ganti password) → buat Kelas & akun Wali Kelas/Admin/Pimpinan.
- [ ] Impor siswa: `npm run import:siswa -- data-siswa.csv` (dry-run) lalu `--commit`. Cetak `kartu-login.csv`, bagikan, **hapus file**.
- [ ] Menu Konfigurasi: berdiri di titik acuan sekolah → "Gunakan lokasi GPS saat ini (kalibrasi sekolah)" atau ketuk peta interaktif untuk menyetel titik pusat dan pratinjau lingkaran radius. Uji di gerbang, kelas terjauh, dan jalan di luar pagar; sesuaikan radius.
- [ ] Isi Hari Libur semester.

### Catatan Tuning Trafik Tinggi (Jam Masuk Siswa)
- **Anggaran koneksi pooler Supabase:** gunakan Transaction Pooler `:6543` (`?pgbouncer=true&connection_limit=3&pool_timeout=20`). Jangan naikkan `connection_limit` terlalu besar jika memakai paket Free agar batas `max_client_conn` pooler tidak habis saat instance Vercel bertambah.
- **Wi-Fi Sekolah (1 IP NAT):** pembatas laju login memakai kunci `(IP + username)` maks 15×/10 menit dan burst per IP 300×/10 menit sehingga ratusan siswa & guru di Wi-Fi sekolah tidak saling memblokir saat jam masuk.
- **Kalibrasi GPS:** pastikan koordinat sekolah dikalibrasi langsung di halaman sekolah lewat peta interaktif di tab **Konfigurasi**, dan aktifkan **Lokasi Akurasi Tinggi** di HP siswa.

## E. cron-job.org (zona waktu Asia/Jakarta, `POST`, header `Authorization: Bearer <CRON_SECRET>`)
- [ ] `/api/cron/init-harian` 05:30
- [ ] `/api/cron/tetapkan-alpa` 07:05 **dan ulangi 07:20** (idempoten; jaring pengaman bila eksekusi pertama gagal)
- [ ] `/api/cron/retensi-harian` 00:30
- [ ] Aktifkan notifikasi email saat job gagal.

## F. APK (GitHub Actions)
- [ ] Buat keystore rilis (sekali, di komputer yang punya JDK): `keytool -genkeypair -v -keystore release.jks -alias absensi -keyalg RSA -keysize 2048 -validity 10000`. **Simpan file & sandi di tempat aman (offline)** — kehilangan keystore = siswa harus uninstall/instal ulang.
- [ ] `base64 -w0 release.jks` → GitHub Secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. Repository Variable: `API_BASE_URL` (https).
- [ ] Jalankan workflow *Build Android APK* → instal di 1 HP uji → login, ganti password, absen.
- [ ] Naikkan `version:` di `app/pubspec.yaml` setiap rilis; samakan `APP_LATEST_VERSION` di backend.

## G. Web portal (Vercel Project 2, Root Directory = `app`)
- [ ] Build Command `bash build_web.sh`, Output `build/web`; env `API_BASE_URL`, `APK_DOWNLOAD_URL`.
- [ ] Setelah domain pasti: isi `CORS_ORIGIN` backend dengan domain ini lalu redeploy backend.

## H. Uji sebelum hari pertama (di staging/akun uji, bukan data asli)
- [ ] RBAC: token murid ke `/api/master/*`, `/api/dashboard/sekolah`, `/api/absensi/ekspor-sekolah` → 403; wali kelas A ke data kelas B → 403.
- [ ] Login murid dari web lalu absen GPS → ditolak `DEVICE_REQUIRED`. Dua akun murid di satu HP → ditolak `DEVICE_ALREADY_USED`.
- [ ] Mode pesawat saat menekan "Absen", nyalakan lagi, kirim ulang → hasil sukses sekali, tidak ganda.
- [ ] 6× salah password → akun terkunci 15 menit.
- [ ] Uji beban jalur `/api/absensi/gps` dengan 300–500 pengguna uji bersamaan (mis. k6) pada **staging**; target: tanpa error 5xx, p95 di bawah ±2 detik.

## I. Operasional
- [ ] Backup: isi secrets `BACKUP_DATABASE_URL` + `BACKUP_PASSPHRASE`, jalankan `backup-db.yml` sekali; **latih restore** ke project Supabase sementara.
- [ ] Monitor uptime `GET /api/health` tiap 5 menit (UptimeRobot dsb.; pada paket Free ini juga menjaga project tidak dijeda).
- [ ] Prosedur tahun ajaran baru: pindah/naikkan kelas (`PATCH /api/master/siswa/:id/kelas`), nonaktifkan lulusan (`PATCH /api/master/pengguna/:id/status`) — jangan hapus data.
- [ ] Jika service_role key / JWT_SECRET diduga bocor: putar (rotate) kunci, ganti env Vercel, redeploy (semua sesi otomatis berakhir).
