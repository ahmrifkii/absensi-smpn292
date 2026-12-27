import { randomBytes } from 'crypto';
import bcrypt from 'bcryptjs';
import { Prisma, Role, StatusAbsensi } from '@prisma/client';
import { env } from '../config/env';
import { prisma } from '../config/prisma';
import { removePrivateFiles } from '../config/supabase';
import { AuthUserContext } from '../types/express';
import { AppError } from '../utils/errors';
import { formatDateOnlyUtc, formatTimeWib, getWibParts, parseDateOnlyUtc, parseTimeToSeconds } from '../utils/time';
import { checkPasswordPolicy, generateTempPassword } from '../utils/security';
import {
  getKonfigurasiSekolah,
  getKonfigurasiSekolahCached,
  invalidateHariLiburCache,
  invalidateSchoolConfigCache,
} from './shared-attendance.service';
import { invalidateAuthCache } from '../middlewares/auth.middleware';

export async function listKelas() {
  const rows = await prisma.kelas.findMany({
    include: {
      waliKelas: {
        include: { pengguna: { select: { id: true, nama: true, username: true, isActive: true } } },
      },
      _count: {
        select: {
          siswa: { where: { pengguna: { isActive: true } } },
        },
      },
    },
    orderBy: { namaKelas: 'asc' },
  });

  return rows.map((k) => ({
    id: k.id,
    namaKelas: k.namaKelas,
    jumlahSiswa: k._count.siswa,
    waliKelas: k.waliKelas
      ? {
          id: k.waliKelas.id,
          penggunaId: k.waliKelas.pengguna.id,
          nama: k.waliKelas.pengguna.nama,
          username: k.waliKelas.pengguna.username,
        }
      : null,
  }));
}

export async function createKelas(
  ctx: AuthUserContext,
  input: { namaKelas: string; waliKelasId?: number }
) {
  return prisma.$transaction(async (tx) => {
    const kelas = await tx.kelas.create({
      data: {
        namaKelas: input.namaKelas.trim(),
        waliKelasId: input.waliKelasId ?? null,
      },
    });
    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'TAMBAH_KELAS',
        entitas: 'Kelas',
        idEntitas: kelas.id,
        nilaiBaru: { namaKelas: kelas.namaKelas, waliKelasId: kelas.waliKelasId },
        alasan: 'Pengelolaan master data oleh Operator',
      },
    });
    return kelas;
  });
}

export async function listSiswa(
  kelasId?: number,
  opts?: { search?: string; limit?: number; offset?: number }
) {
  const q = opts?.search?.trim();
  const take =
    opts?.limit !== undefined ? Math.min(Math.max(opts.limit, 1), 500) : undefined;
  const skip = opts?.offset !== undefined && opts.offset > 0 ? opts.offset : undefined;

  const rows = await prisma.siswa.findMany({
    where: {
      ...(kelasId ? { kelasId } : {}),
      ...(q
        ? {
            OR: [
              { pengguna: { nama: { contains: q, mode: 'insensitive' } } },
              { pengguna: { username: { contains: q, mode: 'insensitive' } } },
            ],
          }
        : {}),
    },
    include: {
      pengguna: { select: { id: true, nama: true, username: true, isActive: true } },
      kelas: { select: { id: true, namaKelas: true } },
    },
    orderBy: [{ kelas: { namaKelas: 'asc' } }, { pengguna: { nama: 'asc' } }, { id: 'asc' }],
    ...(take !== undefined ? { take } : {}),
    ...(skip !== undefined ? { skip } : {}),
  });

  return rows.map((s) => ({
    id: s.id,
    penggunaId: s.penggunaId,
    nama: s.pengguna.nama,
    username: s.pengguna.username,
    isActive: s.pengguna.isActive,
    kelasId: s.kelas.id,
    namaKelas: s.kelas.namaKelas,
    deviceBound: Boolean(s.deviceId),
    deviceBoundAt: s.deviceBoundAt ? s.deviceBoundAt.toISOString() : null,
  }));
}

export async function createSiswa(
  ctx: AuthUserContext,
  input: {
    nama: string;
    username: string;
    password: string;
    kelasId: number;
  }
) {
  const cleanUsername = input.username.trim().toLowerCase();
  assertPasswordAllowed(input.password, cleanUsername);
  const passwordHash = await bcrypt.hash(input.password, 10);

  return prisma.$transaction(async (tx) => {
    const pengguna = await tx.pengguna.create({
      data: {
        nama: input.nama.trim(),
        username: cleanUsername,
        passwordHash,
        role: Role.SISWA,
        mustChangePassword: true,
      },
    });

    const siswa = await tx.siswa.create({
      data: {
        penggunaId: pengguna.id,
        kelasId: input.kelasId,
      },
      include: { kelas: { select: { namaKelas: true } } },
    });

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'TAMBAH_SISWA',
        entitas: 'Siswa',
        idEntitas: siswa.id,
        nilaiBaru: { kelas: siswa.kelas.namaKelas },
        alasan: 'Pengelolaan master data oleh Operator',
      },
    });

    return {
      id: siswa.id,
      nama: pengguna.nama,
      username: pengguna.username,
      namaKelas: siswa.kelas.namaKelas,
    };
  });
}

