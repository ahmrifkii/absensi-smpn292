import { StatusAbsensi, StatusKendala, StatusPengajuan } from '@prisma/client';
import { prisma } from '../config/prisma';
import { AuthUserContext } from '../types/express';
import { AppError } from '../utils/errors';
import {
  formatDateOnlyUtc,
  formatTimeWib,
  getWibParts,
  parseDateOnlyUtc,
} from '../utils/time';
import { isEffectiveSchoolDayBoolean } from './shared-attendance.service';

interface RekapCounts {
  HADIR: number;
  TELAT: number;
  SAKIT: number;
  IZIN: number;
  BELUM_ABSEN: number;
  ALPA: number;
}

function emptyRekap(): RekapCounts {
  return {
    HADIR: 0,
    TELAT: 0,
    SAKIT: 0,
    IZIN: 0,
    BELUM_ABSEN: 0,
    ALPA: 0,
  };
}

/**
 * UC-07 & FR-10:
 * Dasbor Wali Kelas dengan 6 status kehadiran dan antrean foto/izin/kendala terpisah.
 * Foto PENDING tidak menambah jumlah HADIR/TELAT.
 */
export async function getDashboardKelas(ctx: AuthUserContext, tanggalStr?: string) {
  if (!ctx.waliKelasKelasId) {
    throw new AppError(403, 'FORBIDDEN', 'Akun wali kelas belum ditugaskan ke kelas.');
  }

  const now = new Date();
  const targetDateUtc = tanggalStr ? parseDateOnlyUtc(tanggalStr) : getWibParts(now).dateUtc;
  const effectiveInfo = await isEffectiveSchoolDayBoolean(prisma, targetDateUtc, targetDateUtc);

  const kelas = await prisma.kelas.findUnique({
    where: { id: ctx.waliKelasKelasId },
    select: { id: true, namaKelas: true },
  });
  if (!kelas) {
    throw new AppError(404, 'CLASS_NOT_FOUND', 'Kelas tidak ditemukan.');
  }

  const siswaList = await prisma.siswa.findMany({
    where: { kelasId: kelas.id, pengguna: { isActive: true } },
    include: {
      pengguna: { select: { nama: true } },
      absensi: {
        where: { tanggal: targetDateUtc },
        include: {
          pengajuanFoto: {
            where: { status: StatusPengajuan.PENDING },
            select: { id: true, waktuPengajuan: true },
            take: 1,
          },
          pengajuan: {
            where: { status: StatusPengajuan.PENDING },
            select: { id: true, jenis: true },
            take: 1,
          },
        },
        take: 1,
      },
      laporanKendala: {
        where: { tanggal: targetDateUtc, status: StatusKendala.BARU },
        select: { id: true, jenisKendala: true },
        take: 1,
      },
    },
    orderBy: { nis: 'asc' },
  });

  const rekap = emptyRekap();
  let antreanFotoPending = 0;
  let antreanPengajuanPending = 0;
  let antreanKendalaBaru = 0;

  const daftarSiswa = siswaList.map((s) => {
    const abs = s.absensi[0] ?? null;
    const status = abs?.status ?? StatusAbsensi.BELUM_ABSEN;
    if (effectiveInfo.effective) {
      rekap[status] = (rekap[status] ?? 0) + 1;
    }

    const hasFotoPending = Boolean(abs?.pengajuanFoto.length);
    const hasIzinPending = Boolean(abs?.pengajuan.length);
    const hasKendalaBaru = s.laporanKendala.length > 0;

    if (hasFotoPending) antreanFotoPending++;
    if (hasIzinPending) antreanPengajuanPending++;
    if (hasKendalaBaru) antreanKendalaBaru++;

    const showJam = status === StatusAbsensi.HADIR || status === StatusAbsensi.TELAT;

    return {
      siswaId: s.id,
      nis: s.nis,
      nama: s.pengguna.nama,
      status,
      jamAbsen: showJam ? formatTimeWib(abs?.jamAbsen) : null,
      metode: abs?.metode ?? null,
      indikator: {
        fotoPendingId: abs?.pengajuanFoto[0]?.id ?? null,
        pengajuanPendingId: abs?.pengajuan[0]?.id ?? null,
        pengajuanPendingJenis: abs?.pengajuan[0]?.jenis ?? null,
        kendalaBaruId: s.laporanKendala[0]?.id ?? null,
      },
    };
  });

  return {
    kelas,
    tanggal: formatDateOnlyUtc(targetDateUtc),
    hariEfektif: effectiveInfo.effective,
    keteranganHariNonEfektif: effectiveInfo.reason ?? null,
    totalSiswa: siswaList.length,
    rekap,
    antrean: {
      fotoPending: antreanFotoPending,
      pengajuanPending: antreanPengajuanPending,
      kendalaBaru: antreanKendalaBaru,
    },
    daftarSiswa: effectiveInfo.effective ? daftarSiswa : [],
  };
}

/**
 * Rekap monitoring seluruh sekolah untuk Operator, Kepala Sekolah, & Wakil Kepala Sekolah.
 */
export async function getDashboardSekolah(tanggalStr?: string) {
  const now = new Date();
  const targetDateUtc = tanggalStr ? parseDateOnlyUtc(tanggalStr) : getWibParts(now).dateUtc;
  const effectiveInfo = await isEffectiveSchoolDayBoolean(prisma, targetDateUtc, targetDateUtc);

  const kelasList = await prisma.kelas.findMany({
    include: {
      waliKelas: { include: { pengguna: { select: { nama: true } } } },
      siswa: {
        where: { pengguna: { isActive: true } },
        include: {
          absensi: {
            where: { tanggal: targetDateUtc },
            select: { status: true },
            take: 1,
          },
        },
      },
    },
    orderBy: { namaKelas: 'asc' },
  });

  const totalRekap = emptyRekap();
  let totalSiswa = 0;

  const perKelas = kelasList.map((k) => {
    const rekapKelas = emptyRekap();
    for (const s of k.siswa) {
      totalSiswa++;
      if (effectiveInfo.effective) {
        const st = s.absensi[0]?.status ?? StatusAbsensi.BELUM_ABSEN;
        rekapKelas[st]++;
        totalRekap[st]++;
      }
    }
    return {
      kelasId: k.id,
      namaKelas: k.namaKelas,
      waliKelas: k.waliKelas?.pengguna.nama ?? '-',
      jumlahSiswa: k.siswa.length,
      rekap: rekapKelas,
    };
  });

  const [fotoPendingCount, pengajuanPendingCount, kendalaBaruCount] = await Promise.all([
    prisma.pengajuanFoto.count({
      where: { status: StatusPengajuan.PENDING, absensi: { tanggal: targetDateUtc } },
    }),
    prisma.pengajuan.count({
      where: { status: StatusPengajuan.PENDING, tanggal: targetDateUtc },
    }),
    prisma.laporanKendala.count({
      where: { status: StatusKendala.BARU, tanggal: targetDateUtc },
    }),
  ]);

  return {
    tanggal: formatDateOnlyUtc(targetDateUtc),
    hariEfektif: effectiveInfo.effective,
    keteranganHariNonEfektif: effectiveInfo.reason ?? null,
    totalSiswa,
    rekapTotal: totalRekap,
    antreanTotal: {
      fotoPending: fotoPendingCount,
      pengajuanPending: pengajuanPendingCount,
      kendalaBaru: kendalaBaruCount,
    },
    perKelas,
  };
}
