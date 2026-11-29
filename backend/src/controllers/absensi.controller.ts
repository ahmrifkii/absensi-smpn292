import { Request, Response } from 'express';
import { z } from 'zod';
import { AppError, ok } from '../utils/errors';
import * as absensiService from '../services/absensi.service';
import { sanitizeFileName } from '../utils/security';

const absenGpsSchema = z.object({
  latitude: z.number().min(-90, 'Latitude tidak valid.').max(90, 'Latitude tidak valid.'),
  longitude: z.number().min(-180, 'Longitude tidak valid.').max(180, 'Longitude tidak valid.'),
  akurasi: z.number().min(0, 'Akurasi GPS tidak valid.').max(100_000, 'Akurasi GPS tidak valid.'),
  isMocked: z.boolean(),
  kunciPermintaan: z.string().trim().min(8, 'kunciPermintaan wajib diisi.').max(100),
  // deviceId dari body diabaikan (diambil dari klaim token); dipertahankan agar klien lama tetap valid
  deviceId: z.string().trim().max(200).optional(),
});

export async function absenGps(req: Request, res: Response) {
  const input = absenGpsSchema.parse(req.body);
  const result = await absensiService.submitAbsenGps(req.user!, input);
  return ok(res, result, 'Absensi GPS berhasil dicatat.', result.idempotentReplay ? 200 : 201);
}

export async function statusHariIni(req: Request, res: Response) {
  const result = await absensiService.getStatusHariIniSiswa(req.user!);
  return ok(res, result);
}

export async function riwayatSiswa(req: Request, res: Response) {
  const bulan = typeof req.query.bulan === 'string' ? req.query.bulan : undefined;
  const result = await absensiService.getRiwayatSiswa(req.user!, bulan);
  return ok(res, result);
}

export async function eksporExcel(req: Request, res: Response) {
  const tanggalMulai = req.query.tanggalMulai;
  const tanggalAkhir = req.query.tanggalAkhir;
  if (typeof tanggalMulai !== 'string' || typeof tanggalAkhir !== 'string') {
    throw new AppError(400, 'INVALID_QUERY', 'Parameter tanggalMulai dan tanggalAkhir wajib diisi.');
  }

  const { buffer, fileName } = await absensiService.exportExcelKelas(
    req.user!,
    tanggalMulai,
    tanggalAkhir
  );

  res.setHeader(
    'Content-Type',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
  );
  res.setHeader('Content-Disposition', `attachment; filename="${sanitizeFileName(fileName)}"`);
  return res.status(200).send(buffer);
}

export async function eksporExcelSekolah(req: Request, res: Response) {
  const tanggalMulai = req.query.tanggalMulai;
  const tanggalAkhir = req.query.tanggalAkhir;
  if (typeof tanggalMulai !== 'string' || typeof tanggalAkhir !== 'string') {
    throw new AppError(400, 'INVALID_QUERY', 'Parameter tanggalMulai dan tanggalAkhir wajib diisi.');
  }
  const kelasIdNum = req.query.kelasId ? Number(req.query.kelasId) : undefined;
  if (kelasIdNum !== undefined && (!Number.isInteger(kelasIdNum) || kelasIdNum <= 0)) {
    throw new AppError(400, 'INVALID_QUERY', 'kelasId tidak valid.');
  }

  const { buffer, fileName } = await absensiService.exportExcelSekolah(
    tanggalMulai,
    tanggalAkhir,
    kelasIdNum
  );

  res.setHeader(
    'Content-Type',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
  );
  res.setHeader('Content-Disposition', `attachment; filename="${sanitizeFileName(fileName)}"`);
  return res.status(200).send(buffer);
}
