import bcrypt from 'bcryptjs';
import { Role } from '@prisma/client';
import { prisma } from '../config/prisma';
import { AuthUserContext } from '../types/express';
import { AppError } from '../utils/errors';
import { formatDateOnlyUtc, formatTimeWib, parseDateOnlyUtc } from '../utils/time';
import { getKonfigurasiSekolah } from './shared-attendance.service';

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

export async function createKelas(input: { namaKelas: string; waliKelasId?: number }) {
  return prisma.kelas.create({
    data: {
      namaKelas: input.namaKelas.trim(),
      waliKelasId: input.waliKelasId ?? null,
    },
  });
}

export async function listSiswa(kelasId?: number) {
  const rows = await prisma.siswa.findMany({
    where: kelasId ? { kelasId } : undefined,
    include: {
      pengguna: { select: { id: true, nama: true, username: true, isActive: true } },
      kelas: { select: { id: true, namaKelas: true } },
    },
    orderBy: [{ kelas: { namaKelas: 'asc' } }, { nis: 'asc' }],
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
  const passwordHash = await bcrypt.hash(input.password, 10);

  return prisma.$transaction(async (tx) => {
    const pengguna = await tx.pengguna.create({
      data: {
        nama: input.nama.trim(),
        username: input.username.trim(),
        passwordHash,
        role: Role.SISWA,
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

export async function listPengguna(role?: Role) {
  const rows = await prisma.pengguna.findMany({
    where: role ? { role } : undefined,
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

  const passwordHash = await bcrypt.hash(input.password, 10);

  return prisma.$transaction(async (tx) => {
    const pengguna = await tx.pengguna.create({
      data: {
        nama: input.nama.trim(),
        username: input.username.trim(),
        passwordHash,
        role: input.role,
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
  return prisma.$transaction(async (tx) => {
    const existing = await tx.siswa.findUnique({ where: { id: siswaId } });
    if (!existing) {
      throw new AppError(404, 'SISWA_NOT_FOUND', 'Siswa tidak ditemukan.');
    }

    const updated = await tx.siswa.update({
      where: { id: siswaId },
      data: { deviceId: null, deviceBoundAt: null },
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

    return { id: updated.id, deviceBound: false };
  });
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

  const created = await prisma.adminPenugasanKelas.create({
    data: {
      adminPenggunaId: input.adminPenggunaId,
      kelasId: input.kelasId,
    },
  });

  await prisma.auditLog.create({
    data: {
      pelakuId: ctx.penggunaId,
      aksi: 'TUGASKAN_ADMIN_KELAS',
      entitas: 'AdminPenugasanKelas',
      idEntitas: created.id,
      nilaiBaru: input,
      alasan: 'Penugasan kelas admin oleh Operator',
    },
  });

  return created;
}

export async function removeAdminPenugasan(id: number) {
  await prisma.adminPenugasanKelas.delete({ where: { id } });
  return { deleted: true };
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
  const created = await prisma.hariLibur.create({
    data: {
      konfigurasiId: 1,
      tanggal: tanggalUtc,
      keterangan: input.keterangan.trim(),
    },
  });

  await prisma.auditLog.create({
    data: {
      pelakuId: ctx.penggunaId,
      aksi: 'TAMBAH_HARI_LIBUR',
      entitas: 'HariLibur',
      idEntitas: created.id,
      nilaiBaru: { tanggal: input.tanggal, keterangan: created.keterangan },
      alasan: 'Penetapan kalender libur oleh Operator',
    },
  });

  return {
    id: created.id,
    tanggal: formatDateOnlyUtc(created.tanggal),
    keterangan: created.keterangan,
  };
}

export async function deleteHariLibur(id: number) {
  await prisma.hariLibur.delete({ where: { id } });
  return { deleted: true };
}

export async function getKonfigurasi() {
  return getKonfigurasiSekolah(prisma);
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

  return prisma.$transaction(async (tx) => {
    const updated = await tx.konfigurasiSekolah.update({
      where: { id: 1 },
      data: input,
    });

    await tx.auditLog.create({
      data: {
        pelakuId: ctx.penggunaId,
        aksi: 'UBAH_KONFIGURASI_SEKOLAH',
        entitas: 'KonfigurasiSekolah',
        idEntitas: 1,
        nilaiLama: {
          latSekolah: existing.latSekolah,
          lngSekolah: existing.lngSekolah,
          radiusMeter: existing.radiusMeter,
          ambangAkurasiGPS: existing.ambangAkurasiGPS,
        },
        nilaiBaru: {
          latSekolah: updated.latSekolah,
          lngSekolah: updated.lngSekolah,
          radiusMeter: updated.radiusMeter,
          ambangAkurasiGPS: updated.ambangAkurasiGPS,
        },
        alasan: 'Pembaruan konfigurasi oleh Operator',
      },
    });

    return updated;
  });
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
