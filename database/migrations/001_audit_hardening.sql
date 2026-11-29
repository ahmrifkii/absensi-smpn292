-- ==========================================================================
-- MIGRASI 001 - Audit hardening (untuk database YANG SUDAH ADA / sudah di-seed demo)
-- Aman dijalankan ulang (idempoten). Jalankan di Supabase SQL Editor SEBELUM deploy kode baru.
-- Alternatif: `npx prisma db push` memakai backend/prisma/schema.prisma yang sudah diperbarui
-- (tetap jalankan bagian RLS, bucket, dan reset akun di bawah secara manual).
-- ==========================================================================
BEGIN;

-- 1. Kolom keamanan baru
ALTER TABLE "pengguna" ADD COLUMN IF NOT EXISTS "must_change_password" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "pengguna" ADD COLUMN IF NOT EXISTS "failed_login_count" INTEGER NOT NULL DEFAULT 0;
ALTER TABLE "pengguna" ADD COLUMN IF NOT EXISTS "locked_until" TIMESTAMP(3);
ALTER TABLE "pengguna" ADD COLUMN IF NOT EXISTS "token_version" INTEGER NOT NULL DEFAULT 0;

-- 2. 1 perangkat = 1 akun siswa. Jika ada duplikasi lama, pertahankan ikatan siswa dengan id terkecil
--    dan lepaskan sisanya (mereka akan terikat ulang saat login berikutnya / lewat reset perangkat).
UPDATE "siswa" s
   SET "device_id" = NULL, "device_bound_at" = NULL
 WHERE "device_id" IS NOT NULL
   AND "id" NOT IN (SELECT MIN("id") FROM "siswa" WHERE "device_id" IS NOT NULL GROUP BY "device_id");
CREATE UNIQUE INDEX IF NOT EXISTS "siswa_device_id_key" ON "siswa"("device_id");

-- 3. Index tambahan untuk dashboard antrean & query trafik tinggi
CREATE INDEX IF NOT EXISTS "laporan_kendala_tanggal_status_idx" ON "laporan_kendala"("tanggal", "status");
CREATE INDEX IF NOT EXISTS "pengguna_role_is_active_idx" ON "pengguna"("role", "is_active");
CREATE INDEX IF NOT EXISTS "pengajuan_foto_status_waktu_pengajuan_idx" ON "pengajuan_foto"("status", "waktu_pengajuan");
CREATE INDEX IF NOT EXISTS "pengajuan_siswa_id_tanggal_status_idx" ON "pengajuan"("siswa_id", "tanggal", "status");

-- 4. WAJIBKAN semua akun yang ada mengganti password pada login berikutnya (menghapus dampak
--    password demo "smpn292@2026") dan cabut semua token lama.
--    Diproteksi ledger pada schema terpisah `audit_meta` agar aman bila migrasi ini dijalankan ulang
--    dan tidak mengganggu `prisma migrate diff` pada schema `public`.
CREATE SCHEMA IF NOT EXISTS "audit_meta";
CREATE TABLE IF NOT EXISTS "audit_meta"."applied_migrations" (
  "name" TEXT PRIMARY KEY,
  "applied_at" TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM "audit_meta"."applied_migrations" WHERE "name" = '001_force_password_rotation'
  ) THEN
    UPDATE "pengguna"
       SET "must_change_password" = true,
           "token_version" = "token_version" + 1;
    INSERT INTO "audit_meta"."applied_migrations" ("name")
    VALUES ('001_force_password_rotation');
  END IF;
END $$;

COMMIT;

-- 5. Row Level Security (di luar transaksi agar tabel yang belum ada tidak menggagalkan semuanya)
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

-- 6. Batas ukuran/tipe berkas bucket (lapis pertahanan kedua, selain verifikasi di server).
--    Pastikan kedua bucket sudah dibuat (Public bucket = OFF) lebih dulu di Storage;
--    blok di bawah akan gagal eksplisit apabila salah satu bucket belum dibuat.
DO $$
DECLARE
  v_updated INT;
BEGIN
  UPDATE storage.buckets
     SET public = false,
         file_size_limit = 3145728,                       -- 3 MB
         allowed_mime_types = ARRAY['image/jpeg','image/png','image/webp']
   WHERE id = 'bukti-foto';
  GET DIAGNOSTICS v_updated = ROW_COUNT;
  IF v_updated = 0 THEN
    RAISE EXCEPTION 'Bucket private "bukti-foto" belum ada di Supabase Storage. Buat bucket terlebih dahulu lalu jalankan ulang migrasi.';
  END IF;

  UPDATE storage.buckets
     SET public = false,
         file_size_limit = 5242880,                       -- 5 MB
         allowed_mime_types = ARRAY['image/jpeg','image/png','image/webp','application/pdf']
   WHERE id = 'lampiran-surat';
  GET DIAGNOSTICS v_updated = ROW_COUNT;
  IF v_updated = 0 THEN
    RAISE EXCEPTION 'Bucket private "lampiran-surat" belum ada di Supabase Storage. Buat bucket terlebih dahulu lalu jalankan ulang migrasi.';
  END IF;
END $$;
