import bcrypt from 'bcryptjs';
import { Role } from '@prisma/client';
import { prisma } from '../config/prisma';
import { AuthUserContext } from '../types/express';
import { AppError } from '../utils/errors';
import { formatDateOnlyUtc, formatTimeWib, parseDateOnlyUtc, parseTimeToSeconds } from '../utils/time';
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
        include: { pengguna: { select: { id: true, nama: true, username: true } } },
      },
      _count: { select: { siswa: true } },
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
          nip: k.waliKelas.nip,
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
              { nis: { contains: q, mode: 'insensitive' } },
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
    orderBy: [{ kelas: { namaKelas: 'asc' } }, { nis: 'asc' }],
    ...(take !== undefined ? { take } : {}),
    ...(skip !== undefined ? { skip } : {}),
  });

  return rows.map((s) => ({
    id: s.id,
    penggunaId: s.penggunaId,
    nis: s.nis,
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
    nis: string;
    kelasId: number;
  }
) {
  assertPasswordAllowed(input.password, input.username);
  const passwordHash = await bcrypt.hash(input.password, 10);

  return prisma.$transaction(async (tx) => {
    const pengguna = await tx.pengguna.create({
      data: {
        nama: input.nama.trim(),
        username: input.username.trim(),
        passwordHash,
        role: Role.SISWA,
        mustChangePassword: true,
      },
    });

    const siswa = await tx.siswa.create({
      data: {
        penggunaId: pengguna.id,
        nis: input.nis.trim(),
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
        nilaiBaru: { nis: siswa.nis, nama: pengguna.nama, kelas: siswa.kelas.namaKelas },
        alasan: 'Pengelolaan master data oleh Operator',
      },
    });

    return {
      id: siswa.id,
      nis: siswa.nis,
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
    nis: u.siswa?.nis ?? null,
    nip: u.waliKelas?.nip ?? null,
    kelasId: u.siswa?.kelas.id ?? u.waliKelas?.kelas?.id ?? null,
    namaKelas: u.siswa?.kelas.namaKelas ?? u.waliKelas?.kelas?.namaKelas ?? null,
    adminKelas: u.adminPenugasan.map((p) => p.kelas.namaKelas),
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
    nis?: string;
    nip?: string;
    kelasId?: number;
    kelasIds?: number[];
  }
) {
  if (input.role === Role.SISWA && (!input.nis || !input.kelasId)) {
    throw new AppError(400, 'VALIDATION_ERROR', 'Akun Siswa wajib memiliki NIS dan kelas.');
  }
  if (input.role === Role.WALI_KELAS && !input.nip) {
    throw new AppError(400, 'VALIDATION_ERROR', 'Akun Wali Kelas wajib memiliki NIP.');
  }

  assertPasswordAllowed(input.password, input.username);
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
        username: input.username.trim(),
        passwordHash,
        role: input.role,
        mustChangePassword: true,
      },
    });

    if (input.role === Role.SISWA && input.nis && input.kelasId) {
      await tx.siswa.create({
        data: {
          penggunaId: pengguna.id,
          nis: input.nis.trim(),
          kelasId: input.kelasId,
        },
      });
    } else if (input.role === Role.WALI_KELAS && input.nip) {
      const wali = await tx.waliKelas.create({
        data: {
          penggunaId: pengguna.id,
          nip: input.nip.trim(),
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
          username: pengguna.username,
          nama: pengguna.nama,
          role: pengguna.role,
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

/** Pindah/naik kelas siswa (mutasi, kenaikan kelas) dengan audit trail. */
export async function pindahKelasSiswa(
  ctx: AuthUserContext,
  siswaId: number,
  kelasId: number,
  alasan: string
) {
  const result = await prisma.$transaction(async (tx) => {
    const [siswa, kelasBaru] = await Promise.all([
      tx.siswa.findUnique({ where: { id: siswaId }, include: { kelas: { select: { namaKelas: true } } } }),
      tx.kelas.findUnique({ where: { id: kelasId } }),
    ]);
    if (!siswa) throw new AppError(404, 'SISWA_NOT_FOUND', 'Siswa tidak ditemukan.');
    if (!kelasBaru) throw new AppError(404, 'CLASS_NOT_FOUND', 'Kelas tujuan tidak ditemukan.');

    await tx.siswa.update({ where: { id: siswaId }, data: { kelasId } });

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'PINDAH_KELAS_SISWA',
        entitas: 'Siswa',
        idEntitas: siswaId,
        nilaiLama: { kelasId: siswa.kelasId, namaKelas: siswa.kelas.namaKelas },
        nilaiBaru: { kelasId: kelasBaru.id, namaKelas: kelasBaru.namaKelas },
        alasan,
      },
    });

    return { id: siswaId, penggunaId: siswa.penggunaId, kelasId: kelasBaru.id, namaKelas: kelasBaru.namaKelas };
  });
  invalidateAuthCache(result.penggunaId);
  return { id: result.id, kelasId: result.kelasId, namaKelas: result.namaKelas };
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
