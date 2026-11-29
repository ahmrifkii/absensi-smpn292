import { Request, Response } from 'express';
import { JenisKendala, StatusKendala } from '@prisma/client';
import { z } from 'zod';
import { AppError, ok } from '../utils/errors';
import * as kendalaService from '../services/kendala.service';

const laporSchema = z.object({
  siswaId: z.number().int().positive().optional(),
  jenisKendala: z.nativeEnum(JenisKendala),
  keterangan: z.string().trim().min(5, 'Keterangan kendala wajib diisi.').max(500),
  pesanError: z.string().trim().max(500).optional(),
  latitude: z.number().min(-90).max(90).optional(),
  longitude: z.number().min(-180).max(180).optional(),
  akurasi: z.number().positive().optional(),
});

const tindakLanjutSchema = z.object({
  aksi: z.enum(['CATAT_PENGGANTI', 'TOLAK']),
  statusPengganti: z.enum(['HADIR', 'TELAT', 'SAKIT', 'IZIN']).optional(),
  alasan: z.string().trim().min(5, 'Alasan tindak lanjut wajib diisi minimal 5 karakter.').max(500),
});

export async function lapor(req: Request, res: Response) {
  const input = laporSchema.parse(req.body);
  const result = await kendalaService.laporkanKendala(req.user!, input);
  return ok(res, result, 'Laporan kendala berhasil disimpan.', 201);
}

export async function list(req: Request, res: Response) {
  const statusParam = typeof req.query.status === 'string' ? req.query.status : undefined;
  const status =
    statusParam && Object.values(StatusKendala).includes(statusParam as StatusKendala)
      ? (statusParam as StatusKendala)
      : undefined;
  const tanggal = typeof req.query.tanggal === 'string' ? req.query.tanggal : undefined;

  const items = await kendalaService.listLaporanKendala(req.user!, { status, tanggal });
  return ok(res, items);
}

export async function tindakLanjut(req: Request, res: Response) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    throw new AppError(400, 'INVALID_ID', 'ID laporan kendala tidak valid.');
  }
  const input = tindakLanjutSchema.parse(req.body);
  const result = await kendalaService.tindakLanjutiKendala(req.user!, id, input);
  return ok(res, result, 'Laporan kendala telah ditindaklanjuti.');
}
