import { StatusAbsensi, StatusKendala, StatusPengajuan } from '@prisma/client';
import { prisma } from '../config/prisma';
import { AuthUserContext } from '../types/express';
import { TtlCache } from '../utils/cache';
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

const DASHBOARD_SEKOLAH_CACHE_TTL_MS = 5_000;
const dashboardSekolahCache = new TtlCache<Awaited<ReturnType<typeof computeDashboardSekolah>>>(16);

export function invalidateDashboardSekolahCache(): void {
  dashboardSekolahCache.clear();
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

  const [kelas, siswaList] = await Promise.all([
    prisma.kelas.findUnique({
      where: { id: ctx.waliKelasKelasId },
      select: { id: true, namaKelas: true },
    }),
    effectiveInfo.effective
      ? prisma.siswa.findMany({
          where: { kelasId: ctx.waliKelasKelasId, pengguna: { isActive: true } },
          select: {
            id: true,
            nis: true,
            pengguna: { select: { nama: true } },
            absensi: {
              where: { tanggal: targetDateUtc },
              select: {
                status: true,
                jamAbsen: true,
                metode: true,
                pengajuanFoto: {
                  where: { status: StatusPengajuan.PENDING },
                  select: { id: true },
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
              select: { id: true },
              take: 1,
            },
          },
          orderBy: { nis: 'asc' },
        })
      : prisma.siswa.findMany({
          where: { kelasId: ctx.waliKelasKelasId, pengguna: { isActive: true } },
          select: { id: true },
        }),
  ]);

  if (!kelas) {
    throw new AppError(404, 'CLASS_NOT_FOUND', 'Kelas tidak ditemukan.');
  }

  const rekap = emptyRekap();
  let antreanFotoPending = 0;
  let antreanPengajuanPending = 0;
  let antreanKendalaBaru = 0;

  const daftarSiswa = effectiveInfo.effective
    ? (siswaList as Array<{
        id: number;
        nis: string;
        pengguna: { nama: string };
        absensi: Array<{
          status: StatusAbsensi;
          jamAbsen: Date | null;
          metode: string | null;
          pengajuanFoto: Array<{ id: number }>;
          pengajuan: Array<{ id: number; jenis: string }>;
        }>;
        laporanKendala: Array<{ id: number }>;
      }>).map((s) => {
        const abs = s.absensi[0] ?? null;
        const status = abs?.status ?? StatusAbsensi.BELUM_ABSEN;
        rekap[status] = (rekap[status] ?? 0) + 1;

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
      })
    : [];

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
    daftarSiswa,
  };
}

interface DashboardKelasAggRow {
  kelasId: number;
  namaKelas: string;
  waliNama: string | null;
  jumlahSiswa: number;
  hadir: number;
  telat: number;
  sakit: number;
  izin: number;
  alpa: number;
}

async function computeDashboardSekolah(targetDateUtc: Date) {
  const effectiveInfo = await isEffectiveSchoolDayBoolean(prisma, targetDateUtc, targetDateUtc);

  const [kelasRows, fotoPendingCount, pengajuanPendingCount, kendalaBaruCount] =
    await Promise.all([
      prisma.$queryRaw<DashboardKelasAggRow[]>`
        SELECT
          k.id AS "kelasId",
          k.nama_kelas AS "namaKelas",
          wp.nama AS "waliNama",
          COUNT(sp.id)::int AS "jumlahSiswa",
          COUNT(a.id) FILTER (WHERE a.status = 'HADIR')::int AS "hadir",
          COUNT(a.id) FILTER (WHERE a.status = 'TELAT')::int AS "telat",
          COUNT(a.id) FILTER (WHERE a.status = 'SAKIT')::int AS "sakit",
          COUNT(a.id) FILTER (WHERE a.status = 'IZIN')::int AS "izin",
          COUNT(a.id) FILTER (WHERE a.status = 'ALPA')::int AS "alpa"
        FROM kelas k
        LEFT JOIN wali_kelas wk ON wk.id = k.wali_kelas_id
        LEFT JOIN pengguna wp ON wp.id = wk.pengguna_id
        LEFT JOIN siswa s ON s.kelas_id = k.id
        LEFT JOIN pengguna sp ON sp.id = s.pengguna_id AND sp.is_active = true
        LEFT JOIN absensi a ON a.siswa_id = s.id AND sp.id IS NOT NULL AND a.tanggal = ${targetDateUtc}::date
        GROUP BY k.id, k.nama_kelas, wp.nama
        ORDER BY k.nama_kelas ASC
      `,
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

  const totalRekap = emptyRekap();
  let totalSiswa = 0;

  const perKelas = kelasRows.map((k) => {
    const jumlahSiswa = Number(k.jumlahSiswa);
    const hadir = effectiveInfo.effective ? Number(k.hadir) : 0;
    const telat = effectiveInfo.effective ? Number(k.telat) : 0;
    const sakit = effectiveInfo.effective ? Number(k.sakit) : 0;
    const izin = effectiveInfo.effective ? Number(k.izin) : 0;
    const alpa = effectiveInfo.effective ? Number(k.alpa) : 0;
    const belumAbsen = effectiveInfo.effective
      ? Math.max(0, jumlahSiswa - (hadir + telat + sakit + izin + alpa))
      : 0;

    totalSiswa += jumlahSiswa;
    const rekapKelas: RekapCounts = {
      HADIR: hadir,
      TELAT: telat,
      SAKIT: sakit,
      IZIN: izin,
      BELUM_ABSEN: belumAbsen,
      ALPA: alpa,
    };

    if (effectiveInfo.effective) {
      totalRekap.HADIR += hadir;
      totalRekap.TELAT += telat;
      totalRekap.SAKIT += sakit;
      totalRekap.IZIN += izin;
      totalRekap.BELUM_ABSEN += belumAbsen;
      totalRekap.ALPA += alpa;
    }

    return {
      kelasId: Number(k.kelasId),
      namaKelas: k.namaKelas,
      waliKelas: k.waliNama ?? '-',
      jumlahSiswa,
      rekap: rekapKelas,
    };
  });

  return {
    tanggal: formatDateOnlyUtc(targetDateUtc),
    diperbaruiPadaWib: formatTimeWib(new Date()),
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

/**
 * Rekap monitoring seluruh sekolah untuk Operator, Kepala Sekolah, & Wakil Kepala Sekolah.
 * Menggunakan agregasi SQL + cache singkat 5 detik agar tahan trafik tinggi.
 */
export async function getDashboardSekolah(tanggalStr?: string) {
  const now = new Date();
  const targetDateUtc = tanggalStr ? parseDateOnlyUtc(tanggalStr) : getWibParts(now).dateUtc;
  const cacheKey = formatDateOnlyUtc(targetDateUtc);
  return dashboardSekolahCache.getOrLoad(cacheKey, DASHBOARD_SEKOLAH_CACHE_TTL_MS, () =>
    computeDashboardSekolah(targetDateUtc)
  );
}
