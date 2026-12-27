import { Request, Response } from 'express';
import { Role } from '@prisma/client';
import { z } from 'zod';
import { AppError, ok } from '../utils/errors';
import * as masterService from '../services/master.service';

const createKelasSchema = z.object({
  namaKelas: z.string().trim().min(1).max(20),
  waliKelasId: z.number().int().positive().optional(),
});

const usernameSchema = z
  .string()
  .trim()
  .min(3)
  .max(32)
  .regex(/^[A-Za-z0-9._-]+$/, 'Username hanya boleh huruf, angka, titik, garis bawah, atau tanda hubung.')
  .transform((v) => v.toLowerCase());

const createPenggunaSchema = z.object({
  nama: z.string().trim().min(2).max(120),
  username: usernameSchema,
  password: z.string().min(8, 'Kata sandi awal minimal 8 karakter.').max(128),
  role: z.nativeEnum(Role),
  kelasId: z.number().int().positive().optional(),
  kelasIds: z.array(z.number().int().positive()).optional(),
});

const createSiswaSchema = z.object({
  nama: z.string().trim().min(2).max(120),
  username: usernameSchema,
  password: z.string().min(8, 'Kata sandi awal minimal 8 karakter.').max(128),
  kelasId: z.number().int().positive(),
});

const statusPenggunaSchema = z.object({
  isActive: z.boolean(),
  alasan: z.string().trim().min(3, 'Alasan wajib diisi.').max(300),
});

const updatePenggunaSchema = z.object({
  nama: z.string().trim().min(2, 'Nama minimal 2 karakter.').max(120).optional(),
  username: usernameSchema.optional(),
  role: z.nativeEnum(Role).optional(),
  kelasId: z.number().int().positive().nullable().optional(),
  kelasIds: z.array(z.number().int().positive()).optional(),
  isActive: z.boolean().optional(),
  alasan: z.string().trim().min(3, 'Alasan wajib diisi.').max(300),
});

const resetPasswordSchema = z.object({
  alasan: z.string().trim().min(3, 'Alasan wajib diisi.').max(300),
});

const pindahKelasSchema = z.object({
  kelasId: z.number().int().positive(),
  alasan: z.string().trim().min(3, 'Alasan wajib diisi.').max(300),
});

const tetapkanWaliSchema = z.object({
  waliKelasId: z.number().int().positive().nullable(),
  alasan: z.string().trim().min(3, 'Alasan wajib diisi.').max(300),
});

const hapusAkunSchema = z.object({
  alasan: z.string().trim().min(3, 'Alasan wajib diisi.').max(300),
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
  keterangan: z.string().trim().min(2).max(200),
});

const konfigurasiSchema = z.object({
  namaSekolah: z.string().trim().min(3).optional(),
  latSekolah: z.number().min(-90).max(90).optional(),
  lngSekolah: z.number().min(-180).max(180).optional(),
  radiusMeter: z.number().int().min(10).max(500).optional(),
  batasHadir: z.string().regex(/^([01]\d|2[0-3]):[0-5]\d:[0-5]\d$/).optional(),
  batasAlpa: z.string().regex(/^([01]\d|2[0-3]):[0-5]\d:[0-5]\d$/).optional(),
  batasPengajuan: z.string().regex(/^([01]\d|2[0-3]):[0-5]\d:[0-5]\d$/).optional(),
  ambangAkurasiGPS: z.number().min(5).max(500).optional(),
  retensiGPSBulan: z.number().int().min(1).max(12).optional(),
  retensiFotoBulan: z.number().int().min(1).max(24).optional(),
});

export async function getKelas(_req: Request, res: Response) {
  return ok(res, await masterService.listKelas());
}

export async function postKelas(req: Request, res: Response) {
  const input = createKelasSchema.parse(req.body);
  return ok(res, await masterService.createKelas(req.user!, input), 'Kelas ditambahkan.', 201);
}

