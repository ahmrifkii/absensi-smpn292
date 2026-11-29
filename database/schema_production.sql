-- ==========================================================================
-- SKEMA PRODUKSI - Absensi SMPN 292 (HASIL AUDIT)
-- Berbeda dari schema_and_seed_supabase.sql:
--   * TANPA akun demo & tanpa password bawaan
--   * kolom keamanan baru (must_change_password, failed_login_count, locked_until, token_version)
--   * siswa.device_id UNIQUE, index tambahan laporan_kendala
--   * Row Level Security AKTIF di semua tabel (akses hanya lewat backend)
--   * batas ukuran/tipe berkas pada bucket storage
-- Jalankan SEKALI di Supabase SQL Editor pada project BARU/KOSONG.
-- Lalu buat operator pertama:  cd backend && npm run create:operator
-- ==========================================================================

-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateEnum
CREATE TYPE "StatusAbsensi" AS ENUM ('BELUM_ABSEN', 'HADIR', 'TELAT', 'SAKIT', 'IZIN', 'ALPA');

-- CreateEnum
CREATE TYPE "SumberStatus" AS ENUM ('ABSEN_SISWA', 'OTOMATIS_SERVER', 'PENGAJUAN_DISETUJUI', 'DICATAT_WALI_KELAS', 'FOTO_DISETUJUI');

-- CreateEnum
CREATE TYPE "StatusPengajuan" AS ENUM ('PENDING', 'APPROVED', 'REJECTED');

-- CreateEnum
CREATE TYPE "JenisPengajuan" AS ENUM ('SAKIT', 'IZIN');

-- CreateEnum
CREATE TYPE "JenisBukti" AS ENUM ('SURAT_DOKTER', 'SURAT_ORTU_WALI', 'PEMBERITAHUAN_TERTULIS');

-- CreateEnum
CREATE TYPE "JenisKendala" AS ENUM ('HP_RUSAK', 'TIDAK_PUNYA_HP', 'TIDAK_ADA_KUOTA', 'LAINNYA');

-- CreateEnum
CREATE TYPE "StatusKendala" AS ENUM ('BARU', 'DITINDAKLANJUTI', 'DITOLAK');

-- CreateEnum
CREATE TYPE "Role" AS ENUM ('SISWA', 'WALI_KELAS', 'ADMIN', 'KEPALA_SEKOLAH', 'WAKIL_KEPALA_SEKOLAH', 'OPERATOR');

-- CreateEnum
CREATE TYPE "MetodeAbsensi" AS ENUM ('GPS', 'FOTO_ALTERNATIF', 'PENCATATAN_PENGGANTI');