export async function listPengguna(
  role?: Role,
  opts?: { search?: string; limit?: number; offset?: number }
) {
  const q = opts?.search?.trim();
  const take =
    opts?.limit !== undefined ? Math.min(Math.max(opts.limit, 1), 500) : undefined;
  const skip = opts?.offset !== undefined && opts.offset > 0 ? opts.offset : undefined;

  const rows = await prisma.pengguna.findMany({
    where: {
      ...(role ? { role } : {}),
      ...(q
        ? {
            OR: [
              { nama: { contains: q, mode: 'insensitive' } },
              { username: { contains: q, mode: 'insensitive' } },
            ],
          }
        : {}),
    },
    include: {
      siswa: {
        include: { kelas: { select: { id: true, namaKelas: true } } },
      },
      waliKelas: {
        include: { kelas: { select: { id: true, namaKelas: true } } },
      },
      adminPenugasan: {
        include: { kelas: { select: { id: true, namaKelas: true } } },
      },
    },
    orderBy: [{ role: 'asc' }, { nama: 'asc' }],
    ...(take !== undefined ? { take } : {}),
    ...(skip !== undefined ? { skip } : {}),
  });

  return rows.map((u) => ({
    id: u.id,
    nama: u.nama,
    username: u.username,
    role: u.role,
    isActive: u.isActive,
    siswaId: u.siswa?.id ?? null,
    waliKelasId: u.waliKelas?.id ?? null,
    kelasId: u.siswa?.kelas.id ?? u.waliKelas?.kelas?.id ?? null,
    namaKelas: u.siswa?.kelas.namaKelas ?? u.waliKelas?.kelas?.namaKelas ?? null,
    adminKelas: u.adminPenugasan.map((p) => p.kelas.namaKelas),
    adminKelasIds: u.adminPenugasan.map((p) => p.kelas.id),
    deviceBound: Boolean(u.siswa?.deviceId),
  }));
}

export async function createPengguna(
  ctx: AuthUserContext,
  input: {
    nama: string;
    username: string;
    password: string;
    role: Role;
    kelasId?: number;
    kelasIds?: number[];
  }
) {
  if (input.role === Role.SISWA && !input.kelasId) {
    throw new AppError(400, 'VALIDATION_ERROR', 'Akun Siswa wajib memiliki kelas.');
  }

  const cleanUsername = input.username.trim().toLowerCase();
  assertPasswordAllowed(input.password, cleanUsername);
  const passwordHash = await bcrypt.hash(input.password, 10);

  return prisma.$transaction(async (tx) => {
    if (input.role === Role.WALI_KELAS && input.kelasId) {
      const kelasTarget = await tx.kelas.findUnique({ where: { id: input.kelasId } });
      if (kelasTarget?.waliKelasId) {
        throw new AppError(
          409,
          'CLASS_ALREADY_HAS_WALI',
          'Kelas tersebut sudah memiliki wali kelas. Lepaskan wali lama terlebih dahulu.'
        );
      }
    }

    const pengguna = await tx.pengguna.create({
      data: {
        nama: input.nama.trim(),
        username: cleanUsername,
        passwordHash,
        role: input.role,
        mustChangePassword: true,
      },
    });

    if (input.role === Role.SISWA && input.kelasId) {
      await tx.siswa.create({
        data: {
          penggunaId: pengguna.id,
          kelasId: input.kelasId,
        },
      });
    } else if (input.role === Role.WALI_KELAS) {
      const wali = await tx.waliKelas.create({
        data: {
          penggunaId: pengguna.id,
        },
      });
      if (input.kelasId) {
        await tx.kelas.update({
          where: { id: input.kelasId },
          data: { waliKelasId: wali.id },
        });
      }
    } else if (input.role === Role.ADMIN && input.kelasIds?.length) {
      await tx.adminPenugasanKelas.createMany({
        data: input.kelasIds.map((kelasId) => ({
          adminPenggunaId: pengguna.id,
          kelasId,
        })),
        skipDuplicates: true,
      });
    }

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'TAMBAH_PENGGUNA',
        entitas: 'Pengguna',
        idEntitas: pengguna.id,
        nilaiBaru: {
          role: pengguna.role,
          kelasId: input.kelasId ?? null,
        },
        alasan: `Penambahan akun ${pengguna.role} oleh Operator`,
      },
    });

    return {
      id: pengguna.id,
      nama: pengguna.nama,
      username: pengguna.username,
      role: pengguna.role,
    };
  });
}

export async function resetDeviceSiswa(
  ctx: AuthUserContext,
  siswaId: number,
  alasan = 'Reset perangkat siswa oleh Operator'
) {
  const result = await prisma.$transaction(async (tx) => {
    const existing = await tx.siswa.findUnique({ where: { id: siswaId } });
    if (!existing) {
      throw new AppError(404, 'SISWA_NOT_FOUND', 'Siswa tidak ditemukan.');
    }

    const updated = await tx.siswa.update({
      where: { id: siswaId },
      data: { deviceId: null, deviceBoundAt: null },
    });

    await tx.pengguna.update({
      where: { id: existing.penggunaId },
      data: { tokenVersion: { increment: 1 } },
    });

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'RESET_DEVICE_SISWA',
        entitas: 'Siswa',
        idEntitas: siswaId,
        nilaiLama: { deviceId: existing.deviceId },
        nilaiBaru: { deviceId: null },
        alasan,
      },
    });

    return { id: updated.id, penggunaId: existing.penggunaId, deviceBound: false };
  });
  invalidateAuthCache(result.penggunaId);
  return { id: result.id, deviceBound: result.deviceBound };
}

export async function listAdminPenugasan() {
  const [admins, penugasan] = await Promise.all([
    prisma.pengguna.findMany({
      where: { role: Role.ADMIN },
      select: { id: true, nama: true, username: true },
      orderBy: { nama: 'asc' },
    }),
    prisma.adminPenugasanKelas.findMany({
      include: {
        admin: { select: { id: true, nama: true, username: true } },
        kelas: { select: { id: true, namaKelas: true } },
      },
      orderBy: [{ admin: { nama: 'asc' } }, { kelas: { namaKelas: 'asc' } }],
    }),
  ]);

  return { admins, penugasan };
}

export async function addAdminPenugasan(
  ctx: AuthUserContext,
  input: { adminPenggunaId: number; kelasId: number }
) {
  const admin = await prisma.pengguna.findUnique({ where: { id: input.adminPenggunaId } });
  if (!admin || admin.role !== Role.ADMIN) {
    throw new AppError(400, 'INVALID_ADMIN', 'Pengguna bukan memiliki role ADMIN.');
  }

  const created = await prisma.$transaction(async (tx) => {
    const penugasan = await tx.adminPenugasanKelas.create({
      data: {
        adminPenggunaId: input.adminPenggunaId,
        kelasId: input.kelasId,
      },
    });

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'TUGASKAN_ADMIN_KELAS',
        entitas: 'AdminPenugasanKelas',
        idEntitas: penugasan.id,
        nilaiBaru: input,
        alasan: 'Penugasan kelas admin oleh Operator',
      },
    });

    return penugasan;
  });

  invalidateAuthCache(input.adminPenggunaId);
  return created;
}

