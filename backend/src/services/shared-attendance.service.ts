import {
  Absensi,
  KonfigurasiSekolah,
  Prisma,
  StatusAbsensi,
  StatusKendala,
  StatusPengajuan,
  SumberStatus,
} from '@prisma/client';
import { prisma } from '../config/prisma';
import { AppError } from '../utils/errors';
import { isAfterWibTime, isWeekendWib } from '../utils/time';

export type DbClient = Prisma.TransactionClient | typeof prisma;

export const FINAL_ATTENDANCE_STATUSES = new Set<StatusAbsensi>([
  StatusAbsensi.HADIR,
  StatusAbsensi.TELAT,
  StatusAbsensi.SAKIT,
  StatusAbsensi.IZIN,
]);

export function isFinalAttendanceStatus(status: StatusAbsensi): boolean {
  return FINAL_ATTENDANCE_STATUSES.has(status);
}

export async function getKonfigurasiSekolah(db: DbClient): Promise<KonfigurasiSekolah> {
  const config = await db.konfigurasiSekolah.findUnique({ where: { id: 1 } });
  if (!config) {
    throw new AppError(
      500,
      'SCHOOL_CONFIG_MISSING',
      'Konfigurasi sekolah belum diinisialisasi. Hubungi Operator.'
    );
  }
  return config;
}

export async function ensureEffectiveSchoolDay(
  db: DbClient,
  dateUtc: Date,
  referenceNow: Date = new Date()
): Promise<void> {
  if (isWeekendWib(referenceNow)) {
    throw new AppError(
      400,
      'NON_EFFECTIVE_DAY',
      'Hari ini merupakan akhir pekan (bukan hari efektif sekolah).'
    );
  }

  const libur = await db.hariLibur.findUnique({ where: { tanggal: dateUtc } });
  if (libur) {
    throw new AppError(
      400,
      'NON_EFFECTIVE_DAY',
      `Hari ini merupakan hari libur sekolah: ${libur.keterangan}.`
    );
  }
}

export async function isEffectiveSchoolDayBoolean(
  db: DbClient,
  dateUtc: Date,
  referenceNow: Date = new Date()
): Promise<{ effective: boolean; reason?: string }> {
  if (isWeekendWib(referenceNow)) {
    return { effective: false, reason: 'Akhir pekan' };
  }
  const libur = await db.hariLibur.findUnique({ where: { tanggal: dateUtc } });
  if (libur) {
    return { effective: false, reason: libur.keterangan };
  }
  return { effective: true };
}

/**
 * Mengambil atau membuat baris Absensi harian siswa secara idempoten lalu menguncinya
 * dengan SELECT ... FOR UPDATE di dalam transaksi aktif untuk mencegah race condition.
 */
export async function lockOrCreateTodayAbsensi(
  tx: Prisma.TransactionClient,
  siswaId: number,
  tanggalUtc: Date
): Promise<Absensi> {
  await tx.$executeRaw`
    INSERT INTO absensi (siswa_id, tanggal, status, created_at, updated_at)
    VALUES (${siswaId}, ${tanggalUtc}::date, 'BELUM_ABSEN', NOW(), NOW())
    ON CONFLICT (siswa_id, tanggal) DO NOTHING
  `;

  await tx.$queryRaw`
    SELECT id FROM absensi
    WHERE siswa_id = ${siswaId} AND tanggal = ${tanggalUtc}::date
    FOR UPDATE
  `;

  const row = await tx.absensi.findUnique({
    where: { siswaId_tanggal: { siswaId, tanggal: tanggalUtc } },
  });

  if (!row) {
    throw new AppError(500, 'ATTENDANCE_LOCK_FAILED', 'Gagal mengunci data absensi harian.');
  }

  return row;
}

export async function lockAbsensiById(
  tx: Prisma.TransactionClient,
  absensiId: number
): Promise<Absensi> {
  await tx.$queryRaw`
    SELECT id FROM absensi WHERE id = ${absensiId} FOR UPDATE
  `;
  const row = await tx.absensi.findUnique({ where: { id: absensiId } });
  if (!row) {
    throw new AppError(404, 'ATTENDANCE_NOT_FOUND', 'Data absensi tidak ditemukan.');
  }
  return row;
}

export interface ActiveProcessCheck {
  hasPendingFoto: boolean;
  hasPendingPengajuan: boolean;
  hasBaruKendala: boolean;
  pendingFotoId?: number;
  pendingPengajuanId?: number;
  baruKendalaId?: number;
}