-- CreateTable
CREATE TABLE "pengguna" (
    "id" SERIAL NOT NULL,
    "nama" TEXT NOT NULL,
    "username" TEXT NOT NULL,
    "password_hash" TEXT NOT NULL,
    "role" "Role" NOT NULL,
    "fcm_token" TEXT,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL,
    "must_change_password" BOOLEAN NOT NULL DEFAULT false,
    "failed_login_count" INTEGER NOT NULL DEFAULT 0,
    "locked_until" TIMESTAMP(3),
    "token_version" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "pengguna_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "wali_kelas" (
    "id" SERIAL NOT NULL,
    "pengguna_id" INTEGER NOT NULL,
    "nip" TEXT NOT NULL,

    CONSTRAINT "wali_kelas_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "kelas" (
    "id" SERIAL NOT NULL,
    "nama_kelas" TEXT NOT NULL,
    "wali_kelas_id" INTEGER,

    CONSTRAINT "kelas_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "admin_penugasan_kelas" (
    "id" SERIAL NOT NULL,
    "admin_pengguna_id" INTEGER NOT NULL,
    "kelas_id" INTEGER NOT NULL,

    CONSTRAINT "admin_penugasan_kelas_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "siswa" (
    "id" SERIAL NOT NULL,
    "pengguna_id" INTEGER NOT NULL,
    "nis" TEXT NOT NULL,
    "kelas_id" INTEGER NOT NULL,
    "device_id" TEXT,
    "device_bound_at" TIMESTAMP(3),

    CONSTRAINT "siswa_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "absensi" (
    "id" SERIAL NOT NULL,
    "siswa_id" INTEGER NOT NULL,
    "tanggal" DATE NOT NULL,
    "jam_absen" TIMESTAMP(3),
    "status" "StatusAbsensi" NOT NULL DEFAULT 'BELUM_ABSEN',
    "sumber_status" "SumberStatus",
    "metode" "MetodeAbsensi",
    "lokasi_valid" BOOLEAN,
    "jarak_meter" DOUBLE PRECISION,
    "alasan_pengganti" TEXT,
    "kunci_permintaan" TEXT,
    "laporan_kendala_id" INTEGER,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "absensi_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "lokasi_gps" (
    "id" SERIAL NOT NULL,
    "absensi_id" INTEGER,
    "laporan_kendala_id" INTEGER,
    "latitude" DOUBLE PRECISION NOT NULL,
    "longitude" DOUBLE PRECISION NOT NULL,
    "akurasi" DOUBLE PRECISION NOT NULL,
    "is_mocked" BOOLEAN NOT NULL DEFAULT false,
    "waktu_catat" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "lokasi_gps_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "pengajuan_foto" (
    "id" SERIAL NOT NULL,
    "siswa_id" INTEGER NOT NULL,
    "absensi_id" INTEGER NOT NULL,
    "foto_path" TEXT NOT NULL,
    "alasan" TEXT NOT NULL,
    "waktu_pengajuan" TIMESTAMP(3) NOT NULL,
    "status" "StatusPengajuan" NOT NULL DEFAULT 'PENDING',
    "pemeriksa_id" INTEGER,
    "waktu_keputusan" TIMESTAMP(3),
    "catatan_keputusan" TEXT,
    "kunci_permintaan" TEXT NOT NULL,
    "latitude_opsional" DOUBLE PRECISION,
    "longitude_opsional" DOUBLE PRECISION,
    "akurasi_opsional" DOUBLE PRECISION,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "pengajuan_foto_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "pengajuan" (
    "id" SERIAL NOT NULL,
    "siswa_id" INTEGER NOT NULL,
    "absensi_id" INTEGER NOT NULL,
    "jenis" "JenisPengajuan" NOT NULL,
    "tanggal" DATE NOT NULL,
    "alasan" TEXT NOT NULL,
    "status" "StatusPengajuan" NOT NULL DEFAULT 'PENDING',
    "waktu_pengajuan" TIMESTAMP(3) NOT NULL,
    "pemeriksa_id" INTEGER,
    "waktu_keputusan" TIMESTAMP(3),
    "catatan_keputusan" TEXT,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "pengajuan_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "lampiran" (
    "id" SERIAL NOT NULL,
    "pengajuan_id" INTEGER NOT NULL,
    "jenis_bukti" "JenisBukti" NOT NULL,
    "nama_file" TEXT NOT NULL,
    "path" TEXT NOT NULL,

    CONSTRAINT "lampiran_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "laporan_kendala" (
    "id" SERIAL NOT NULL,
    "siswa_id" INTEGER NOT NULL,
    "pelapor_id" INTEGER NOT NULL,
    "wali_kelas_id" INTEGER,
    "tanggal" DATE NOT NULL,
    "jenis_kendala" "JenisKendala" NOT NULL,
    "keterangan" TEXT NOT NULL,
    "waktu_lapor" TIMESTAMP(3) NOT NULL,
    "pesan_error" TEXT,
    "status" "StatusKendala" NOT NULL DEFAULT 'BARU',
    "catatan_tindak_lanjut" TEXT,
    "waktu_tindak_lanjut" TIMESTAMP(3),

    CONSTRAINT "laporan_kendala_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "notifikasi" (
    "id" SERIAL NOT NULL,
    "pengguna_id" INTEGER NOT NULL,
    "jenis" TEXT NOT NULL,
    "pesan" TEXT NOT NULL,
    "referensi_tipe" TEXT,
    "referensi_id" INTEGER,
    "waktu" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "dibaca" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "notifikasi_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "audit_log" (
    "id" SERIAL NOT NULL,
    "pelaku_id" INTEGER NOT NULL,
    "aksi" TEXT NOT NULL,
    "entitas" TEXT NOT NULL,
    "id_entitas" INTEGER NOT NULL,
    "nilai_lama" JSONB,
    "nilai_baru" JSONB,
    "alasan" TEXT NOT NULL,
    "waktu" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "audit_log_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "konfigurasi_sekolah" (
    "id" INTEGER NOT NULL DEFAULT 1,
    "nama_sekolah" TEXT NOT NULL DEFAULT 'SMPN 292 Jakarta Barat',
    "lat_sekolah" DOUBLE PRECISION NOT NULL,
    "lng_sekolah" DOUBLE PRECISION NOT NULL,
    "radius_meter" INTEGER NOT NULL DEFAULT 70,
    "batas_hadir" TEXT NOT NULL DEFAULT '06:30:00',
    "batas_alpa" TEXT NOT NULL DEFAULT '07:00:00',
    "batas_pengajuan" TEXT NOT NULL DEFAULT '07:30:00',
    "ambang_akurasi_gps" DOUBLE PRECISION NOT NULL DEFAULT 50,
    "retensi_gps_bulan" INTEGER NOT NULL DEFAULT 1,
    "retensi_foto_bulan" INTEGER NOT NULL DEFAULT 3,
    "updated_at" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "konfigurasi_sekolah_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "hari_libur" (
    "id" SERIAL NOT NULL,
    "konfigurasi_id" INTEGER NOT NULL DEFAULT 1,
    "tanggal" DATE NOT NULL,
    "keterangan" TEXT NOT NULL,

    CONSTRAINT "hari_libur_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "pengguna_username_key" ON "pengguna"("username");

-- CreateIndex
CREATE INDEX "pengguna_role_is_active_idx" ON "pengguna"("role", "is_active");

-- CreateIndex
CREATE UNIQUE INDEX "wali_kelas_pengguna_id_key" ON "wali_kelas"("pengguna_id");

-- CreateIndex
CREATE UNIQUE INDEX "wali_kelas_nip_key" ON "wali_kelas"("nip");

-- CreateIndex
CREATE UNIQUE INDEX "kelas_nama_kelas_key" ON "kelas"("nama_kelas");

-- CreateIndex
CREATE UNIQUE INDEX "kelas_wali_kelas_id_key" ON "kelas"("wali_kelas_id");

-- CreateIndex
CREATE UNIQUE INDEX "admin_penugasan_kelas_admin_pengguna_id_kelas_id_key" ON "admin_penugasan_kelas"("admin_pengguna_id", "kelas_id");

-- CreateIndex
CREATE UNIQUE INDEX "siswa_pengguna_id_key" ON "siswa"("pengguna_id");

-- CreateIndex
CREATE UNIQUE INDEX "siswa_nis_key" ON "siswa"("nis");

-- CreateIndex
CREATE INDEX "siswa_kelas_id_idx" ON "siswa"("kelas_id");

-- CreateIndex (1 perangkat hanya boleh terikat ke 1 akun siswa; NULL boleh banyak)
CREATE UNIQUE INDEX "siswa_device_id_key" ON "siswa"("device_id");

-- CreateIndex
CREATE UNIQUE INDEX "absensi_kunci_permintaan_key" ON "absensi"("kunci_permintaan");

-- CreateIndex
CREATE UNIQUE INDEX "absensi_laporan_kendala_id_key" ON "absensi"("laporan_kendala_id");

-- CreateIndex
CREATE INDEX "absensi_tanggal_status_idx" ON "absensi"("tanggal", "status");

-- CreateIndex
CREATE UNIQUE INDEX "absensi_siswa_id_tanggal_key" ON "absensi"("siswa_id", "tanggal");

-- CreateIndex
CREATE UNIQUE INDEX "lokasi_gps_absensi_id_key" ON "lokasi_gps"("absensi_id");

-- CreateIndex
CREATE UNIQUE INDEX "lokasi_gps_laporan_kendala_id_key" ON "lokasi_gps"("laporan_kendala_id");

-- CreateIndex
CREATE INDEX "lokasi_gps_waktu_catat_idx" ON "lokasi_gps"("waktu_catat");

-- CreateIndex
CREATE UNIQUE INDEX "pengajuan_foto_kunci_permintaan_key" ON "pengajuan_foto"("kunci_permintaan");

-- CreateIndex
CREATE INDEX "pengajuan_foto_absensi_id_status_idx" ON "pengajuan_foto"("absensi_id", "status");

-- CreateIndex
CREATE INDEX "pengajuan_foto_siswa_id_waktu_pengajuan_idx" ON "pengajuan_foto"("siswa_id", "waktu_pengajuan");

-- CreateIndex
CREATE INDEX "pengajuan_foto_status_waktu_pengajuan_idx" ON "pengajuan_foto"("status", "waktu_pengajuan");

-- CreateIndex
CREATE INDEX "pengajuan_absensi_id_status_idx" ON "pengajuan"("absensi_id", "status");

-- CreateIndex
CREATE INDEX "pengajuan_tanggal_status_idx" ON "pengajuan"("tanggal", "status");

-- CreateIndex
CREATE INDEX "pengajuan_siswa_id_tanggal_status_idx" ON "pengajuan"("siswa_id", "tanggal", "status");

-- CreateIndex
CREATE INDEX "laporan_kendala_siswa_id_tanggal_status_idx" ON "laporan_kendala"("siswa_id", "tanggal", "status");

-- CreateIndex
CREATE INDEX "laporan_kendala_tanggal_status_idx" ON "laporan_kendala"("tanggal", "status");

-- CreateIndex
CREATE INDEX "notifikasi_pengguna_id_dibaca_waktu_idx" ON "notifikasi"("pengguna_id", "dibaca", "waktu");

-- CreateIndex
CREATE INDEX "audit_log_entitas_id_entitas_idx" ON "audit_log"("entitas", "id_entitas");

-- CreateIndex
CREATE INDEX "audit_log_waktu_idx" ON "audit_log"("waktu");

-- CreateIndex
CREATE UNIQUE INDEX "hari_libur_tanggal_key" ON "hari_libur"("tanggal");

-- AddForeignKey
ALTER TABLE "wali_kelas" ADD CONSTRAINT "wali_kelas_pengguna_id_fkey" FOREIGN KEY ("pengguna_id") REFERENCES "pengguna"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "kelas" ADD CONSTRAINT "kelas_wali_kelas_id_fkey" FOREIGN KEY ("wali_kelas_id") REFERENCES "wali_kelas"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "admin_penugasan_kelas" ADD CONSTRAINT "admin_penugasan_kelas_admin_pengguna_id_fkey" FOREIGN KEY ("admin_pengguna_id") REFERENCES "pengguna"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "admin_penugasan_kelas" ADD CONSTRAINT "admin_penugasan_kelas_kelas_id_fkey" FOREIGN KEY ("kelas_id") REFERENCES "kelas"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "siswa" ADD CONSTRAINT "siswa_pengguna_id_fkey" FOREIGN KEY ("pengguna_id") REFERENCES "pengguna"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "siswa" ADD CONSTRAINT "siswa_kelas_id_fkey" FOREIGN KEY ("kelas_id") REFERENCES "kelas"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "absensi" ADD CONSTRAINT "absensi_siswa_id_fkey" FOREIGN KEY ("siswa_id") REFERENCES "siswa"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "absensi" ADD CONSTRAINT "absensi_laporan_kendala_id_fkey" FOREIGN KEY ("laporan_kendala_id") REFERENCES "laporan_kendala"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "lokasi_gps" ADD CONSTRAINT "lokasi_gps_absensi_id_fkey" FOREIGN KEY ("absensi_id") REFERENCES "absensi"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "lokasi_gps" ADD CONSTRAINT "lokasi_gps_laporan_kendala_id_fkey" FOREIGN KEY ("laporan_kendala_id") REFERENCES "laporan_kendala"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "pengajuan_foto" ADD CONSTRAINT "pengajuan_foto_siswa_id_fkey" FOREIGN KEY ("siswa_id") REFERENCES "siswa"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "pengajuan_foto" ADD CONSTRAINT "pengajuan_foto_absensi_id_fkey" FOREIGN KEY ("absensi_id") REFERENCES "absensi"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "pengajuan_foto" ADD CONSTRAINT "pengajuan_foto_pemeriksa_id_fkey" FOREIGN KEY ("pemeriksa_id") REFERENCES "pengguna"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "pengajuan" ADD CONSTRAINT "pengajuan_siswa_id_fkey" FOREIGN KEY ("siswa_id") REFERENCES "siswa"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "pengajuan" ADD CONSTRAINT "pengajuan_absensi_id_fkey" FOREIGN KEY ("absensi_id") REFERENCES "absensi"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "pengajuan" ADD CONSTRAINT "pengajuan_pemeriksa_id_fkey" FOREIGN KEY ("pemeriksa_id") REFERENCES "pengguna"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "lampiran" ADD CONSTRAINT "lampiran_pengajuan_id_fkey" FOREIGN KEY ("pengajuan_id") REFERENCES "pengajuan"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "laporan_kendala" ADD CONSTRAINT "laporan_kendala_siswa_id_fkey" FOREIGN KEY ("siswa_id") REFERENCES "siswa"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "laporan_kendala" ADD CONSTRAINT "laporan_kendala_pelapor_id_fkey" FOREIGN KEY ("pelapor_id") REFERENCES "pengguna"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "laporan_kendala" ADD CONSTRAINT "laporan_kendala_wali_kelas_id_fkey" FOREIGN KEY ("wali_kelas_id") REFERENCES "wali_kelas"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "notifikasi" ADD CONSTRAINT "notifikasi_pengguna_id_fkey" FOREIGN KEY ("pengguna_id") REFERENCES "pengguna"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "audit_log" ADD CONSTRAINT "audit_log_pelaku_id_fkey" FOREIGN KEY ("pelaku_id") REFERENCES "pengguna"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "hari_libur" ADD CONSTRAINT "hari_libur_konfigurasi_id_fkey" FOREIGN KEY ("konfigurasi_id") REFERENCES "konfigurasi_sekolah"("id") ON DELETE CASCADE ON UPDATE CASCADE;


-- ==========================================================================
-- KONFIGURASI SEKOLAH AWAL
-- !! KOORDINAT di bawah hanya nilai awal. Ukur titik gerbang/halaman sekolah sebenarnya
-- !! (Google Maps -> klik kanan -> salin koordinat) lalu ubah lewat menu Operator.
-- ==========================================================================
INSERT INTO "konfigurasi_sekolah" ("id","nama_sekolah","lat_sekolah","lng_sekolah","radius_meter","batas_hadir","batas_alpa","batas_pengajuan","ambang_akurasi_gps","retensi_gps_bulan","retensi_foto_bulan","updated_at")
VALUES (1,'SMP Negeri 292 Jakarta Barat',-6.1539,106.7318,70,'06:30:00','07:00:00','07:30:00',50,1,3,CURRENT_TIMESTAMP)
ON CONFLICT ("id") DO NOTHING;

-- ==========================================================================
-- ROW LEVEL SECURITY
-- Backend memakai koneksi Postgres/Prisma (pemilik tabel) dan service_role: keduanya melewati RLS.
-- Tanpa policy apa pun, klien lain (anon/authenticated lewat Data API Supabase) TIDAK bisa
-- membaca/menulis tabel-tabel ini.
-- ==========================================================================
ALTER TABLE "public"."pengguna" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."wali_kelas" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."kelas" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."admin_penugasan_kelas" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."siswa" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."absensi" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."lokasi_gps" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."pengajuan_foto" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."pengajuan" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."lampiran" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."laporan_kendala" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."notifikasi" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."audit_log" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."konfigurasi_sekolah" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."hari_libur" ENABLE ROW LEVEL SECURITY;

-- Batas ukuran & tipe berkas di level bucket (lapis pertahanan kedua, selain verifikasi di server).
-- Pastikan kedua bucket sudah dibuat (Public bucket = OFF) lebih dulu di Storage.
UPDATE storage.buckets
   SET public = false,
       file_size_limit = 3145728,                       -- 3 MB
       allowed_mime_types = ARRAY['image/jpeg','image/png','image/webp']
 WHERE id = 'bukti-foto';

UPDATE storage.buckets
   SET public = false,
       file_size_limit = 5242880,                       -- 5 MB
       allowed_mime_types = ARRAY['image/jpeg','image/png','image/webp','application/pdf']
 WHERE id = 'lampiran-surat';
