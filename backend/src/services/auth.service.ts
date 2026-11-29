import bcrypt from 'bcryptjs';
import { Prisma, Role } from '@prisma/client';
import { prisma } from '../config/prisma';
import { AppError } from '../utils/errors';
import { signAccessToken } from '../utils/jwt';
import { AuthUserContext } from '../types/express';
import { checkPasswordPolicy } from '../utils/security';
import { invalidateAuthCache } from '../middlewares/auth.middleware';

const MAX_FAILED_LOGIN = 5;
const LOCK_MINUTES = 15;
// Hash palsu valid (bcrypt cost 10) agar waktu respons sama baik user ada maupun tidak
const DUMMY_HASH = '$2a$10$ocSujlzqKw/OPm.x2tjOmuL8GOKdT/OPz4p3Cu/pILN2KsiUxBI1u';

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
  const now = new Date();

  // UC-01 Alur Alternatif A1: pesan kesalahan generik tanpa menyebut bagian yang salah.
  // AUDIT FIX: tetap menjalankan bcrypt saat user tidak ada (anti user-enumeration via waktu respons).
  if (!user) {
    await bcrypt.compare(input.password, DUMMY_HASH);
    throw new AppError(401, 'INVALID_CREDENTIALS', 'Username atau password tidak sesuai.');
  }

  // AUDIT FIX: kunci akun sementara setelah gagal berulang (brute force terhadap akun tertentu)
  if (user.lockedUntil && user.lockedUntil > now) {
    throw new AppError(
      429,
      'ACCOUNT_LOCKED',
      'Terlalu banyak percobaan login yang gagal. Coba lagi dalam beberapa menit atau hubungi Operator.'
    );
  }

  const passwordValid = await bcrypt.compare(input.password, user.passwordHash);
  if (!passwordValid || !user.isActive) {
    if (!passwordValid) {
      const updated = await prisma.pengguna.update({
        where: { id: user.id },
        data: { failedLoginCount: { increment: 1 } },
        select: { failedLoginCount: true },
      });
      if (updated.failedLoginCount >= MAX_FAILED_LOGIN) {
        await prisma.pengguna.update({
          where: { id: user.id },
          data: {
            failedLoginCount: 0,
            lockedUntil: new Date(now.getTime() + LOCK_MINUTES * 60_000),
          },
        });
      }
    }
    throw new AppError(401, 'INVALID_CREDENTIALS', 'Username atau password tidak sesuai.');
  }

  if (user.failedLoginCount > 0 || user.lockedUntil) {
    await prisma.pengguna.update({
      where: { id: user.id },
      data: { failedLoginCount: 0, lockedUntil: null },
    });
  }

  // Pengaman Anti-Titip-Absen: Device binding untuk Siswa pada perangkat mobile.
  // AUDIT FIX: 1 perangkat hanya boleh terikat ke 1 akun siswa (siswa.device_id kini UNIQUE)
  // dengan update bersyarat atomik (`WHERE device_id IS NULL`) agar bebas race condition login paralel.
  let boundDeviceId: string | undefined;
  if (user.role === Role.SISWA && user.siswa && input.deviceId) {
    const cleanDeviceId = input.deviceId.trim();
    if (!user.siswa.deviceId) {
      try {
        const bound = await prisma.siswa.updateMany({
          where: { id: user.siswa.id, deviceId: null },
          data: {
            deviceId: cleanDeviceId,
            deviceBoundAt: new Date(),
          },
        });
        if (bound.count === 0) {
          const current = await prisma.siswa.findUnique({
            where: { id: user.siswa.id },
            select: { deviceId: true },
          });
          if (current?.deviceId && current.deviceId !== cleanDeviceId) {
            throw new AppError(
              403,
              'DEVICE_MISMATCH',
              'Akun siswa terikat pada perangkat lain. Hubungi Operator Sekolah untuk reset perangkat.'
            );
          }
        }
      } catch (err) {
        if (err instanceof AppError) throw err;
        if (err instanceof Prisma.PrismaClientKnownRequestError && err.code === 'P2002') {
          throw new AppError(
            409,
            'DEVICE_ALREADY_USED',
            'Perangkat ini sudah terdaftar untuk akun siswa lain. Hubungi Operator Sekolah.'
          );
        }
        throw err;
      }
      invalidateAuthCache(user.id);
      boundDeviceId = cleanDeviceId;
    } else if (user.siswa.deviceId !== cleanDeviceId) {
      throw new AppError(
        403,
        'DEVICE_MISMATCH',
        'Akun siswa terikat pada perangkat lain. Hubungi Operator Sekolah untuk reset perangkat.'
      );
    } else {
      boundDeviceId = cleanDeviceId;
    }
  }

  const accessToken = signAccessToken({
    sub: user.id,
    role: user.role,
    username: user.username,
    tv: user.tokenVersion,
    did: boundDeviceId,
  });

  return {
    accessToken,
    user: {
      id: user.id,
      nama: user.nama,
      username: user.username,
      role: user.role,
      mustChangePassword: user.mustChangePassword,
      siswa: user.siswa
        ? {
            id: user.siswa.id,
            nis: user.siswa.nis,
            kelasId: user.siswa.kelasId,
            namaKelas: user.siswa.kelas.namaKelas,
            deviceBound: Boolean(boundDeviceId),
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

/**
 * Ganti password oleh pengguna sendiri. Mengembalikan token baru (token lama otomatis dicabut
 * lewat tokenVersion) sehingga sesi perangkat ini tidak terputus.
 */
export async function changePassword(
  ctx: AuthUserContext,
  input: { passwordLama: string; passwordBaru: string }
) {
  const user = await prisma.pengguna.findUnique({ where: { id: ctx.penggunaId } });
  if (!user) {
    throw new AppError(404, 'USER_NOT_FOUND', 'Pengguna tidak ditemukan.');
  }

  const oldValid = await bcrypt.compare(input.passwordLama, user.passwordHash);
  if (!oldValid) {
    throw new AppError(400, 'OLD_PASSWORD_INVALID', 'Kata sandi lama tidak sesuai.');
  }
  if (input.passwordLama === input.passwordBaru) {
    throw new AppError(400, 'PASSWORD_UNCHANGED', 'Kata sandi baru harus berbeda dari yang lama.');
  }
  const policy = checkPasswordPolicy(input.passwordBaru, user.username);
  if (!policy.ok) {
    throw new AppError(400, 'WEAK_PASSWORD', policy.message ?? 'Kata sandi terlalu lemah.');
  }

  const passwordHash = await bcrypt.hash(input.passwordBaru, 10);
  const updated = await prisma.pengguna.update({
    where: { id: user.id },
    data: {
      passwordHash,
      mustChangePassword: false,
      failedLoginCount: 0,
      lockedUntil: null,
      tokenVersion: { increment: 1 },
    },
    select: { tokenVersion: true, role: true, username: true },
  });
  invalidateAuthCache(user.id);

  const accessToken = signAccessToken({
    sub: user.id,
    role: updated.role,
    username: updated.username,
    tv: updated.tokenVersion,
    did: ctx.deviceId,
  });

  return { accessToken, mustChangePassword: false };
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
    mustChangePassword: user.mustChangePassword,
    siswa: user.siswa
      ? {
          id: user.siswa.id,
          nis: user.siswa.nis,
          kelasId: user.siswa.kelasId,
          namaKelas: user.siswa.kelas.namaKelas,
          deviceBound: Boolean(ctx.deviceId && user.siswa.deviceId === ctx.deviceId),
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

export async function logoutUser(penggunaId: number) {
  await prisma.pengguna.update({
    where: { id: penggunaId },
    data: {
      tokenVersion: { increment: 1 },
      fcmToken: null,
    },
  });
  invalidateAuthCache(penggunaId);
}
