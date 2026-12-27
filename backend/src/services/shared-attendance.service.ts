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
import { TtlCache } from '../utils/cache';
import { AppError } from '../utils/errors';
import { formatDateOnlyUtc, isAfterWibTime, isWeekendWib } from '../utils/time';

export type DbClient = Prisma.TransactionClient | typeof prisma;

export const FINAL_ATTENDANCE_STATUSES = new Set<StatusAbsensi>([
  StatusAbsensi.HADIR,
  StatusAbsensi.TELAT,
  StatusAbsensi.SAKIT,
  StatusAbsensi.IZIN,
]);

const CONFIG_CACHE_TTL_MS = 60_000;
const schoolConfigCache = new TtlCache<KonfigurasiSekolah>(4);
const hariLiburCache = new TtlCache<string | null>(64);

export function invalidateSchoolConfigCache(): void {
  schoolConfigCache.clear();
}

export function invalidateHariLiburCache(): void {
  hariLiburCache.clear();
}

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

export async function getKonfigurasiSekolahCached(): Promise<KonfigurasiSekolah> {
  return schoolConfigCache.getOrLoad('config:1', CONFIG_CACHE_TTL_MS, () =>
    getKonfigurasiSekolah(prisma)
  );
}

export async function getHariLiburCached(dateUtc: Date): Promise<string | null> {
  const key = formatDateOnlyUtc(dateUtc);
  return hariLiburCache.getOrLoad(key, CONFIG_CACHE_TTL_MS, async () => {
    const libur = await prisma.hariLibur.findUnique({
      where: { tanggal: dateUtc },
      select: { keterangan: true },
    });
    return libur?.keterangan ?? null;
  });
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

  const keterangan =
    db === prisma
      ? await getHariLiburCached(dateUtc)
      : (
          await db.hariLibur.findUnique({
            where: { tanggal: dateUtc },
            select: { keterangan: true },
          })
        )?.keterangan ?? null;

  if (keterangan) {
    throw new AppError(
      400,
      'NON_EFFECTIVE_DAY',
      `Hari ini merupakan hari libur sekolah: ${keterangan}.`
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
  const keterangan =
    db === prisma
      ? await getHariLiburCached(dateUtc)
      : (
          await db.hariLibur.findUnique({
            where: { tanggal: dateUtc },
            select: { keterangan: true },
          })
        )?.keterangan ?? null;

  if (keterangan) {
    return { effective: false, reason: keterangan };
  }
  return { effective: true };
}

async function selectLockedAbsensi(
  tx: Prisma.TransactionClient,
  siswaId: number,
  tanggalUtc: Date
): Promise<Absensi | null> {
  const rows = await tx.$queryRaw<Absensi[]>`
    SELECT id,
           siswa_id AS "siswaId",
           kelas_id AS "kelasId",
           tanggal,
           jam_absen AS "jamAbsen",
           status,
           sumber_status AS "sumberStatus",
           metode,
           lokasi_valid AS "lokasiValid",
           jarak_meter AS "jarakMeter",
           alasan_pengganti AS "alasanPengganti",
           kunci_permintaan AS "kunciPermintaan",
           laporan_kendala_id AS "laporanKendalaId",
           created_at AS "createdAt",
           updated_at AS "updatedAt"
    FROM absensi
    WHERE siswa_id = ${siswaId} AND tanggal = ${tanggalUtc}::date
    FOR UPDATE
  `;
  return rows[0] ?? null;
}

/**
 * Mengambil atau membuat baris Absensi harian siswa secara idempoten lalu menguncinya
 * dengan SELECT ... FOR UPDATE di dalam transaksi aktif untuk mencegah race condition.
 * Pada jalur normal (baris sudah dibuat oleh cron init-harian), hanya butuh 1 query.
 */
export async function lockOrCreateTodayAbsensi(
  tx: Prisma.TransactionClient,
  siswaId: number,
  tanggalUtc: Date
): Promise<Absensi> {
  const existing = await selectLockedAbsensi(tx, siswaId, tanggalUtc);
  if (existing) {
    return existing;
  }

  await tx.$executeRaw`
    INSERT INTO absensi (siswa_id, kelas_id, tanggal, status, created_at, updated_at)
    SELECT s.id, s.kelas_id, ${tanggalUtc}::date, 'BELUM_ABSEN', NOW(), NOW()
    FROM siswa s
    WHERE s.id = ${siswaId}
    ON CONFLICT (siswa_id, tanggal) DO NOTHING
  `;

  const row = await selectLockedAbsensi(tx, siswaId, tanggalUtc);
  if (!row) {
    throw new AppError(500, 'ATTENDANCE_LOCK_FAILED', 'Gagal mengunci data absensi harian.');
  }

  return row;
}

export async function lockAbsensiById(
  tx: Prisma.TransactionClient,
  absensiId: number
): Promise<Absensi> {
  const rows = await tx.$queryRaw<Absensi[]>`
    SELECT id,
           siswa_id AS "siswaId",
           kelas_id AS "kelasId",
           tanggal,
           jam_absen AS "jamAbsen",
           status,
           sumber_status AS "sumberStatus",
           metode,
           lokasi_valid AS "lokasiValid",
           jarak_meter AS "jarakMeter",
           alasan_pengganti AS "alasanPengganti",
           kunci_permintaan AS "kunciPermintaan",
           laporan_kendala_id AS "laporanKendalaId",
           created_at AS "createdAt",
           updated_at AS "updatedAt"
    FROM absensi
    WHERE id = ${absensiId}
    FOR UPDATE
  `;
  const row = rows[0];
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
  const excludeFotoSql = params.excludeFotoId
    ? Prisma.sql`AND id <> ${params.excludeFotoId}`
    : Prisma.empty;
  const excludePengajuanSql = params.excludePengajuanId
    ? Prisma.sql`AND id <> ${params.excludePengajuanId}`
    : Prisma.empty;
  const excludeKendalaSql = params.excludeKendalaId
    ? Prisma.sql`AND id <> ${params.excludeKendalaId}`
    : Prisma.empty;

  const rows = await db.$queryRaw<
    Array<{
      pendingFotoId: number | null;
      pendingPengajuanId: number | null;
      baruKendalaId: number | null;
    }>
  >`
    SELECT
      (
        SELECT id FROM pengajuan_foto
        WHERE absensi_id = ${params.absensiId}
          AND status = ${StatusPengajuan.PENDING}::"StatusPengajuan"
          ${excludeFotoSql}
        LIMIT 1
      ) AS "pendingFotoId",
      (
        SELECT id FROM pengajuan
        WHERE absensi_id = ${params.absensiId}
          AND status = ${StatusPengajuan.PENDING}::"StatusPengajuan"
          ${excludePengajuanSql}
        LIMIT 1
      ) AS "pendingPengajuanId",
      (
        SELECT id FROM laporan_kendala
        WHERE siswa_id = ${params.siswaId}
          AND tanggal = ${params.tanggalUtc}::date
          AND status = ${StatusKendala.BARU}::"StatusKendala"
          ${excludeKendalaSql}
        LIMIT 1
      ) AS "baruKendalaId"
  `;

  const row = rows[0];
  const pendingFotoId = row?.pendingFotoId ?? undefined;
  const pendingPengajuanId = row?.pendingPengajuanId ?? undefined;
  const baruKendalaId = row?.baruKendalaId ?? undefined;

  return {
    hasPendingFoto: pendingFotoId !== undefined,
    hasPendingPengajuan: pendingPengajuanId !== undefined,
    hasBaruKendala: baruKendalaId !== undefined,
    pendingFotoId,
    pendingPengajuanId,
    baruKendalaId,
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