export async function removeAdminPenugasan(ctx: AuthUserContext, id: number) {
  const result = await prisma.$transaction(async (tx) => {
    const existing = await tx.adminPenugasanKelas.findUnique({ where: { id } });
    if (!existing) {
      throw new AppError(404, 'NOT_FOUND', 'Penugasan tidak ditemukan.');
    }
    await tx.adminPenugasanKelas.delete({ where: { id } });
    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'HAPUS_PENUGASAN_ADMIN_KELAS',
        entitas: 'AdminPenugasanKelas',
        idEntitas: id,
        nilaiLama: { adminPenggunaId: existing.adminPenggunaId, kelasId: existing.kelasId },
        alasan: 'Pencabutan penugasan kelas admin oleh Operator',
      },
    });
    return { deleted: true, adminPenggunaId: existing.adminPenggunaId };
  });
  invalidateAuthCache(result.adminPenggunaId);
  return { deleted: result.deleted };
}

export async function listHariLibur() {
  const rows = await prisma.hariLibur.findMany({ orderBy: { tanggal: 'asc' } });
  return rows.map((h) => ({
    id: h.id,
    tanggal: formatDateOnlyUtc(h.tanggal),
    keterangan: h.keterangan,
  }));
}

export async function addHariLibur(
  ctx: AuthUserContext,
  input: { tanggal: string; keterangan: string }
) {
  const tanggalUtc = parseDateOnlyUtc(input.tanggal);
  const created = await prisma.$transaction(async (tx) => {
    const libur = await tx.hariLibur.create({
      data: {
        konfigurasiId: 1,
        tanggal: tanggalUtc,
        keterangan: input.keterangan.trim(),
      },
    });

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'TAMBAH_HARI_LIBUR',
        entitas: 'HariLibur',
        idEntitas: libur.id,
        nilaiBaru: { tanggal: input.tanggal, keterangan: libur.keterangan },
        alasan: 'Penetapan kalender libur oleh Operator',
      },
    });

    return libur;
  });

  invalidateHariLiburCache();

  return {
    id: created.id,
    tanggal: formatDateOnlyUtc(created.tanggal),
    keterangan: created.keterangan,
  };
}

export async function deleteHariLibur(ctx: AuthUserContext, id: number) {
  const result = await prisma.$transaction(async (tx) => {
    const existing = await tx.hariLibur.findUnique({ where: { id } });
    if (!existing) {
      throw new AppError(404, 'NOT_FOUND', 'Hari libur tidak ditemukan.');
    }
    await tx.hariLibur.delete({ where: { id } });
    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'HAPUS_HARI_LIBUR',
        entitas: 'HariLibur',
        idEntitas: id,
        nilaiLama: { tanggal: formatDateOnlyUtc(existing.tanggal), keterangan: existing.keterangan },
        alasan: 'Perubahan kalender libur oleh Operator',
      },
    });
    return { deleted: true };
  });
  invalidateHariLiburCache();
  return result;
}

export async function getKonfigurasi() {
  return getKonfigurasiSekolahCached();
}

export async function updateKonfigurasi(
  ctx: AuthUserContext,
  input: {
    namaSekolah?: string;
    latSekolah?: number;
    lngSekolah?: number;
    radiusMeter?: number;
    batasHadir?: string;
    batasAlpa?: string;
    batasPengajuan?: string;
    ambangAkurasiGPS?: number;
    retensiGPSBulan?: number;
    retensiFotoBulan?: number;
  }
) {
  const existing = await getKonfigurasiSekolah(prisma);

  const clean = Object.fromEntries(
    Object.entries(input).filter(([, v]) => v !== undefined)
  ) as Record<string, string | number>;

  const effectiveLat = (clean.latSekolah as number | undefined) ?? existing.latSekolah;
  const effectiveLng = (clean.lngSekolah as number | undefined) ?? existing.lngSekolah;
  if (Math.abs(effectiveLat) < 0.0001 && Math.abs(effectiveLng) < 0.0001) {
    throw new AppError(
      400,
      'INVALID_COORDINATES',
      'Koordinat sekolah (0, 0) tidak valid. Masukkan koordinat lokasi sekolah yang sebenarnya.'
    );
  }

  // AUDIT FIX: urutan jam wajib masuk akal (hadir < batas alpa < batas pengajuan).
  const batasHadir = (clean.batasHadir as string | undefined) ?? existing.batasHadir;
  const batasAlpa = (clean.batasAlpa as string | undefined) ?? existing.batasAlpa;
  const batasPengajuan = (clean.batasPengajuan as string | undefined) ?? existing.batasPengajuan;
  const sHadir = parseTimeToSeconds(batasHadir);
  const sAlpa = parseTimeToSeconds(batasAlpa);
  const sPengajuan = parseTimeToSeconds(batasPengajuan);
  if (!(sHadir < sAlpa && sAlpa <= sPengajuan)) {
    throw new AppError(
      400,
      'INVALID_TIME_RULES',
      'Urutan jam tidak valid: batas hadir harus lebih awal dari batas alpa, dan batas pengajuan tidak boleh lebih awal dari batas alpa.'
    );
  }

  return prisma.$transaction(async (tx) => {
    const updated = await tx.konfigurasiSekolah.update({
      where: { id: 1 },
      data: clean,
    });

    // AUDIT FIX: sebelumnya hanya 4 field yang dicatat, perubahan jam hadir/alpa/pengajuan tidak terekam.
    const lama: Record<string, string | number> = {};
    const baru: Record<string, string | number> = {};
    for (const key of Object.keys(clean)) {
      const before = (existing as unknown as Record<string, string | number>)[key];
      const after = (updated as unknown as Record<string, string | number>)[key];
      if (before !== after) {
        lama[key] = before;
        baru[key] = after;
      }
    }

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'UBAH_KONFIGURASI_SEKOLAH',
        entitas: 'KonfigurasiSekolah',
        idEntitas: 1,
        nilaiLama: lama,
        nilaiBaru: baru,
        alasan: 'Pembaruan konfigurasi oleh Operator',
      },
    });

    return updated;
  }).then((updated) => {
    invalidateSchoolConfigCache();
    return updated;
  });
}

