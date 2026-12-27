import { StatusAbsensi } from '@prisma/client';
import { prisma } from '../config/prisma';
import { env } from '../config/env';
import { removePrivateFiles } from '../config/supabase';
import {
  formatDateOnlyUtc,
  getWibParts,
  isAfterWibTime,
  subtractMonthsUtc,
} from '../utils/time';
import {
  getKonfigurasiSekolah,
  isEffectiveSchoolDayBoolean,
} from './shared-attendance.service';
import { invalidateDashboardSekolahCache } from './dashboard.service';

/**
 * FR-07 & BR-19:
 * Dijalankan pukul 00:05 WIB pada hari efektif untuk membuat record BELUM_ABSEN
 * bagi seluruh siswa aktif secara idempoten.
 */
export async function runInitHarian() {
  const now = new Date();
  const wib = getWibParts(now);
  const effectiveInfo = await isEffectiveSchoolDayBoolean(prisma, wib.dateUtc, now);

  if (!effectiveInfo.effective) {
    return {
      tanggal: wib.dateStr,
      hariEfektif: false,
      keterangan: effectiveInfo.reason,
      createdCount: 0,
    };
  }

  const activeStudents = await prisma.siswa.findMany({
    where: { pengguna: { isActive: true } },
    select: { id: true, kelasId: true },
  });

  if (activeStudents.length === 0) {
    return {
      tanggal: wib.dateStr,
      hariEfektif: true,
      createdCount: 0,
    };
  }

  const result = await prisma.absensi.createMany({
    data: activeStudents.map((s) => ({
      siswaId: s.id,
      kelasId: s.kelasId,
      tanggal: wib.dateUtc,
      status: StatusAbsensi.BELUM_ABSEN,
    })),
    skipDuplicates: true,
  });

  return {
    tanggal: wib.dateStr,
    hariEfektif: true,
    createdCount: result.count,
  };
}

/**
 * FR-07, BR-10, AT-08:
 * Dijalankan sesudah 07:00:00 WIB pada hari efektif.
 * Mengubah BELUM_ABSEN -> ALPA secara atomik (SELECT ... FOR UPDATE) HANYA bila tidak ada:
 * - PengajuanFoto PENDING
 * - Pengajuan sakit/izin PENDING
 * - LaporanKendala BARU
 */
export async function runTetapkanAlpa() {
  const now = new Date();
  const wib = getWibParts(now);
  const effectiveInfo = await isEffectiveSchoolDayBoolean(prisma, wib.dateUtc, now);

  if (!effectiveInfo.effective) {
    return {
      tanggal: wib.dateStr,
      hariEfektif: false,
      skippedReason: effectiveInfo.reason,
      updatedToAlpa: 0,
    };
  }

  const config = await getKonfigurasiSekolah(prisma);
  if (!isAfterWibTime(now, config.batasAlpa)) {
    return {
      tanggal: wib.dateStr,
      hariEfektif: true,
      skippedReason: `Belum melewati batas ALPA (${config.batasAlpa} WIB).`,
      updatedToAlpa: 0,
    };
  }

  const updatedCount = await prisma.$transaction(async (tx) => {
    // Pastikan seluruh siswa aktif memiliki baris Absensi hari ini sebelum mengunci
    const activeStudents = await tx.siswa.findMany({
      where: { pengguna: { isActive: true } },
      select: { id: true, kelasId: true },
    });

    if (activeStudents.length > 0) {
      await tx.absensi.createMany({
        data: activeStudents.map((s) => ({
          siswaId: s.id,
          kelasId: s.kelasId,
          tanggal: wib.dateUtc,
          status: StatusAbsensi.BELUM_ABSEN,
        })),
        skipDuplicates: true,
      });
    }

    // Kunci seluruh baris BELUM_ABSEN hari ini agar tidak bertabrakan dengan approval paralel
    await tx.$queryRaw`
      SELECT id FROM absensi
      WHERE tanggal = ${wib.dateUtc}::date AND status = 'BELUM_ABSEN'
      FOR UPDATE
    `;

    const affected = await tx.$executeRaw`
      UPDATE absensi a
      SET status = 'ALPA',
          sumber_status = 'OTOMATIS_SERVER',
          updated_at = NOW()
      WHERE a.tanggal = ${wib.dateUtc}::date
        AND a.status = 'BELUM_ABSEN'
        AND NOT EXISTS (
          SELECT 1 FROM pengajuan_foto pf
          WHERE pf.absensi_id = a.id AND pf.status = 'PENDING'
        )
        AND NOT EXISTS (
          SELECT 1 FROM pengajuan p
          WHERE p.absensi_id = a.id AND p.status = 'PENDING'
        )
        AND NOT EXISTS (
          SELECT 1 FROM laporan_kendala lk
          WHERE lk.siswa_id = a.siswa_id
            AND lk.tanggal = a.tanggal
            AND lk.status = 'BARU'
        )
    `;

    return Number(affected);
  }, { maxWait: 10_000, timeout: 30_000 });

  invalidateDashboardSekolahCache();

  return {
    tanggal: wib.dateStr,
    hariEfektif: true,
    updatedToAlpa: updatedCount,
  };
}

/**
 * FR-13 & BR-18:
 * Menghapus koordinat LokasiGPS yang lebih lama dari retensiGPSBulan (default 1 bulan)
 * sambil mempertahankan seluruh data Absensi. Juga membersihkan file foto melewati retensiFotoBulan.
 */
export async function runRetensiHarian() {
  const now = new Date();
  const config = await getKonfigurasiSekolah(prisma);

  const gpsCutoff = subtractMonthsUtc(now, config.retensiGPSBulan);
  const deletedGps = await prisma.lokasiGPS.deleteMany({
    where: {
      waktuCatat: { lt: gpsCutoff },
    },
  });

  const fotoCutoff = subtractMonthsUtc(now, config.retensiFotoBulan);
  const expiredPhotos = await prisma.pengajuanFoto.findMany({
    where: {
      createdAt: { lt: fotoCutoff },
      fotoPath: { not: '' },
    },
    select: { id: true, fotoPath: true },
    take: 200,
  });

  let deletedStorageCount = 0;
  let failedStorageCount = 0;
  if (expiredPhotos.length > 0) {
    const paths = expiredPhotos.map((p) => p.fotoPath);
    const removal = await removePrivateFiles(env.supabaseBucketFoto, paths);
    deletedStorageCount = removal.removedPaths.length;
    failedStorageCount = removal.failedCount;
    if (removal.removedPaths.length > 0) {
      await prisma.pengajuanFoto.updateMany({
        where: { fotoPath: { in: removal.removedPaths } },
        data: { fotoPath: '' },
      });
    }
  }

  return {
    tanggalJalankan: formatDateOnlyUtc(getWibParts(now).dateUtc),
    gpsCutoff: gpsCutoff.toISOString(),
    deletedGpsCount: deletedGps.count,
    deletedStorageFotoCount: deletedStorageCount,
    failedStorageFotoCount: failedStorageCount,
  };
}
