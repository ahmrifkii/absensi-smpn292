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
CREATE INDEX "pengajuan_absensi_id_status_idx" ON "pengajuan"("absensi_id", "status");

-- CreateIndex
CREATE INDEX "pengajuan_tanggal_status_idx" ON "pengajuan"("tanggal", "status");

-- CreateIndex
CREATE INDEX "laporan_kendala_siswa_id_tanggal_status_idx" ON "laporan_kendala"("siswa_id", "tanggal", "status");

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
-- SEED DATA DEMO SMP NEGERI 292 JAKARTA BARAT (31 AKUN / 6 STAKEHOLDER)
-- Password default seluruh akun demo: smpn292@2026
-- Dapat dijalankan langsung di Supabase SQL Editor (1 klik / idempoten).
-- ==========================================================================

INSERT INTO "konfigurasi_sekolah" ("id", "nama_sekolah", "lat_sekolah", "lng_sekolah", "radius_meter", "batas_hadir", "batas_alpa", "batas_pengajuan", "ambang_akurasi_gps", "retensi_gps_bulan", "retensi_foto_bulan", "updated_at")
VALUES (1, 'SMP Negeri 292 Jakarta Barat', -6.1539, 106.7318, 70, '06:30:00', '07:00:00', '07:30:00', 50, 1, 3, CURRENT_TIMESTAMP)
ON CONFLICT ("id") DO UPDATE SET "nama_sekolah" = EXCLUDED."nama_sekolah";

INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Operator Utama SMPN 292', 'operator1', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'OPERATOR'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Operator Tata Usaha SMPN 292', 'operator2', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'OPERATOR'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Drs. H. Ahmad Fauzi, M.Pd.', 'kepsek', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'KEPALA_SEKOLAH'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Dra. Ratna Kusuma', 'wakasek', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'WAKIL_KEPALA_SEKOLAH'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Siti Rahma (Admin Piket 1)', 'admin_piket_1', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'ADMIN'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Rizky Pratama (Admin Piket 2)', 'admin_piket_2', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'ADMIN'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;

INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Ibu Rina Sari, S.Pd.', 'wali_7a', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'WALI_KELAS'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "wali_kelas" ("pengguna_id", "nip")
SELECT "id", '198501012010011001' FROM "pengguna" WHERE "username" = 'wali_7a'
ON CONFLICT ("nip") DO NOTHING;
INSERT INTO "kelas" ("nama_kelas", "wali_kelas_id")
SELECT 'VII A', wk."id"
FROM "wali_kelas" wk
JOIN "pengguna" p ON p."id" = wk."pengguna_id"
WHERE p."username" = 'wali_7a'
ON CONFLICT ("nama_kelas") DO UPDATE SET "wali_kelas_id" = EXCLUDED."wali_kelas_id";
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Aditya Pratama', 'aditya.pratama', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292001', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'aditya.pratama' AND kl."nama_kelas" = 'VII A'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Nadia Putri', 'siswa_7a_2', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292002', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_7a_2' AND kl."nama_kelas" = 'VII A'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Fajar Ramadhan', 'siswa_7a_3', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292003', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_7a_3' AND kl."nama_kelas" = 'VII A'
ON CONFLICT ("nis") DO NOTHING;

INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Bapak Hendra Wijaya, S.Pd.', 'wali_7b', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'WALI_KELAS'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "wali_kelas" ("pengguna_id", "nip")
SELECT "id", '198502022010011002' FROM "pengguna" WHERE "username" = 'wali_7b'
ON CONFLICT ("nip") DO NOTHING;
INSERT INTO "kelas" ("nama_kelas", "wali_kelas_id")
SELECT 'VII B', wk."id"
FROM "wali_kelas" wk
JOIN "pengguna" p ON p."id" = wk."pengguna_id"
WHERE p."username" = 'wali_7b'
ON CONFLICT ("nama_kelas") DO UPDATE SET "wali_kelas_id" = EXCLUDED."wali_kelas_id";
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Bima Sakti', 'siswa_7b_1', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292004', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_7b_1' AND kl."nama_kelas" = 'VII B'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Citra Kirana', 'siswa_7b_2', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292005', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_7b_2' AND kl."nama_kelas" = 'VII B'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Dimas Pratama', 'siswa_7b_3', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292006', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_7b_3' AND kl."nama_kelas" = 'VII B'
ON CONFLICT ("nis") DO NOTHING;

INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Ibu Dewi Lestari, S.Pd.', 'wali_8a', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'WALI_KELAS'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "wali_kelas" ("pengguna_id", "nip")
SELECT "id", '198603032011011003' FROM "pengguna" WHERE "username" = 'wali_8a'
ON CONFLICT ("nip") DO NOTHING;
INSERT INTO "kelas" ("nama_kelas", "wali_kelas_id")
SELECT 'VIII A', wk."id"
FROM "wali_kelas" wk
JOIN "pengguna" p ON p."id" = wk."pengguna_id"
WHERE p."username" = 'wali_8a'
ON CONFLICT ("nama_kelas") DO UPDATE SET "wali_kelas_id" = EXCLUDED."wali_kelas_id";
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Eka Wulandari', 'siswa_8a_1', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292007', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_8a_1' AND kl."nama_kelas" = 'VIII A'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Farhan Hakim', 'siswa_8a_2', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292008', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_8a_2' AND kl."nama_kelas" = 'VIII A'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Gita Savitri', 'siswa_8a_3', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292009', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_8a_3' AND kl."nama_kelas" = 'VIII A'
ON CONFLICT ("nis") DO NOTHING;

INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Bapak Agus Santoso, S.Pd.', 'wali_8b', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'WALI_KELAS'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "wali_kelas" ("pengguna_id", "nip")
SELECT "id", '198604042011011004' FROM "pengguna" WHERE "username" = 'wali_8b'
ON CONFLICT ("nip") DO NOTHING;
INSERT INTO "kelas" ("nama_kelas", "wali_kelas_id")
SELECT 'VIII B', wk."id"
FROM "wali_kelas" wk
JOIN "pengguna" p ON p."id" = wk."pengguna_id"
WHERE p."username" = 'wali_8b'
ON CONFLICT ("nama_kelas") DO UPDATE SET "wali_kelas_id" = EXCLUDED."wali_kelas_id";
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Hana Pertiwi', 'siswa_8b_1', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292010', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_8b_1' AND kl."nama_kelas" = 'VIII B'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Ilham Maulana', 'siswa_8b_2', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292011', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_8b_2' AND kl."nama_kelas" = 'VIII B'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Jihan Aulia', 'siswa_8b_3', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292012', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_8b_3' AND kl."nama_kelas" = 'VIII B'
ON CONFLICT ("nis") DO NOTHING;

INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Ibu Fitri Handayani, S.Pd.', 'wali_9a', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'WALI_KELAS'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "wali_kelas" ("pengguna_id", "nip")
SELECT "id", '198705052012011005' FROM "pengguna" WHERE "username" = 'wali_9a'
ON CONFLICT ("nip") DO NOTHING;
INSERT INTO "kelas" ("nama_kelas", "wali_kelas_id")
SELECT 'IX A', wk."id"
FROM "wali_kelas" wk
JOIN "pengguna" p ON p."id" = wk."pengguna_id"
WHERE p."username" = 'wali_9a'
ON CONFLICT ("nama_kelas") DO UPDATE SET "wali_kelas_id" = EXCLUDED."wali_kelas_id";
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Kevin Wijaya', 'siswa_9a_1', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292013', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_9a_1' AND kl."nama_kelas" = 'IX A'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Laila Nuraini', 'siswa_9a_2', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292014', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_9a_2' AND kl."nama_kelas" = 'IX A'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Muhammad Rizki', 'siswa_9a_3', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292015', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_9a_3' AND kl."nama_kelas" = 'IX A'
ON CONFLICT ("nis") DO NOTHING;

INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Bapak Budi Prasetyo, S.Pd.', 'wali_9b', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'WALI_KELAS'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "wali_kelas" ("pengguna_id", "nip")
SELECT "id", '198706062012011006' FROM "pengguna" WHERE "username" = 'wali_9b'
ON CONFLICT ("nip") DO NOTHING;
INSERT INTO "kelas" ("nama_kelas", "wali_kelas_id")
SELECT 'IX B', wk."id"
FROM "wali_kelas" wk
JOIN "pengguna" p ON p."id" = wk."pengguna_id"
WHERE p."username" = 'wali_9b'
ON CONFLICT ("nama_kelas") DO UPDATE SET "wali_kelas_id" = EXCLUDED."wali_kelas_id";
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Nabila Azzahra', 'siswa_9b_1', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292016', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_9b_1' AND kl."nama_kelas" = 'IX B'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Oscar Saputra', 'siswa_9b_2', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292017', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_9b_2' AND kl."nama_kelas" = 'IX B'
ON CONFLICT ("nis") DO NOTHING;
INSERT INTO "pengguna" ("nama", "username", "password_hash", "role", "updated_at")
VALUES ('Putri Maharani', 'siswa_9b_3', '$2a$10$YALSnprutdGDHGLMHM059O1U3/M4BzgvWylhzqc.HozokvBUsq.Ze', 'SISWA'::"Role", CURRENT_TIMESTAMP)
ON CONFLICT ("username") DO NOTHING;
INSERT INTO "siswa" ("pengguna_id", "nis", "kelas_id")
SELECT p."id", '292018', kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'siswa_9b_3' AND kl."nama_kelas" = 'IX B'
ON CONFLICT ("nis") DO NOTHING;

