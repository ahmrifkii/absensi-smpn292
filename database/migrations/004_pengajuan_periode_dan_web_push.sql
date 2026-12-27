-- Migration 004: Periode rentang surat pada pengajuan sakit/izin & tabel langganan Web Push (VAPID)
-- Sudah diterapkan ke database produksi Supabase (dubozrlgnnibxewtsibv).

-- 1. Tambah nilai enum SURAT_RAWAT_INAP pada public."JenisBukti"
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_enum e
    JOIN pg_type t ON t.oid = e.enumtypid
    JOIN pg_namespace n ON n.oid = t.typnamespace
    WHERE n.nspname = 'public'
      AND t.typname = 'JenisBukti'
      AND e.enumlabel = 'SURAT_RAWAT_INAP'
  ) THEN
    ALTER TYPE public."JenisBukti" ADD VALUE 'SURAT_RAWAT_INAP';
  END IF;
END
$$;

-- 2. Tambah kolom tanggal_mulai & tanggal_selesai pada public.pengajuan
ALTER TABLE public.pengajuan
  ADD COLUMN IF NOT EXISTS tanggal_mulai DATE NULL,
  ADD COLUMN IF NOT EXISTS tanggal_selesai DATE NULL;

-- 3. Tabel langganan Web Push browser/PWA per pengguna (RLS default-deny aktif)
CREATE TABLE IF NOT EXISTS public.web_push_subscription (
  id SERIAL PRIMARY KEY,
  pengguna_id INTEGER NOT NULL REFERENCES public.pengguna(id) ON DELETE CASCADE,
  endpoint TEXT NOT NULL UNIQUE,
  p256dh TEXT NOT NULL,
  auth TEXT NOT NULL,
  user_agent VARCHAR(250),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_web_push_subscription_pengguna_id
  ON public.web_push_subscription(pengguna_id);

ALTER TABLE public.web_push_subscription ENABLE ROW LEVEL SECURITY;