function assertPasswordAllowed(password: string, username: string) {
  const policy = checkPasswordPolicy(password, username);
  if (!policy.ok) {
    throw new AppError(400, 'WEAK_PASSWORD', policy.message ?? 'Kata sandi terlalu lemah.');
  }
}

/**
 * Soft delete: akun lama dinonaktifkan (bukan dihapus) agar riwayat absensi & audit log tetap utuh.
 * Seluruh sesi aktif akun tersebut dicabut lewat tokenVersion.
 */
export async function setPenggunaAktif(
  ctx: AuthUserContext,
  penggunaId: number,
  isActive: boolean,
  alasan: string
) {
  if (penggunaId === ctx.penggunaId) {
    throw new AppError(400, 'CANNOT_DEACTIVATE_SELF', 'Anda tidak dapat menonaktifkan akun Anda sendiri.');
  }

  return prisma.$transaction(async (tx) => {
    const existing = await tx.pengguna.findUnique({ where: { id: penggunaId } });
    if (!existing) {
      throw new AppError(404, 'USER_NOT_FOUND', 'Pengguna tidak ditemukan.');
    }

    if (!isActive && existing.role === Role.OPERATOR && existing.isActive) {
      const otherActiveOperators = await tx.pengguna.count({
        where: { role: Role.OPERATOR, isActive: true, id: { not: penggunaId } },
      });
      if (otherActiveOperators === 0) {
        throw new AppError(
          409,
          'LAST_OPERATOR',
          'Tidak dapat menonaktifkan Operator aktif terakhir.'
        );
      }
    }

    const updated = await tx.pengguna.update({
      where: { id: penggunaId },
      data: isActive
        ? { isActive: true }
        : { isActive: false, tokenVersion: { increment: 1 }, fcmToken: null },
    });

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: isActive ? 'AKTIFKAN_PENGGUNA' : 'NONAKTIFKAN_PENGGUNA',
        entitas: 'Pengguna',
        idEntitas: penggunaId,
        nilaiLama: { isActive: existing.isActive },
        nilaiBaru: { isActive: updated.isActive },
        alasan,
      },
    });

    return { id: updated.id, username: updated.username, isActive: updated.isActive };
  }).then((res) => {
    invalidateAuthCache(penggunaId);
    return res;
  });
}

/**
 * Perbarui data akun pengguna (nama, username, peran, status aktif, dan penugasan/rotasi kelas)
 * dalam satu transaksi atomik disertai pencatatan Audit Log.
 */
