import { NextFunction, Request, Response } from 'express';
import { prisma } from '../config/prisma';
import { verifyAccessToken } from '../utils/jwt';
import { AppError } from '../utils/errors';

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

    const user = await prisma.pengguna.findUnique({
      where: { id: payload.sub },
      include: {
        siswa: { select: { id: true, nis: true, kelasId: true } },
        waliKelas: {
          select: {
            id: true,
            kelas: { select: { id: true } },
          },
        },
        adminPenugasan: { select: { kelasId: true } },
      },
    });

    if (!user || !user.isActive) {
      throw new AppError(401, 'ACCOUNT_INACTIVE', 'Akun tidak ditemukan atau dinonaktifkan.');
    }

    req.user = {
      penggunaId: user.id,
      nama: user.nama,
      username: user.username,
      role: user.role,
      siswaId: user.siswa?.id,
      nis: user.siswa?.nis,
      siswaKelasId: user.siswa?.kelasId,
      waliKelasId: user.waliKelas?.id,
      waliKelasKelasId: user.waliKelas?.kelas?.id,
      adminKelasIds: user.adminPenugasan.map((p) => p.kelasId),
    };

    next();
  } catch (err) {
    next(err);
  }
}
