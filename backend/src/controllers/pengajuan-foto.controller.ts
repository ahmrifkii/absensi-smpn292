import { Request, Response } from 'express';
import { StatusPengajuan } from '@prisma/client';
import { z } from 'zod';
import { AppError, ok } from '../utils/errors';
import * as pengajuanFotoService from '../services/pengajuan-foto.service';

const ajukanFotoSchema = z.object({
  fotoPath: z.string().trim().min(5, 'Bukti foto wajah wajib diunggah.').max(200),
  alasan: z.string().trim().min(5, 'Alasan pengajuan foto wajib diisi minimal 5 karakter.').max(500),
  kunciPermintaan: z.string().trim().min(8, 'kunciPermintaan wajib diisi.').max(100),
  latitude: z.number().min(-90).max(90).optional(),
  longitude: z.number().min(-180).max(180).optional(),
  akurasi: z.number().positive().optional(),
});

const keputusanFotoSchema = z.object({
  keputusan: z.enum(['APPROVED', 'REJECTED']),
  catatanKeputusan: z.string().trim().max(500).optional(),
});

export async function ajukan(req: Request, res: Response) {
  const input = ajukanFotoSchema.parse(req.body);
  const result = await pengajuanFotoService.ajukanFotoAlternatif(req.user!, input);
  return ok(
    res,
    result,
    'Pengajuan foto diterima dan berstatus Menunggu persetujuan admin/guru.',
    result.idempotentReplay ? 200 : 201
  );
}

export async function list(req: Request, res: Response) {
  const statusParam = typeof req.query.status === 'string' ? req.query.status : undefined;
  const status =
    statusParam && Object.values(StatusPengajuan).includes(statusParam as StatusPengajuan)
      ? (statusParam as StatusPengajuan)
      : undefined;
  const tanggal = typeof req.query.tanggal === 'string' ? req.query.tanggal : undefined;

  const items = await pengajuanFotoService.listAntreanFoto(req.user!, { status, tanggal });
  return ok(res, items);
}

export async function detail(req: Request, res: Response) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    throw new AppError(400, 'INVALID_ID', 'ID pengajuan foto tidak valid.');
  }
  const item = await pengajuanFotoService.getDetailPengajuanFoto(req.user!, id);
  return ok(res, item);
}

export async function putuskan(req: Request, res: Response) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    throw new AppError(400, 'INVALID_ID', 'ID pengajuan foto tidak valid.');
  }
  const input = keputusanFotoSchema.parse(req.body);
  const result = await pengajuanFotoService.putuskanPengajuanFoto(req.user!, id, input);
  return ok(res, result, `Keputusan pengajuan foto (${result.status}) berhasil disimpan.`);
}
