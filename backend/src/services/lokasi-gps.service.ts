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
import { getKonfigurasiSekolah } from './shared-attendance.service';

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
  }
) {
  const config = await getKonfigurasiSekolah(prisma);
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

  const records = expiredByRetention
    ? []
    : await prisma.lokasiGPS.findMany({
        where: {
          absensi: {
            tanggal: targetDateUtc,
            siswa: {
              ...(effectiveKelasId ? { kelasId: effectiveKelasId } : {}),
              ...(filters.siswaId ? { id: filters.siswaId } : {}),
            },
          },
        },
        include: {
          absensi: {
            include: {
              siswa: {
                include: {
                  pengguna: { select: { nama: true } },
                  kelas: { select: { id: true, namaKelas: true } },
                },
              },
            },
          },
        },
        orderBy: { waktuCatat: 'desc' },
      });

  return {
    tanggal: formatDateOnlyUtc(targetDateUtc),
    retensiBulan: config.retensiGPSBulan,
    expiredByRetention,
    pesanRetensi: expiredByRetention
      ? `Data koordinat GPS pada tanggal tersebut telah melewati masa retensi ${config.retensiGPSBulan} bulan dan dihapus otomatis (BR-18). Data status kehadiran tetap tersimpan.`
      : null,
    konfigurasiPeta: {
      namaSekolah: config.namaSekolah,
      latSekolah: config.latSekolah,
      lngSekolah: config.lngSekolah,
      radiusMeter: config.radiusMeter,
    },
    items: records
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
      })),
  };
}
