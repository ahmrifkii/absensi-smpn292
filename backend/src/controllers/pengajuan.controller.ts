import { Request, Response } from 'express';
import { JenisBukti, JenisPengajuan, StatusPengajuan } from '@prisma/client';
import { z } from 'zod';
import { AppError, ok } from '../utils/errors';
import * as pengajuanService from '../services/pengajuan.service';

const isoDateSchema = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Format tanggal harus YYYY-MM-DD.');

const ajukanSchema = z.object({
  jenis: z.nativeEnum(JenisPengajuan),
  alasan: z.string().trim().min(5, 'Alasan pengajuan wajib diisi minimal 5 karakter.').max(500),
  tanggalMulai: isoDateSchema.optional(),
  tanggalSelesai: isoDateSchema.optional(),
  lampiran: z
    .array(
      z.object({
        jenisBukti: z.nativeEnum(JenisBukti),
        namaFile: z.string().trim().min(1).max(120),
        path: z.string().trim().min(5).max(200),
      })
    )
    .min(1, 'Minimal 1 berkas lampiran wajib diunggah.')
    .max(5, 'Maksimal 5 berkas lampiran.'),
});

const keputusanSchema = z.object({
  keputusan: z.enum(['APPROVED', 'REJECTED']),
  catatanKeputusan: z.string().trim().max(500).optional(),
});

export async function ajukan(req: Request, res: Response) {
  const input = ajukanSchema.parse(req.body);
  const result = await pengajuanService.ajukanSakitIzin(req.user!, input);
  return ok(res, result, 'Pengajuan sakit/izin berhasil dikirim.', 201);
}

export async function list(req: Request, res: Response) {
  const statusParam = typeof req.query.status === 'string' ? req.query.status : undefined;
  const status =
    statusParam && Object.values(StatusPengajuan).includes(statusParam as StatusPengajuan)
      ? (statusParam as StatusPengajuan)
      : undefined;
  const tanggal = typeof req.query.tanggal === 'string' ? req.query.tanggal : undefined;

  const items = await pengajuanService.listPengajuanSakitIzin(req.user!, { status, tanggal });
  return ok(res, items);
}

export async function detail(req: Request, res: Response) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    throw new AppError(400, 'INVALID_ID', 'ID pengajuan tidak valid.');
  }
  const item = await pengajuanService.getDetailPengajuanSakitIzin(req.user!, id);
  return ok(res, item);
}

export async function putuskan(req: Request, res: Response) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    throw new AppError(400, 'INVALID_ID', 'ID pengajuan tidak valid.');
  }
  const input = keputusanSchema.parse(req.body);
  const result = await pengajuanService.putuskanPengajuanSakitIzin(req.user!, id, input);
  return ok(res, result, 'Keputusan pengajuan berhasil disimpan.');
}