export async function getSiswa(req: Request, res: Response) {
  const kelasId = req.query.kelasId ? Number(req.query.kelasId) : undefined;
  const search = typeof req.query.search === 'string' ? req.query.search : undefined;
  const limit = req.query.limit ? Number(req.query.limit) : undefined;
  const offset = req.query.offset ? Number(req.query.offset) : undefined;
  return ok(
    res,
    await masterService.listSiswa(Number.isInteger(kelasId) ? kelasId : undefined, {
      search,
      limit: Number.isInteger(limit) ? limit : undefined,
      offset: Number.isInteger(offset) ? offset : undefined,
    })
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
  return ok(res, await masterService.removeAdminPenugasan(req.user!, id));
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
  return ok(res, await masterService.deleteHariLibur(req.user!, id));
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
  const search = typeof req.query.search === 'string' ? req.query.search : undefined;
  const limit = req.query.limit ? Number(req.query.limit) : undefined;
  const offset = req.query.offset ? Number(req.query.offset) : undefined;
  return ok(
    res,
    await masterService.listPengguna(parsedRole, {
      search,
      limit: Number.isInteger(limit) ? limit : undefined,
      offset: Number.isInteger(offset) ? offset : undefined,
    })
  );
}

export async function postPengguna(req: Request, res: Response) {
  const input = createPenggunaSchema.parse(req.body);
  return ok(res, await masterService.createPengguna(req.user!, input), 'Akun pengguna ditambahkan.', 201);
}

export async function patchPengguna(req: Request, res: Response) {
  const id = parseIdParam(req.params.id, 'pengguna');
  const input = updatePenggunaSchema.parse(req.body);
  return ok(
    res,
    await masterService.updatePengguna(req.user!, id, input),
    'Akun pengguna berhasil diperbarui.'
  );
}

function parseIdParam(raw: string, label: string): number {
  const id = Number(raw);
  if (!Number.isInteger(id) || id <= 0) {
    throw new AppError(400, 'INVALID_ID', `ID ${label} tidak valid.`);
  }
  return id;
}

export async function patchStatusPengguna(req: Request, res: Response) {
  const id = parseIdParam(req.params.id, 'pengguna');
  const input = statusPenggunaSchema.parse(req.body);
  return ok(
    res,
    await masterService.setPenggunaAktif(req.user!, id, input.isActive, input.alasan),
    input.isActive ? 'Akun diaktifkan.' : 'Akun dinonaktifkan.'
  );
}

export async function postResetPassword(req: Request, res: Response) {
  const id = parseIdParam(req.params.id, 'pengguna');
  const input = resetPasswordSchema.parse(req.body);
  return ok(
    res,
    await masterService.resetPasswordPengguna(req.user!, id, input.alasan),
    'Password sementara dibuat. Tampilkan sekali kepada pengguna; wajib diganti saat login.'
  );
}

export async function patchKelasSiswa(req: Request, res: Response) {
  const id = parseIdParam(req.params.id, 'siswa');
  const input = pindahKelasSchema.parse(req.body);
  return ok(
    res,
    await masterService.pindahKelasSiswa(req.user!, id, input.kelasId, input.alasan),
    'Kelas siswa diperbarui.'
  );
}

export async function putWaliKelas(req: Request, res: Response) {
  const id = parseIdParam(req.params.id, 'kelas');
  const input = tetapkanWaliSchema.parse(req.body);
  return ok(
    res,
    await masterService.tetapkanWaliKelas(req.user!, id, input.waliKelasId, input.alasan),
    'Wali kelas diperbarui.'
  );
}

export async function postHapusPengguna(req: Request, res: Response) {
  const id = parseIdParam(req.params.id, 'pengguna');
  const input = hapusAkunSchema.parse(req.body);
  return ok(
    res,
    await masterService.hapusAkun(req.user!, id, input.alasan),
    'Akun berhasil dihapus (dianonimisasi).'
  );
}