export async function updatePengguna(
  ctx: AuthUserContext,
  penggunaId: number,
  input: {
    nama?: string;
    username?: string;
    role?: Role;
    kelasId?: number | null;
    kelasIds?: number[];
    isActive?: boolean;
    alasan: string;
  }
) {
  const todayUtc = getWibParts(new Date()).dateUtc;
  const affectedPenggunaIds = new Set<number>([penggunaId]);

  const result = await prisma.$transaction(async (tx) => {
    const existing = await tx.pengguna.findUnique({
      where: { id: penggunaId },
      include: {
        siswa: { include: { kelas: true } },
        waliKelas: { include: { kelas: true } },
        adminPenugasan: { include: { kelas: true } },
      },
    });
    if (!existing) {
      throw new AppError(404, 'USER_NOT_FOUND', 'Pengguna tidak ditemukan.');
    }
    if (existing.username.startsWith('terhapus-') && !existing.isActive) {
      throw new AppError(400, 'ACCOUNT_DELETED', 'Akun yang sudah dihapus tidak dapat diedit.');
    }

    if (penggunaId === ctx.penggunaId) {
      if (input.isActive === false) {
        throw new AppError(
          400,
          'CANNOT_DEACTIVATE_SELF',
          'Anda tidak dapat menonaktifkan akun Anda sendiri.'
        );
      }
      if (input.role !== undefined && input.role !== Role.OPERATOR) {
        throw new AppError(
          400,
          'CANNOT_CHANGE_OWN_ROLE',
          'Anda tidak dapat mengubah peran akun Anda sendiri.'
        );
      }
    }

    const targetNama = input.nama !== undefined ? input.nama.trim() : existing.nama;
    const targetUsername =
      input.username !== undefined ? input.username.trim().toLowerCase() : existing.username;
    const targetRole = input.role ?? existing.role;
    const targetIsActive = input.isActive ?? existing.isActive;

    const demotingOperator =
      existing.role === Role.OPERATOR &&
      existing.isActive &&
      (targetIsActive === false || targetRole !== Role.OPERATOR);
    if (demotingOperator) {
      const otherActiveOperators = await tx.pengguna.count({
        where: { role: Role.OPERATOR, isActive: true, id: { not: penggunaId } },
      });
      if (otherActiveOperators === 0) {
        throw new AppError(
          409,
          'LAST_OPERATOR',
          'Tidak dapat menonaktifkan atau mengubah peran Operator aktif terakhir.'
        );
      }
    }

    if (targetUsername !== existing.username) {
      const taken = await tx.pengguna.findUnique({
        where: { username: targetUsername },
        select: { id: true },
      });
      if (taken && taken.id !== penggunaId) {
        throw new AppError(409, 'USERNAME_TAKEN', 'Username sudah digunakan oleh akun lain.');
      }
    }

    const peringatanList: string[] = [];
    const nilaiLama: Record<string, string | number | boolean | null | number[]> = {};
    const nilaiBaru: Record<string, string | number | boolean | null | number[]> = {};

    const roleChanged = targetRole !== existing.role;
    let finalKelasId: number | null = null;
    let finalNamaKelas: string | null = null;
    let finalAdminKelasIds: number[] = [];

    // 1. Transisi keluar dari role lama (bila role berubah)
    if (roleChanged) {
      if (existing.role === Role.SISWA && existing.siswa) {
        const sId = existing.siswa.id;
        const [absensiCount, pengajuanCount, fotoCount, kendalaCount] = await Promise.all([
          tx.absensi.count({ where: { siswaId: sId } }),
          tx.pengajuan.count({ where: { siswaId: sId } }),
          tx.pengajuanFoto.count({ where: { siswaId: sId } }),
          tx.laporanKendala.count({ where: { siswaId: sId } }),
        ]);
        if (absensiCount > 0 || pengajuanCount > 0 || fotoCount > 0 || kendalaCount > 0) {
          throw new AppError(
            409,
            'CANNOT_CHANGE_SISWA_ROLE',
            'Peran siswa yang sudah memiliki riwayat absensi atau pengajuan tidak dapat diubah agar riwayat tetap utuh.'
          );
        }
        await tx.siswa.delete({ where: { id: sId } });
      } else if (existing.role === Role.WALI_KELAS && existing.waliKelas) {
        if (existing.waliKelas.kelas) {
          await tx.kelas.update({
            where: { id: existing.waliKelas.kelas.id },
            data: { waliKelasId: null },
          });
          peringatanList.push(
            `Kelas ${existing.waliKelas.kelas.namaKelas} kini tanpa wali kelas.`
          );
        }
        const laporanCount = await tx.laporanKendala.count({
          where: { waliKelasId: existing.waliKelas.id },
        });
        if (laporanCount === 0) {
          await tx.waliKelas.delete({ where: { id: existing.waliKelas.id } });
        }
      } else if (existing.role === Role.ADMIN) {
        await tx.adminPenugasanKelas.deleteMany({
          where: { adminPenggunaId: penggunaId },
        });
      }
    }

    // 2. Penugasan sesuai targetRole
    if (targetRole === Role.SISWA) {
      const hasExistingSiswa = !roleChanged && Boolean(existing.siswa);
      if (!hasExistingSiswa) {
        if (input.kelasId === undefined || input.kelasId === null) {
          throw new AppError(400, 'VALIDATION_ERROR', 'Akun Siswa wajib memilih kelas.');
        }
        const kelasBaru = await tx.kelas.findUnique({ where: { id: input.kelasId } });
        if (!kelasBaru) {
          throw new AppError(404, 'CLASS_NOT_FOUND', 'Kelas tujuan tidak ditemukan.');
        }
        await tx.siswa.create({
          data: { penggunaId, kelasId: kelasBaru.id },
        });
        nilaiLama.kelasId = null;
        nilaiBaru.kelasId = kelasBaru.id;
        nilaiLama.namaKelas = null;
        nilaiBaru.namaKelas = kelasBaru.namaKelas;
        finalKelasId = kelasBaru.id;
        finalNamaKelas = kelasBaru.namaKelas;
      } else {
        const currentSiswa = existing.siswa!;
        finalKelasId = currentSiswa.kelasId;
        finalNamaKelas = currentSiswa.kelas.namaKelas;
        if (input.kelasId !== undefined) {
          if (input.kelasId === null) {
            throw new AppError(400, 'VALIDATION_ERROR', 'Akun Siswa wajib memiliki kelas.');
          }
          if (input.kelasId !== currentSiswa.kelasId) {
            if (!targetIsActive) {
              throw new AppError(
                400,
                'VALIDATION_ERROR',
                'Aktifkan akun terlebih dahulu sebelum memindahkan kelas siswa.'
              );
            }
            const kelasBaru = await tx.kelas.findUnique({ where: { id: input.kelasId } });
            if (!kelasBaru) {
              throw new AppError(404, 'CLASS_NOT_FOUND', 'Kelas tujuan tidak ditemukan.');
            }
            await tx.siswa.update({
              where: { id: currentSiswa.id },
              data: { kelasId: kelasBaru.id },
            });
            await tx.absensi.updateMany({
              where: {
                siswaId: currentSiswa.id,
                tanggal: todayUtc,
                status: StatusAbsensi.BELUM_ABSEN,
              },
              data: { kelasId: kelasBaru.id },
            });
            nilaiLama.kelasId = currentSiswa.kelasId;
            nilaiBaru.kelasId = kelasBaru.id;
            nilaiLama.namaKelas = currentSiswa.kelas.namaKelas;
            nilaiBaru.namaKelas = kelasBaru.namaKelas;
            finalKelasId = kelasBaru.id;
            finalNamaKelas = kelasBaru.namaKelas;
          }
        }
      }
    } else if (targetRole === Role.WALI_KELAS) {
      let wali = await tx.waliKelas.findUnique({
        where: { penggunaId },
        include: { kelas: true },
      });
      if (!wali) {
        wali = await tx.waliKelas.create({
          data: { penggunaId },
          include: { kelas: true },
        });
      }
      const oldKelas = !roleChanged ? existing.waliKelas?.kelas ?? null : null;
      const oldKelasId = oldKelas?.id ?? null;
      finalKelasId = oldKelasId;
      finalNamaKelas = oldKelas?.namaKelas ?? null;

      if (input.kelasId !== undefined && input.kelasId !== oldKelasId) {
        if (input.kelasId !== null) {
          if (!targetIsActive) {
            throw new AppError(
              400,
              'VALIDATION_ERROR',
              'Aktifkan akun terlebih dahulu sebelum menetapkan kelas wali.'
            );
          }
          const kelasTarget = await tx.kelas.findUnique({
            where: { id: input.kelasId },
            include: { waliKelas: { select: { penggunaId: true } } },
          });
          if (!kelasTarget) {
            throw new AppError(404, 'CLASS_NOT_FOUND', 'Kelas tujuan tidak ditemukan.');
          }
          if (kelasTarget.waliKelas?.penggunaId && kelasTarget.waliKelas.penggunaId !== penggunaId) {
            affectedPenggunaIds.add(kelasTarget.waliKelas.penggunaId);
          }
          if (oldKelas) {
            await tx.kelas.update({
              where: { id: oldKelas.id },
              data: { waliKelasId: null },
            });
            peringatanList.push(`Kelas ${oldKelas.namaKelas} kini tanpa wali kelas.`);
          }
          await tx.kelas.update({
            where: { id: kelasTarget.id },
            data: { waliKelasId: wali.id },
          });
          nilaiLama.kelasId = oldKelasId;
          nilaiBaru.kelasId = kelasTarget.id;
          nilaiLama.namaKelas = oldKelas?.namaKelas ?? null;
          nilaiBaru.namaKelas = kelasTarget.namaKelas;
          finalKelasId = kelasTarget.id;
          finalNamaKelas = kelasTarget.namaKelas;
        } else if (oldKelas) {
          await tx.kelas.update({
            where: { id: oldKelas.id },
            data: { waliKelasId: null },
          });
          peringatanList.push(`Kelas ${oldKelas.namaKelas} kini tanpa wali kelas.`);
          nilaiLama.kelasId = oldKelas.id;
          nilaiBaru.kelasId = null;
          nilaiLama.namaKelas = oldKelas.namaKelas;
          nilaiBaru.namaKelas = null;
          finalKelasId = null;
          finalNamaKelas = null;
        }
      }
    } else if (targetRole === Role.ADMIN) {
      const oldIds = (!roleChanged ? existing.adminPenugasan.map((p) => p.kelasId) : []).sort(
        (a, b) => a - b
      );
      finalAdminKelasIds = oldIds;

      if (input.kelasIds !== undefined) {
        const uniqueIds = Array.from(new Set(input.kelasIds)).sort((a, b) => a - b);
        if (uniqueIds.length > 0) {
          const validCount = await tx.kelas.count({ where: { id: { in: uniqueIds } } });
          if (validCount !== uniqueIds.length) {
            throw new AppError(404, 'CLASS_NOT_FOUND', 'Salah satu kelas penugasan tidak ditemukan.');
          }
        }
        const idsChanged =
          oldIds.length !== uniqueIds.length || oldIds.some((v, idx) => v !== uniqueIds[idx]);
        if (idsChanged || roleChanged) {
          await tx.adminPenugasanKelas.deleteMany({
            where: { adminPenggunaId: penggunaId },
          });
          if (uniqueIds.length > 0) {
            await tx.adminPenugasanKelas.createMany({
              data: uniqueIds.map((kId) => ({
                adminPenggunaId: penggunaId,
                kelasId: kId,
              })),
              skipDuplicates: true,
            });
          }
          nilaiLama.adminKelasIds = oldIds;
          nilaiBaru.adminKelasIds = uniqueIds;
          finalAdminKelasIds = uniqueIds;
        }
      }
    }

    // 3. Diff field utama pengguna
    if (targetNama !== existing.nama) {
      nilaiLama.nama = existing.nama;
      nilaiBaru.nama = targetNama;
    }
    if (targetUsername !== existing.username) {
      nilaiLama.username = existing.username;
      nilaiBaru.username = targetUsername;
    }
    if (roleChanged) {
      nilaiLama.role = existing.role;
      nilaiBaru.role = targetRole;
    }
    if (targetIsActive !== existing.isActive) {
      nilaiLama.isActive = existing.isActive;
      nilaiBaru.isActive = targetIsActive;
    }

    if (Object.keys(nilaiBaru).length === 0) {
      throw new AppError(400, 'NO_CHANGES', 'Tidak ada perubahan data untuk disimpan.');
    }

    const shouldRevokeToken =
      roleChanged ||
      targetUsername !== existing.username ||
      (!targetIsActive && existing.isActive);

    const updated = await tx.pengguna.update({
      where: { id: penggunaId },
      data: {
        nama: targetNama,
        username: targetUsername,
        role: targetRole,
        isActive: targetIsActive,
        ...(shouldRevokeToken ? { tokenVersion: { increment: 1 } } : {}),
        ...(!targetIsActive ? { fcmToken: null } : {}),
      },
    });

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'UBAH_PENGGUNA',
        entitas: 'Pengguna',
        idEntitas: penggunaId,
        nilaiLama: nilaiLama as Prisma.InputJsonObject,
        nilaiBaru: nilaiBaru as Prisma.InputJsonObject,
        alasan: input.alasan,
      },
    });

    return {
      id: updated.id,
      nama: updated.nama,
      username: updated.username,
      role: updated.role,
      isActive: updated.isActive,
      kelasId: finalKelasId,
      namaKelas: finalNamaKelas,
      adminKelasIds: finalAdminKelasIds,
      peringatan: peringatanList.length > 0 ? peringatanList.join(' ') : null,
    };
  });

  for (const uid of affectedPenggunaIds) {
    invalidateAuthCache(uid);
  }
  return result;
}

