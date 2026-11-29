import { Role } from '@prisma/client';
import { prisma } from '../config/prisma';
import { AuthUserContext } from '../types/express';
import { AppError } from '../utils/errors';
import {
  formatDateOnlyUtc,
  formatTimeWib,
  getWibParts,
  parseDateOnlyUtc,
  subtractMonthsUtc,
} from '../utils/time';
import { getKonfigurasiSekolahCached } from './shared-attendance.service';

const DEFAULT_LOKASI_LIMIT = 300;
const MAX_LOKASI_LIMIT = 500;

/**
 * UC-11, FR-13, BR-13, BR-18:
 * Akses data lokasi GPS:
 * - WALI_KELAS hanya untuk kelas tanggung jawabnya.
 * - OPERATOR, KEPALA_SEKOLAH, WAKIL_KEPALA_SEKOLAH untuk seluruh kelas.
 * - Data GPS melewati masa retensi 1 bulan telah dihapus; tampilkan keterangan jelas.
 */
export async function getLokasiGps(
  ctx: AuthUserContext,
  filters: {
    tanggal?: string;
    kelasId?: number;
    siswaId?: number;
    limit?: number;
    cursorId?: number;
  }
) {
  const config = await getKonfigurasiSekolahCached();
  const now = new Date();
  const wib = getWibParts(now);
  const targetDateUtc = filters.tanggal ? parseDateOnlyUtc(filters.tanggal) : wib.dateUtc;

  let effectiveKelasId = filters.kelasId;
  if (ctx.role === Role.WALI_KELAS) {
    if (!ctx.waliKelasKelasId) {
      throw new AppError(403, 'FORBIDDEN', 'Wali kelas belum ditugaskan ke kelas.');
    }
    if (filters.kelasId && filters.kelasId !== ctx.waliKelasKelasId) {
      throw new AppError(403, 'FORBIDDEN_CLASS_SCOPE', 'Akses kelas lain ditolak (BR-13).');
    }
    effectiveKelasId = ctx.waliKelasKelasId;
  }

  const retentionCutoff = subtractMonthsUtc(wib.dateUtc, config.retensiGPSBulan);
  const expiredByRetention = targetDateUtc.getTime() < retentionCutoff.getTime();
  const limit = Math.min(
    Math.max(filters.limit && filters.limit > 0 ? filters.limit : DEFAULT_LOKASI_LIMIT, 1),
    MAX_LOKASI_LIMIT
  );

  const whereClause = {
    absensi: {
      tanggal: targetDateUtc,
      siswa: {
        ...(effectiveKelasId ? { kelasId: effectiveKelasId } : {}),
        ...(filters.siswaId ? { id: filters.siswaId } : {}),
      },
    },
  };

  const cursorRow =
    !expiredByRetention && filters.cursorId
      ? await prisma.lokasiGPS.findUnique({
          where: { id: filters.cursorId },
          select: { id: true, waktuCatat: true },
        })
      : null;

  const pageWhereClause = cursorRow
    ? {
        ...whereClause,
        OR: [
          { waktuCatat: { lt: cursorRow.waktuCatat } },
          { waktuCatat: cursorRow.waktuCatat, id: { lt: cursorRow.id } },
        ],
      }
    : whereClause;

  const [totalCount, records] = expiredByRetention
    ? [0, []]
    : await Promise.all([
        prisma.lokasiGPS.count({ where: whereClause }),
        prisma.lokasiGPS.findMany({
          where: pageWhereClause,
          select: {
            id: true,
            latitude: true,
            longitude: true,
            akurasi: true,
            waktuCatat: true,
            absensi: {
              select: {
                status: true,
                lokasiValid: true,
                jarakMeter: true,
                siswa: {
                  select: {
                    id: true,
                    nis: true,
                    pengguna: { select: { nama: true } },
                    kelas: { select: { id: true, namaKelas: true } },
                  },
                },
              },
            },
          },
          orderBy: [{ waktuCatat: 'desc' }, { id: 'desc' }],
          take: limit,
        }),
      ]);

  const items = records
    .filter((r) => Boolean(r.absensi))
    .map((r) => ({
      id: r.id,
      siswaId: r.absensi!.siswa.id,
      nis: r.absensi!.siswa.nis,
      namaSiswa: r.absensi!.siswa.pengguna.nama,
      kelasId: r.absensi!.siswa.kelas.id,
      namaKelas: r.absensi!.siswa.kelas.namaKelas,
      statusAbsensi: r.absensi!.status,
      lokasiValid: r.absensi!.lokasiValid,
      jarakMeter: r.absensi!.jarakMeter,
      latitude: r.latitude,
      longitude: r.longitude,
      akurasi: r.akurasi,
      waktuCatat: formatTimeWib(r.waktuCatat),
    }));

  const nextCursorId = records.length === limit ? records[records.length - 1].id : null;

  return {
    tanggal: formatDateOnlyUtc(targetDateUtc),
    retensiBulan: config.retensiGPSBulan,
    expiredByRetention,
    totalCount,
    truncated: totalCount > items.length,
    nextCursorId,
    pesanRetensi: expiredByRetention
      ? `Data koordinat GPS pada tanggal tersebut telah melewati masa retensi ${config.retensiGPSBulan} bulan dan dihapus otomatis (BR-18). Data status kehadiran tetap tersimpan.`
      : null,
    konfigurasiPeta: {
      namaSekolah: config.namaSekolah,
      latSekolah: config.latSekolah,
      lngSekolah: config.lngSekolah,
      radiusMeter: config.radiusMeter,
    },
    items,
  };
}
