import crypto from 'crypto';
import { Request, Response } from 'express';
import { z } from 'zod';
import { env } from '../config/env';
import { createPrivateUploadUrl } from '../config/supabase';
import { AppError, ok } from '../utils/errors';
import { getWibParts } from '../utils/time';

const signedUploadSchema = z.object({
  jenis: z.enum(['FOTO_ABSEN', 'LAMPIRAN_IZIN']),
  fileName: z.string().trim().min(1).max(120),
});

const ALLOWED_EXTENSIONS = new Set(['jpg', 'jpeg', 'png', 'webp', 'pdf']);

export async function createSignedUpload(req: Request, res: Response) {
  if (!req.user?.siswaId) {
    throw new AppError(403, 'FORBIDDEN', 'Hanya siswa yang dapat mengunggah berkas pengajuan.');
  }

  const input = signedUploadSchema.parse(req.body);
  const extRaw = input.fileName.split('.').pop()?.toLowerCase() ?? '';
  if (!ALLOWED_EXTENSIONS.has(extRaw)) {
    throw new AppError(400, 'INVALID_FILE_TYPE', 'Tipe berkas tidak diizinkan (JPG, PNG, WebP, atau PDF).');
  }
  const ext = extRaw;

  if (input.jenis === 'FOTO_ABSEN' && ext === 'pdf') {
    throw new AppError(400, 'INVALID_IMAGE_FORMAT', 'Bukti foto harus berupa gambar (JPG/PNG/WebP).');
  }

  const wib = getWibParts();
  const uuid = crypto.randomUUID();
  const path = `siswa-${req.user.siswaId}/${wib.dateStr}/${uuid}.${ext}`;
  const bucket =
    input.jenis === 'FOTO_ABSEN' ? env.supabaseBucketFoto : env.supabaseBucketLampiran;

  const signedUrl = await createPrivateUploadUrl(bucket, path);
  const maxBytes =
    input.jenis === 'FOTO_ABSEN' ? env.maxUploadBytesFoto : env.maxUploadBytesLampiran;
  return ok(res, { bucket, path, signedUrl, maxBytes });
}
