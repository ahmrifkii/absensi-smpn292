import bcrypt from 'bcryptjs';
import { Role } from '@prisma/client';
import { prisma } from '../config/prisma';
import { AppError } from '../utils/errors';
import { signAccessToken } from '../utils/jwt';
import { AuthUserContext } from '../types/express';

const userProfileInclude = {
  siswa: {
    include: {
      kelas: { select: { id: true, namaKelas: true } },
    },
  },
  waliKelas: {
    include: {
      kelas: { select: { id: true, namaKelas: true } },
    },
  },
  adminPenugasan: {
    include: {
      kelas: { select: { id: true, namaKelas: true } },
    },
  },
};

/**
 * Mendukung login dengan ID berbeda sesuai role:
 * username (semua role), NIS (siswa), atau NIP (wali kelas).
 */
async function findUserForLogin(identifier: string) {
  const byUsername = await prisma.pengguna.findUnique({
    where: { username: identifier },
    include: userProfileInclude,
  });
  if (byUsername) return byUsername;

  const byNis = await prisma.siswa.findUnique({
    where: { nis: identifier },
    select: { penggunaId: true },
  });
  const byNip =
    byNis ??
    (await prisma.waliKelas.findUnique({
      where: { nip: identifier },
      select: { penggunaId: true },
    }));

  if (!byNip) return null;

  return prisma.pengguna.findUnique({
    where: { id: byNip.penggunaId },
    include: userProfileInclude,
  });
}

export async function loginUser(input: {
  username: string;
  password: string;
  deviceId?: string;
}) {
  const cleanIdentifier = input.username.trim();
  const user = await findUserForLogin(cleanIdentifier);

  // UC-01 Alur Alternatif A1: pesan kesalahan generik tanpa menyebut bagian yang salah
  if (!user || !user.isActive) {
    throw new AppError(401, 'INVALID_CREDENTIALS', 'Username atau password tidak sesuai.');
  }

  const passwordValid = await bcrypt.compare(input.password, user.passwordHash);
  if (!passwordValid) {
    throw new AppError(401, 'INVALID_CREDENTIALS', 'Username atau password tidak sesuai.');
  }

  // Pengaman Anti-Titip-Absen: Device binding untuk Siswa pada perangkat mobile
  if (user.role === Role.SISWA && user.siswa && input.deviceId) {
    const cleanDeviceId = input.deviceId.trim();
    if (!user.siswa.deviceId) {
      await prisma.siswa.update({
        where: { id: user.siswa.id },
        data: {
          deviceId: cleanDeviceId,
          deviceBoundAt: new Date(),
        },
      });
    } else if (user.siswa.deviceId !== cleanDeviceId) {
      throw new AppError(
        403,
        'DEVICE_MISMATCH',
        'Akun siswa terikat pada perangkat lain. Hubungi Operator Sekolah untuk reset perangkat.'
      );
    }
  }

  const accessToken = signAccessToken({
    sub: user.id,
    role: user.role,
    username: user.username,
  });

  return {
    accessToken,
    user: {
      id: user.id,
      nama: user.nama,
      username: user.username,
      role: user.role,
      siswa: user.siswa
        ? {
            id: user.siswa.id,
            nis: user.siswa.nis,
            kelasId: user.siswa.kelasId,
            namaKelas: user.siswa.kelas.namaKelas,
            deviceBound: Boolean(user.siswa.deviceId || input.deviceId),
          }
        : null,
      waliKelas: user.waliKelas
        ? {
            id: user.waliKelas.id,
            nip: user.waliKelas.nip,
            kelasId: user.waliKelas.kelas?.id ?? null,
            namaKelas: user.waliKelas.kelas?.namaKelas ?? null,
          }
        : null,
      adminKelas: user.adminPenugasan.map((item) => ({
        kelasId: item.kelas.id,
        namaKelas: item.kelas.namaKelas,
      })),
    },
  };
}

export async function getMeProfile(ctx: AuthUserContext) {
  const user = await prisma.pengguna.findUnique({
    where: { id: ctx.penggunaId },
    include: {
      siswa: {
        include: {
          kelas: { select: { id: true, namaKelas: true } },
        },
      },
      waliKelas: {
        include: {
          kelas: { select: { id: true, namaKelas: true } },
        },
      },
      adminPenugasan: {
        include: {
          kelas: { select: { id: true, namaKelas: true } },
        },
      },
    },
  });

  if (!user) {
    throw new AppError(404, 'USER_NOT_FOUND', 'Pengguna tidak ditemukan.');
  }

  return {
    id: user.id,
    nama: user.nama,
    username: user.username,
    role: user.role,
    siswa: user.siswa
      ? {
          id: user.siswa.id,
          nis: user.siswa.nis,
          kelasId: user.siswa.kelasId,
          namaKelas: user.siswa.kelas.namaKelas,
          deviceBound: Boolean(user.siswa.deviceId),
        }
      : null,
    waliKelas: user.waliKelas
      ? {
          id: user.waliKelas.id,
          nip: user.waliKelas.nip,
          kelasId: user.waliKelas.kelas?.id ?? null,
          namaKelas: user.waliKelas.kelas?.namaKelas ?? null,
        }
      : null,
    adminKelas: user.adminPenugasan.map((item) => ({
      kelasId: item.kelas.id,
      namaKelas: item.kelas.namaKelas,
    })),
  };
}

export async function updateFcmToken(penggunaId: number, fcmToken: string | null) {
  await prisma.pengguna.update({
    where: { id: penggunaId },
    data: { fcmToken },
  });
}