export async function findActiveProcesses(
  db: DbClient,
  params: {
    absensiId: number;
    siswaId: number;
    tanggalUtc: Date;
    excludeFotoId?: number;
    excludePengajuanId?: number;
    excludeKendalaId?: number;
  }
): Promise<ActiveProcessCheck> {
  const [foto, pengajuan, kendala] = await Promise.all([
    db.pengajuanFoto.findFirst({
      where: {
        absensiId: params.absensiId,
        status: StatusPengajuan.PENDING,
        ...(params.excludeFotoId ? { id: { not: params.excludeFotoId } } : {}),
      },
      select: { id: true },
    }),
    db.pengajuan.findFirst({
      where: {
        absensiId: params.absensiId,
        status: StatusPengajuan.PENDING,
        ...(params.excludePengajuanId ? { id: { not: params.excludePengajuanId } } : {}),
      },
      select: { id: true },
    }),
    db.laporanKendala.findFirst({
      where: {
        siswaId: params.siswaId,
        tanggal: params.tanggalUtc,
        status: StatusKendala.BARU,
        ...(params.excludeKendalaId ? { id: { not: params.excludeKendalaId } } : {}),
      },
      select: { id: true },
    }),
  ]);

  return {
    hasPendingFoto: Boolean(foto),
    hasPendingPengajuan: Boolean(pengajuan),
    hasBaruKendala: Boolean(kendala),
    pendingFotoId: foto?.id,
    pendingPengajuanId: pengajuan?.id,
    baruKendalaId: kendala?.id,
  };
}

export function assertNoActiveProcess(active: ActiveProcessCheck): void {
  if (active.hasPendingFoto) {
    throw new AppError(
      409,
      'ACTIVE_PHOTO_PENDING',
      'Masih ada pengajuan absensi foto yang menunggu persetujuan pada hari ini.'
    );
  }
  if (active.hasPendingPengajuan) {
    throw new AppError(
      409,
      'ACTIVE_SUBMISSION_PENDING',
      'Masih ada pengajuan sakit/izin yang menunggu verifikasi wali kelas pada hari ini.'
    );
  }
  if (active.hasBaruKendala) {
    throw new AppError(
      409,
      'ACTIVE_ISSUE_REPORT',
      'Masih ada laporan kendala absensi berstatus BARU yang sedang diproses.'
    );
  }
}

export function hasAnyActiveProcess(active: ActiveProcessCheck): boolean {
  return active.hasPendingFoto || active.hasPendingPengajuan || active.hasBaruKendala;
}

/**
 * BR-16: Setelah pengajuan/laporan ditolak, tetapkan ALPA hanya jika status masih BELUM_ABSEN,
 * waktu server melewati batasAlpa (07:00:00 WIB), dan tidak ada pemberitahuan aktif lain.
 */
export async function applyAlpaOnRejectIfEligible(
  tx: Prisma.TransactionClient,
  params: {
    absensi: Absensi;
    siswaId: number;
    tanggalUtc: Date;
    now: Date;
    batasAlpa: string;
    excludeFotoId?: number;
    excludePengajuanId?: number;
    excludeKendalaId?: number;
  }
): Promise<Absensi> {
  if (params.absensi.status !== StatusAbsensi.BELUM_ABSEN) {
    return params.absensi;
  }

  if (!isAfterWibTime(params.now, params.batasAlpa)) {
    return params.absensi;
  }

  const otherActive = await findActiveProcesses(tx, {
    absensiId: params.absensi.id,
    siswaId: params.siswaId,
    tanggalUtc: params.tanggalUtc,
    excludeFotoId: params.excludeFotoId,
    excludePengajuanId: params.excludePengajuanId,
    excludeKendalaId: params.excludeKendalaId,
  });

  if (hasAnyActiveProcess(otherActive)) {
    return params.absensi;
  }

  return tx.absensi.update({
    where: { id: params.absensi.id },
    data: {
      status: StatusAbsensi.ALPA,
      sumberStatus: SumberStatus.OTOMATIS_SERVER,
    },
  });
}

export function assertStudentStoragePath(siswaId: number, path: string): void {
  const expectedPrefix = `siswa-${siswaId}/`;
  if (!path.startsWith(expectedPrefix) || path.includes('..')) {
    throw new AppError(403, 'INVALID_STORAGE_PATH', 'Path berkas tidak valid untuk akun siswa ini.');
  }
}