/** Reset password oleh Operator: password sementara acak, ditampilkan SEKALI, wajib diganti saat login. */
export async function resetPasswordPengguna(
  ctx: AuthUserContext,
  penggunaId: number,
  alasan: string
) {
  const temporaryPassword = generateTempPassword();
  const passwordHash = await bcrypt.hash(temporaryPassword, 10);

  return prisma.$transaction(async (tx) => {
    const existing = await tx.pengguna.findUnique({ where: { id: penggunaId } });
    if (!existing) {
      throw new AppError(404, 'USER_NOT_FOUND', 'Pengguna tidak ditemukan.');
    }

    await tx.pengguna.update({
      where: { id: penggunaId },
      data: {
        passwordHash,
        mustChangePassword: true,
        failedLoginCount: 0,
        lockedUntil: null,
        tokenVersion: { increment: 1 },
      },
    });

    // Password TIDAK pernah dicatat di audit log.
    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'RESET_PASSWORD_PENGGUNA',
        entitas: 'Pengguna',
        idEntitas: penggunaId,
        alasan,
      },
    });

    return { id: existing.id, username: existing.username, temporaryPassword };
  }).then((res) => {
    invalidateAuthCache(penggunaId);
    return res;
  });
}

/** Pindah/naik kelas siswa (mutasi, kenaikan kelas) dengan audit trail dan snapshot kelas. */
export async function pindahKelasSiswa(
  ctx: AuthUserContext,
  siswaId: number,
  kelasId: number,
  alasan: string
) {
  const todayUtc = getWibParts(new Date()).dateUtc;
  const result = await prisma.$transaction(async (tx) => {
    const [siswa, kelasBaru] = await Promise.all([
      tx.siswa.findUnique({
        where: { id: siswaId },
        include: {
          pengguna: { select: { isActive: true } },
          kelas: { select: { namaKelas: true } },
        },
      }),
      tx.kelas.findUnique({ where: { id: kelasId } }),
    ]);
    if (!siswa || !siswa.pengguna.isActive) {
      throw new AppError(404, 'SISWA_NOT_FOUND', 'Siswa tidak ditemukan atau tidak aktif.');
    }
    if (!kelasBaru) {
      throw new AppError(404, 'CLASS_NOT_FOUND', 'Kelas tujuan tidak ditemukan.');
    }
    if (siswa.kelasId === kelasId) {
      throw new AppError(400, 'VALIDATION_ERROR', 'Siswa sudah berada di kelas ini.');
    }

    await tx.siswa.update({ where: { id: siswaId }, data: { kelasId } });

    // Absensi hari ini yang masih BELUM_ABSEN ikut kelas baru; riwayat lampau tetap di kelas lama (D11).
    await tx.absensi.updateMany({
      where: {
        siswaId,
        tanggal: todayUtc,
        status: StatusAbsensi.BELUM_ABSEN,
      },
      data: { kelasId: kelasBaru.id },
    });

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'PINDAH_KELAS',
        entitas: 'Siswa',
        idEntitas: siswaId,
        nilaiLama: { kelasId: siswa.kelasId, namaKelas: siswa.kelas.namaKelas },
        nilaiBaru: { kelasId: kelasBaru.id, namaKelas: kelasBaru.namaKelas },
        alasan,
      },
    });

    return {
      id: siswaId,
      penggunaId: siswa.penggunaId,
      kelasId: kelasBaru.id,
      namaKelas: kelasBaru.namaKelas,
    };
  });
  invalidateAuthCache(result.penggunaId);
  return { id: result.id, kelasId: result.kelasId, namaKelas: result.namaKelas };
}

