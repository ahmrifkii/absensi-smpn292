import { Request, Response } from 'express';
import { Role } from '@prisma/client';
import { z } from 'zod';
import { AppError, ok } from '../utils/errors';
import * as masterService from '../services/master.service';

const createKelasSchema = z.object({
  namaKelas: z.string().trim().min(1).max(20),
  waliKelasId: z.number().int().positive().optional(),
});

const createPenggunaSchema = z.object({
  nama: z.string().trim().min(2),
  username: z.string().trim().min(3),
  password: z.string().min(6),
  role: z.nativeEnum(Role),
  nis: z.string().trim().min(4).optional(),
  nip: z.string().trim().min(4).optional(),
  kelasId: z.number().int().positive().optional(),
  kelasIds: z.array(z.number().int().positive()).optional(),
});

const createSiswaSchema = z.object({
  nama: z.string().trim().min(2),
  username: z.string().trim().min(3),
  password: z.string().min(6),
  nis: z.string().trim().min(4),
  kelasId: z.number().int().positive(),
});

const resetDeviceSchema = z.object({
  alasan: z.string().trim().min(3).optional(),
});

const adminPenugasanSchema = z.object({
  adminPenggunaId: z.number().int().positive(),
  kelasId: z.number().int().positive(),
});

const hariLiburSchema = z.object({
  tanggal: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Format tanggal YYYY-MM-DD.'),
  keterangan: z.string().trim().min(2),
});

const konfigurasiSchema = z.object({
  namaSekolah: z.string().trim().min(3).optional(),
  latSekolah: z.number().min(-90).max(90).optional(),
  lngSekolah: z.number().min(-180).max(180).optional(),
  radiusMeter: z.number().int().min(10).max(500).optional(),
  batasHadir: z.string().regex(/^\d{2}:\d{2}:\d{2}$/).optional(),
  batasAlpa: z.string().regex(/^\d{2}:\d{2}:\d{2}$/).optional(),
  batasPengajuan: z.string().regex(/^\d{2}:\d{2}:\d{2}$/).optional(),
  ambangAkurasiGPS: z.number().min(5).max(500).optional(),
  retensiGPSBulan: z.number().int().min(1).max(12).optional(),
  retensiFotoBulan: z.number().int().min(1).max(24).optional(),
});

export async function getKelas(_req: Request, res: Response) {
  return ok(res, await masterService.listKelas());
}

export async function postKelas(req: Request, res: Response) {
  const input = createKelasSchema.parse(req.body);
  return ok(res, await masterService.createKelas(input), 'Kelas ditambahkan.', 201);
}

export async function getSiswa(req: Request, res: Response) {
  const kelasId = req.query.kelasId ? Number(req.query.kelasId) : undefined;
  return ok(
    res,
    await masterService.listSiswa(Number.isInteger(kelasId) ? kelasId : undefined)
  );
}

export async function postSiswa(req: Request, res: Response) {
  const input = createSiswaSchema.parse(req.body);
  return ok(res, await masterService.createSiswa(req.user!, input), 'Siswa ditambahkan.', 201);
}

export async function postResetDevice(req: Request, res: Response) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    throw new AppError(400, 'INVALID_ID', 'ID siswa tidak valid.');
  }
  const { alasan } = resetDeviceSchema.parse(req.body ?? {});
  return ok(
    res,
    await masterService.resetDeviceSiswa(req.user!, id, alasan),
    'Ikatan perangkat siswa berhasil direset.'
  );
}

export async function getAdminPenugasan(_req: Request, res: Response) {
  return ok(res, await masterService.listAdminPenugasan());
}

export async function postAdminPenugasan(req: Request, res: Response) {
  const input = adminPenugasanSchema.parse(req.body);
  return ok(
    res,
    await masterService.addAdminPenugasan(req.user!, input),
    'Penugasan kelas admin ditambahkan.',
    201
  );
}

export async function deleteAdminPenugasan(req: Request, res: Response) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    throw new AppError(400, 'INVALID_ID', 'ID penugasan tidak valid.');
  }
  return ok(res, await masterService.removeAdminPenugasan(id));
}

export async function getHariLibur(_req: Request, res: Response) {
  return ok(res, await masterService.listHariLibur());
}

export async function postHariLibur(req: Request, res: Response) {
  const input = hariLiburSchema.parse(req.body);
  return ok(
    res,
    await masterService.addHariLibur(req.user!, input),
    'Hari libur ditambahkan.',
    201
  );
}

export async function deleteHariLibur(req: Request, res: Response) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    throw new AppError(400, 'INVALID_ID', 'ID hari libur tidak valid.');
  }
  return ok(res, await masterService.deleteHariLibur(id));
}

export async function getKonfigurasi(_req: Request, res: Response) {
  return ok(res, await masterService.getKonfigurasi());
}

export async function putKonfigurasi(req: Request, res: Response) {
  const input = konfigurasiSchema.parse(req.body);
  return ok(
    res,
    await masterService.updateKonfigurasi(req.user!, input),
    'Konfigurasi sekolah diperbarui.'
  );
}

export async function getAuditLogs(req: Request, res: Response) {
  const limit = req.query.limit ? Number(req.query.limit) : 100;
  return ok(res, await masterService.listAuditLogs(Number.isInteger(limit) ? limit : 100));
}

export async function getPengguna(req: Request, res: Response) {
  const rawRole = req.query.role ? String(req.query.role) : undefined;
  const parsedRole = rawRole ? z.nativeEnum(Role).parse(rawRole) : undefined;
  return ok(res, await masterService.listPengguna(parsedRole));
}

export async function postPengguna(req: Request, res: Response) {
  const input = createPenggunaSchema.parse(req.body);
  return ok(res, await masterService.createPengguna(req.user!, input), 'Akun pengguna ditambahkan.', 201);
}
