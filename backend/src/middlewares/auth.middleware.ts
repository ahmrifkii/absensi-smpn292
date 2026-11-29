import { NextFunction, Request, Response } from 'express';
import { Role } from '@prisma/client';
import { prisma } from '../config/prisma';
import { verifyAccessToken } from '../utils/jwt';
import { AppError } from '../utils/errors';
import { TtlCache } from '../utils/cache';

// Endpoint yang tetap boleh diakses saat akun wajib ganti password.
const ALLOWED_WHILE_PASSWORD_CHANGE_REQUIRED = new Set(['/me', '/logout', '/change-password']);

interface CachedAuthUser {
  id: number;
  nama: string;
  username: string;
  role: Role;
  isActive: boolean;
  tokenVersion: number;
  mustChangePassword: boolean;
  siswaId?: number;
  nis?: string;
  siswaKelasId?: number;
  siswaDeviceId?: string | null;
  waliKelasId?: number;
  waliKelasKelasId?: number;
  adminKelasIds: number[];
}

const AUTH_CACHE_TTL_MS = 20_000;
const authUserCache = new TtlCache<CachedAuthUser>(2000);

export function invalidateAuthCache(penggunaId: number): void {
  authUserCache.delete(`u:${penggunaId}`);
}

const baseUserSelect = {
  id: true,
  nama: true,
  username: true,
  role: true,
  isActive: true,
  tokenVersion: true,
  mustChangePassword: true,
} as const;

async function fetchFullAuthUser(penggunaId: number): Promise<CachedAuthUser | null> {
  const user = await prisma.pengguna.findUnique({
    where: { id: penggunaId },
    select: {
      ...baseUserSelect,
      siswa: { select: { id: true, nis: true, kelasId: true, deviceId: true } },
      waliKelas: { select: { id: true, kelas: { select: { id: true } } } },
      adminPenugasan: { select: { kelasId: true } },
    },
  });
  if (!user) return null;
  return {
    id: user.id,
    nama: user.nama,
    username: user.username,
    role: user.role,
    isActive: user.isActive,
    tokenVersion: user.tokenVersion,
    mustChangePassword: user.mustChangePassword,
    siswaId: user.siswa?.id,
    nis: user.siswa?.nis,
    siswaKelasId: user.siswa?.kelasId,
    siswaDeviceId: user.siswa?.deviceId ?? null,
    waliKelasId: user.waliKelas?.id,
    waliKelasKelasId: user.waliKelas?.kelas?.id,
    adminKelasIds: user.adminPenugasan.map((p) => p.kelasId),
  };
}

/**
 * Mengambil hanya relasi yang sesuai role pada token untuk memangkas jumlah query per request
 * (1-2 query alih-alih 4 query saat jam masuk sibuk).
 */
async function loadAuthUserFromDb(penggunaId: number, roleHint: Role): Promise<CachedAuthUser | null> {
  if (roleHint === Role.SISWA) {
    const user = await prisma.pengguna.findUnique({
      where: { id: penggunaId },
      select: {
        ...baseUserSelect,
        siswa: { select: { id: true, nis: true, kelasId: true, deviceId: true } },
      },
    });
    if (!user) return null;
    if (user.role !== roleHint) return fetchFullAuthUser(penggunaId);
    return {
      id: user.id,
      nama: user.nama,
      username: user.username,
      role: user.role,
      isActive: user.isActive,
      tokenVersion: user.tokenVersion,
      mustChangePassword: user.mustChangePassword,
      siswaId: user.siswa?.id,
      nis: user.siswa?.nis,
      siswaKelasId: user.siswa?.kelasId,
      siswaDeviceId: user.siswa?.deviceId ?? null,
      adminKelasIds: [],
    };
  }

  if (roleHint === Role.WALI_KELAS) {
    const user = await prisma.pengguna.findUnique({
      where: { id: penggunaId },
      select: {
        ...baseUserSelect,
        waliKelas: { select: { id: true, kelas: { select: { id: true } } } },
      },
    });
    if (!user) return null;
    if (user.role !== roleHint) return fetchFullAuthUser(penggunaId);
    return {
      id: user.id,
      nama: user.nama,
      username: user.username,
      role: user.role,
      isActive: user.isActive,
      tokenVersion: user.tokenVersion,
      mustChangePassword: user.mustChangePassword,
      waliKelasId: user.waliKelas?.id,
      waliKelasKelasId: user.waliKelas?.kelas?.id,
      adminKelasIds: [],
    };
  }

  if (roleHint === Role.ADMIN) {
    const user = await prisma.pengguna.findUnique({
      where: { id: penggunaId },
      select: {
        ...baseUserSelect,
        adminPenugasan: { select: { kelasId: true } },
      },
    });
    if (!user) return null;
    if (user.role !== roleHint) return fetchFullAuthUser(penggunaId);
    return {
      id: user.id,
      nama: user.nama,
      username: user.username,
      role: user.role,
      isActive: user.isActive,
      tokenVersion: user.tokenVersion,
      mustChangePassword: user.mustChangePassword,
      adminKelasIds: user.adminPenugasan.map((p) => p.kelasId),
    };
  }

  const user = await prisma.pengguna.findUnique({
    where: { id: penggunaId },
    select: baseUserSelect,
  });
  if (!user) return null;
  if (user.role !== roleHint) return fetchFullAuthUser(penggunaId);
  return {
    id: user.id,
    nama: user.nama,
    username: user.username,
    role: user.role,
    isActive: user.isActive,
    tokenVersion: user.tokenVersion,
    mustChangePassword: user.mustChangePassword,
    adminKelasIds: [],
  };
}