/** Tetapkan atau lepas wali kelas suatu kelas; kelas lama wali otomatis dilepas (D12). */
export async function tetapkanWaliKelas(
  ctx: AuthUserContext,
  kelasId: number,
  waliKelasId: number | null,
  alasan: string
) {
  const result = await prisma.$transaction(async (tx) => {
    const kelas = await tx.kelas.findUnique({ where: { id: kelasId } });
    if (!kelas) {
      throw new AppError(404, 'CLASS_NOT_FOUND', 'Kelas tidak ditemukan.');
    }

    let targetWaliPenggunaId: number | null = null;
    let kelasDilepas: { id: number; namaKelas: string } | null = null;
    let prevWaliPenggunaId: number | null = null;

    if (kelas.waliKelasId) {
      const prevWali = await tx.waliKelas.findUnique({
        where: { id: kelas.waliKelasId },
        select: { penggunaId: true },
      });
      prevWaliPenggunaId = prevWali?.penggunaId ?? null;
    }

    if (waliKelasId !== null) {
      const wali = await tx.waliKelas.findUnique({
        where: { id: waliKelasId },
        include: { pengguna: { select: { id: true, isActive: true } } },
      });
      if (!wali || !wali.pengguna.isActive) {
        throw new AppError(404, 'WALI_NOT_FOUND', 'Wali kelas tidak ditemukan atau tidak aktif.');
      }
      targetWaliPenggunaId = wali.pengguna.id;

      const lama = await tx.kelas.findFirst({
        where: { waliKelasId, NOT: { id: kelasId } },
        select: { id: true, namaKelas: true },
      });
      if (lama) {
        // Lepas kelas lama terlebih dahulu karena indeks kelas_wali_kelas_id_key bersifat UNIQUE.
        await tx.kelas.update({
          where: { id: lama.id },
          data: { waliKelasId: null },
        });
        kelasDilepas = { id: lama.id, namaKelas: lama.namaKelas };
      }
    }

    await tx.kelas.update({
      where: { id: kelasId },
      data: { waliKelasId },
    });

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'TETAPKAN_WALI',
        entitas: 'Kelas',
        idEntitas: kelasId,
        nilaiLama: { waliKelasId: kelas.waliKelasId },
        nilaiBaru: { waliKelasId, kelasDilepasId: kelasDilepas?.id ?? null },
        alasan,
      },
    });

    return {
      id: kelas.id,
      namaKelas: kelas.namaKelas,
      waliKelasId,
      kelasDilepas,
      peringatan: kelasDilepas
        ? `Kelas ${kelasDilepas.namaKelas} kini tanpa wali kelas.`
        : null,
      targetWaliPenggunaId,
      prevWaliPenggunaId,
    };
  });

  if (result.targetWaliPenggunaId) invalidateAuthCache(result.targetWaliPenggunaId);
  if (result.prevWaliPenggunaId) invalidateAuthCache(result.prevWaliPenggunaId);

  return {
    id: result.id,
    namaKelas: result.namaKelas,
    waliKelasId: result.waliKelasId,
    kelasDilepas: result.kelasDilepas,
    peringatan: result.peringatan,
  };
}

/**
 * Hapus akun = anonimisasi & pembersihan data sensitif (D13, SKPL BR-18).
 * Baris absensi & statistik tetap dipertahankan. Berkas fisik di Storage dihapus SETELAH transaksi.
 */