INSERT INTO "admin_penugasan_kelas" ("admin_pengguna_id", "kelas_id")
SELECT p."id", kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'admin_piket_1' AND kl."nama_kelas" = 'VII A'
ON CONFLICT ("admin_pengguna_id", "kelas_id") DO NOTHING;
INSERT INTO "admin_penugasan_kelas" ("admin_pengguna_id", "kelas_id")
SELECT p."id", kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'admin_piket_1' AND kl."nama_kelas" = 'VII B'
ON CONFLICT ("admin_pengguna_id", "kelas_id") DO NOTHING;
INSERT INTO "admin_penugasan_kelas" ("admin_pengguna_id", "kelas_id")
SELECT p."id", kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'admin_piket_1' AND kl."nama_kelas" = 'VIII A'
ON CONFLICT ("admin_pengguna_id", "kelas_id") DO NOTHING;
INSERT INTO "admin_penugasan_kelas" ("admin_pengguna_id", "kelas_id")
SELECT p."id", kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'admin_piket_2' AND kl."nama_kelas" = 'VIII B'
ON CONFLICT ("admin_pengguna_id", "kelas_id") DO NOTHING;
INSERT INTO "admin_penugasan_kelas" ("admin_pengguna_id", "kelas_id")
SELECT p."id", kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'admin_piket_2' AND kl."nama_kelas" = 'IX A'
ON CONFLICT ("admin_pengguna_id", "kelas_id") DO NOTHING;
INSERT INTO "admin_penugasan_kelas" ("admin_pengguna_id", "kelas_id")
SELECT p."id", kl."id"
FROM "pengguna" p, "kelas" kl
WHERE p."username" = 'admin_piket_2' AND kl."nama_kelas" = 'IX B'
ON CONFLICT ("admin_pengguna_id", "kelas_id") DO NOTHING;

-- Data demo awal (menggunakan tanggal hari ini zona WIB Asia/Jakarta)
WITH today_wib AS (
  SELECT (NOW() AT TIME ZONE 'Asia/Jakarta')::date AS d
)
INSERT INTO "absensi" ("siswa_id", "tanggal", "jam_absen", "status", "sumber_status", "metode", "lokasi_valid", "jarak_meter", "kunci_permintaan", "updated_at")
SELECT s."id", t.d, ((t.d + TIME '06:25:00') AT TIME ZONE 'Asia/Jakarta'), 'HADIR'::"StatusAbsensi", 'ABSEN_SISWA'::"SumberStatus", 'GPS'::"MetodeAbsensi", true, 8.7, 'seed-nadia-today', CURRENT_TIMESTAMP
FROM "siswa" s, today_wib t
WHERE s."nis" = '292002'
ON CONFLICT ("siswa_id", "tanggal") DO NOTHING;

INSERT INTO "lokasi_gps" ("absensi_id", "latitude", "longitude", "akurasi", "is_mocked", "waktu_catat")
SELECT a."id", -6.15392, 106.73184, 14, false, a."jam_absen"
FROM "absensi" a
WHERE a."kunci_permintaan" = 'seed-nadia-today'
ON CONFLICT ("absensi_id") DO NOTHING;

-- Aditya kemarin HADIR GPS & 2 hari lalu TELAT Foto Alternatif Disetujui (hari ini Aditya tetap BELUM_ABSEN untuk demo langsung)
WITH dates_wib AS (
  SELECT ((NOW() AT TIME ZONE 'Asia/Jakarta')::date - 1) AS d1
)
INSERT INTO "absensi" ("siswa_id", "tanggal", "jam_absen", "status", "sumber_status", "metode", "lokasi_valid", "jarak_meter", "kunci_permintaan", "updated_at")
SELECT s."id", dw.d1, ((dw.d1 + TIME '06:22:00') AT TIME ZONE 'Asia/Jakarta'), 'HADIR'::"StatusAbsensi", 'ABSEN_SISWA'::"SumberStatus", 'GPS'::"MetodeAbsensi", true, 12.4, 'seed-aditya-yesterday', CURRENT_TIMESTAMP
FROM "siswa" s, dates_wib dw
WHERE s."nis" = '292001'
ON CONFLICT ("siswa_id", "tanggal") DO NOTHING;