export async function authenticate(req: Request, _res: Response, next: NextFunction) {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      throw new AppError(401, 'UNAUTHORIZED', 'Sesi login diperlukan.');
    }

    const token = authHeader.slice('Bearer '.length).trim();
    if (!token) {
      throw new AppError(401, 'UNAUTHORIZED', 'Token autentikasi kosong.');
    }

    let payload;
    try {
      payload = verifyAccessToken(token);
    } catch {
      throw new AppError(401, 'INVALID_TOKEN', 'Sesi login tidak valid atau telah berakhir.');
    }

    const cacheKey = `u:${payload.sub}`;
    // AUDIT FIX: cache auth hanya dipakai untuk SISWA (beban tertinggi jam masuk);
    // role staf/pejabat/operator selalu membaca DB segar agar pencabutan akses instan.
    let user = payload.role === Role.SISWA ? authUserCache.get(cacheKey) : undefined;

    // Jika cache kosong ATAU tokenVersion/isActive tampak tidak cocok, muat ulang langsung
    // dari DB agar perubahan password/aktivasi akun langsung berlaku tanpa menunggu TTL habis.
    if (!user || !user.isActive || user.tokenVersion !== payload.tv) {
      const fresh = await loadAuthUserFromDb(payload.sub, payload.role);
      if (fresh && fresh.role === Role.SISWA) {
        authUserCache.set(cacheKey, fresh, AUTH_CACHE_TTL_MS);
      } else {
        authUserCache.delete(cacheKey);
      }
      user = fresh ?? undefined;
    }

    if (!user || !user.isActive) {
      throw new AppError(401, 'ACCOUNT_INACTIVE', 'Akun tidak ditemukan atau dinonaktifkan.');
    }

    // Token lama (sebelum ganti/reset password atau penonaktifan) otomatis tidak berlaku.
    if (payload.tv !== user.tokenVersion) {
      throw new AppError(401, 'INVALID_TOKEN', 'Sesi login telah berakhir. Silakan login kembali.');
    }

    if (
      user.mustChangePassword &&
      !(req.baseUrl === '/api/auth' && ALLOWED_WHILE_PASSWORD_CHANGE_REQUIRED.has(req.path))
    ) {
      throw new AppError(
        403,
        'PASSWORD_CHANGE_REQUIRED',
        'Anda wajib mengganti kata sandi awal sebelum melanjutkan.'
      );
    }

    req.user = {
      penggunaId: user.id,
      nama: user.nama,
      username: user.username,
      role: user.role,
      siswaId: user.siswaId,
      nis: user.nis,
      siswaKelasId: user.siswaKelasId,
      siswaDeviceId: user.siswaDeviceId,
      waliKelasId: user.waliKelasId,
      waliKelasKelasId: user.waliKelasKelasId,
      adminKelasIds: user.adminKelasIds,
      deviceId: payload.did,
    };

    next();
  } catch (err) {
    next(err);
  }
}