export async function hapusAkun(
  ctx: AuthUserContext,
  penggunaId: number,
  alasan: string
) {
  if (penggunaId === ctx.penggunaId) {
    throw new AppError(400, 'CANNOT_DELETE_SELF', 'Tidak dapat menghapus akun sendiri.');
  }

  const sasaran = await prisma.pengguna.findUnique({
    where: { id: penggunaId },
    include: { siswa: true, waliKelas: true },
  });
  if (!sasaran) {
    throw new AppError(404, 'USER_NOT_FOUND', 'Akun tidak ditemukan.');
  }

  if (sasaran.role === Role.OPERATOR && sasaran.isActive) {
    const sisa = await prisma.pengguna.count({
      where: { role: Role.OPERATOR, isActive: true, NOT: { id: sasaran.id } },
    });
    if (sisa === 0) {
      throw new AppError(409, 'LAST_OPERATOR', 'Operator aktif terakhir tidak boleh dihapus.');
    }
  }

  // 1. Kumpulkan jalur berkas di Storage SEBELUM transaksi DB.
  const fotoPaths: string[] = [];
  const lampiranPaths: string[] = [];
  if (sasaran.siswa) {
    const [fotos, lampirans] = await Promise.all([
      prisma.pengajuanFoto.findMany({
        where: { siswaId: sasaran.siswa.id, fotoPath: { not: '' } },
        select: { fotoPath: true },
      }),
      prisma.lampiran.findMany({
        where: { pengajuan: { siswaId: sasaran.siswa.id }, path: { not: '' } },
        select: { path: true },
      }),
    ]);
    for (const f of fotos) {
      if (f.fotoPath) fotoPaths.push(f.fotoPath);
    }
    for (const l of lampirans) {
      if (l.path) lampiranPaths.push(l.path);
    }
  }

  const randomPasswordHash = await bcrypt.hash(randomBytes(24).toString('hex'), 10);

  // 2. Anonimisasi & hapus data sensitif dalam satu transaksi.
  const txResult = await prisma.$transaction(async (tx) => {
    let kelasDilepas: Array<{ id: number; namaKelas: string }> = [];
    if (sasaran.waliKelas) {
      kelasDilepas = await tx.kelas.findMany({
        where: { waliKelasId: sasaran.waliKelas.id },
        select: { id: true, namaKelas: true },
      });
      if (kelasDilepas.length > 0) {
        await tx.kelas.updateMany({
          where: { waliKelasId: sasaran.waliKelas.id },
          data: { waliKelasId: null },
        });
      }
    }

    if (sasaran.siswa) {
      const sId = sasaran.siswa.id;
      await tx.lokasiGPS.deleteMany({
        where: {
          OR: [{ absensi: { siswaId: sId } }, { laporanKendala: { siswaId: sId } }],
        },
      });
      await tx.pengajuanFoto.deleteMany({ where: { siswaId: sId } });
      await tx.lampiran.deleteMany({ where: { pengajuan: { siswaId: sId } } });
      await tx.siswa.update({
        where: { id: sId },
        data: { deviceId: null, deviceBoundAt: null },
      });
    }

    await tx.notifikasi.deleteMany({ where: { penggunaId } });

    await tx.pengguna.update({
      where: { id: penggunaId },
      data: {
        nama: 'Akun dihapus',
        username: `terhapus-${penggunaId}`,
        passwordHash: randomPasswordHash,
        isActive: false,
        fcmToken: null,
        tokenVersion: { increment: 1 },
      },
    });

    // Bersihkan kunci nama/username dari entri audit akun ini.
    await tx.$executeRaw`
      UPDATE "audit_log"
      SET "nilai_baru" = CASE WHEN "nilai_baru" IS NOT NULL THEN "nilai_baru" - 'nama' - 'username' ELSE NULL END,
          "nilai_lama" = CASE WHEN "nilai_lama" IS NOT NULL THEN "nilai_lama" - 'nama' - 'username' ELSE NULL END
      WHERE ("entitas" = 'Pengguna' AND "id_entitas" = ${penggunaId})
         OR ("entitas" = 'Siswa' AND "id_entitas" = ${sasaran.siswa?.id ?? -1})
    `;

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'HAPUS_AKUN',
        entitas: 'Pengguna',
        idEntitas: penggunaId,
        nilaiLama: { role: sasaran.role },
        alasan,
      },
    });

    return { kelasDilepas };
  });

  invalidateAuthCache(penggunaId);

  // 3. Hapus berkas fisik di Supabase Storage SESUDAH transaksi berhasil.
  let removedFotoCount = 0;
  let removedLampiranCount = 0;
  if (fotoPaths.length > 0) {
    const res = await removePrivateFiles(env.supabaseBucketFoto, fotoPaths);
    removedFotoCount = res.removedPaths.length;
  }
  if (lampiranPaths.length > 0) {
    const res = await removePrivateFiles(env.supabaseBucketLampiran, lampiranPaths);
    removedLampiranCount = res.removedPaths.length;
  }

  return {
    id: penggunaId,
    username: `terhapus-${penggunaId}`,
    kelasDilepas: txResult.kelasDilepas,
    removedFotoCount,
    removedLampiranCount,
    peringatan: txResult.kelasDilepas.length
      ? `Kelas ${txResult.kelasDilepas.map((k) => k.namaKelas).join(', ')} kini tanpa wali kelas.`
      : null,
  };
}

export async function listAuditLogs(limit = 100) {
  const rows = await prisma.auditLog.findMany({
    include: { pelaku: { select: { nama: true, role: true } } },
    orderBy: { waktu: 'desc' },
    take: Math.min(limit, 200),
  });

  return rows.map((row) => ({
    id: row.id,
    pelakuNama: row.pelaku.nama,
    pelakuRole: row.pelaku.role,
    aksi: row.aksi,
    entitas: row.entitas,
    idEntitas: row.idEntitas,
    nilaiLama: row.nilaiLama,
    nilaiBaru: row.nilaiBaru,
    alasan: row.alasan,
    tanggal: formatDateOnlyUtc(row.waktu),
    waktu: formatTimeWib(row.waktu),
  }));
}