WITH dates_wib AS (
  SELECT ((NOW() AT TIME ZONE 'Asia/Jakarta')::date - 2) AS d2
)
INSERT INTO "absensi" ("siswa_id", "tanggal", "jam_absen", "status", "sumber_status", "metode", "lokasi_valid", "kunci_permintaan", "updated_at")
SELECT s."id", dw.d2, ((dw.d2 + TIME '06:41:00') AT TIME ZONE 'Asia/Jakarta'), 'TELAT'::"StatusAbsensi", 'FOTO_DISETUJUI'::"SumberStatus", 'FOTO_ALTERNATIF'::"MetodeAbsensi", false, 'seed-aditya-twodays', CURRENT_TIMESTAMP
FROM "siswa" s, dates_wib dw
WHERE s."nis" = '292001'
ON CONFLICT ("siswa_id", "tanggal") DO NOTHING;

INSERT INTO "pengajuan_foto" ("siswa_id", "absensi_id", "foto_path", "alasan", "waktu_pengajuan", "status", "pemeriksa_id", "waktu_keputusan", "catatan_keputusan", "kunci_permintaan")
SELECT a."siswa_id", a."id", 'demo/aditya-wajah.jpg', 'GPS gagal membaca lokasi meskipun saya berada di sekolah.', a."jam_absen", 'APPROVED'::"StatusPengajuan", p."id", (a."jam_absen" + INTERVAL '59 minutes'), 'Disetujui sesuai foto wajah di area gerbang sekolah.', 'seed-foto-aditya-twodays'
FROM "absensi" a, "pengguna" p
WHERE a."kunci_permintaan" = 'seed-aditya-twodays' AND p."username" = 'wali_7a'
ON CONFLICT ("kunci_permintaan") DO NOTHING;

-- Fajar Ramadhan (VII A) antrean foto PENDING untuk wali_7a & admin_piket_1
WITH today_wib AS (
  SELECT (NOW() AT TIME ZONE 'Asia/Jakarta')::date AS d
)
INSERT INTO "absensi" ("siswa_id", "tanggal", "status", "updated_at")
SELECT s."id", t.d, 'BELUM_ABSEN'::"StatusAbsensi", CURRENT_TIMESTAMP
FROM "siswa" s, today_wib t
WHERE s."nis" = '292003'
ON CONFLICT ("siswa_id", "tanggal") DO NOTHING;

WITH today_wib AS (
  SELECT (NOW() AT TIME ZONE 'Asia/Jakarta')::date AS d
)
INSERT INTO "pengajuan_foto" ("siswa_id", "absensi_id", "foto_path", "alasan", "waktu_pengajuan", "status", "kunci_permintaan")
SELECT a."siswa_id", a."id", 'demo/fajar-wajah.jpg', 'GPS gagal membaca lokasi meskipun saya berada di sekolah.', ((t.d + TIME '06:25:00') AT TIME ZONE 'Asia/Jakarta'), 'PENDING'::"StatusPengajuan", 'seed-demo-foto-7a-3'
FROM "absensi" a
JOIN "siswa" s ON s."id" = a."siswa_id"
JOIN today_wib t ON a."tanggal" = t.d
WHERE s."nis" = '292003'
ON CONFLICT ("kunci_permintaan") DO NOTHING;

-- Hana Pertiwi (VIII B) antrean foto PENDING untuk wali_8b & admin_piket_2
WITH today_wib AS (
  SELECT (NOW() AT TIME ZONE 'Asia/Jakarta')::date AS d
)
INSERT INTO "absensi" ("siswa_id", "tanggal", "status", "updated_at")
SELECT s."id", t.d, 'BELUM_ABSEN'::"StatusAbsensi", CURRENT_TIMESTAMP
FROM "siswa" s, today_wib t
WHERE s."nis" = '292010'
ON CONFLICT ("siswa_id", "tanggal") DO NOTHING;

WITH today_wib AS (
  SELECT (NOW() AT TIME ZONE 'Asia/Jakarta')::date AS d
)
INSERT INTO "pengajuan_foto" ("siswa_id", "absensi_id", "foto_path", "alasan", "waktu_pengajuan", "status", "kunci_permintaan")
SELECT a."siswa_id", a."id", 'demo/hana-wajah.jpg', 'Sinyal GPS di kelas VIII B tidak terdeteksi.', ((t.d + TIME '06:27:00') AT TIME ZONE 'Asia/Jakarta'), 'PENDING'::"StatusPengajuan", 'seed-demo-foto-8b-1'
FROM "absensi" a
JOIN "siswa" s ON s."id" = a."siswa_id"
JOIN today_wib t ON a."tanggal" = t.d
WHERE s."nis" = '292010'
ON CONFLICT ("kunci_permintaan") DO NOTHING;
