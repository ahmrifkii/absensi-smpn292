import ExcelJS from 'exceljs';
import {
  MetodeAbsensi,
  Prisma,
  StatusAbsensi,
  StatusPengajuan,
  SumberStatus,
} from '@prisma/client';
import { prisma } from '../config/prisma';
import { invalidateAuthCache } from '../middlewares/auth.middleware';
import { AuthUserContext } from '../types/express';
import { AppError } from '../utils/errors';
import { validateGpsSubmission } from '../utils/geo';
import {
  classifyArrivalStatus,
  formatDateOnlyUtc,
  formatTimeWib,
  getWibParts,
  parseDateOnlyUtc,
  validateExportRangeDays,
} from '../utils/time';
import {
  assertNoActiveProcess,
  ensureEffectiveSchoolDay,
  findActiveProcesses,
  getHariLiburCached,
  getKonfigurasiSekolahCached,
  isFinalAttendanceStatus,
  lockOrCreateTodayAbsensi,
} from './shared-attendance.service';
import { invalidateDashboardSekolahCache } from './dashboard.service';

async function findTodayIdempotentReplay(
  siswaId: number,
  kunciPermintaan: string,
  todayDateStr: string
) {
  const existing = await prisma.absensi.findUnique({
    where: { kunciPermintaan },
  });
  if (!existing) {
    return null;
  }
  if (existing.siswaId !== siswaId || formatDateOnlyUtc(existing.tanggal) !== todayDateStr) {
    throw new AppError(409, 'IDEMPOTENCY_CONFLICT', 'Kunci permintaan sudah digunakan.');
  }
  return {
    id: existing.id,
    tanggal: formatDateOnlyUtc(existing.tanggal),
    jamAbsen: formatTimeWib(existing.jamAbsen),
    status: existing.status,
    metode: existing.metode,
    lokasiValid: existing.lokasiValid,
    idempotentReplay: true,
  };
}

async function findReplayAfterLockWait(
  siswaId: number,
  kunciPermintaan: string,
  todayDateStr: string,
  tanggalUtc: Date
) {
  const direct = await findTodayIdempotentReplay(siswaId, kunciPermintaan, todayDateStr);
  if (direct) return direct;

  await prisma.$queryRaw`
    SELECT id FROM absensi
    WHERE siswa_id = ${siswaId} AND tanggal = ${tanggalUtc}::date
    FOR SHARE
  `;
  return findTodayIdempotentReplay(siswaId, kunciPermintaan, todayDateStr);
}

type GpsAbsenResult = {
  id: number;
  tanggal: string;
  jamAbsen: string | null;
  status: StatusAbsensi;
  metode: MetodeAbsensi | null;
  lokasiValid: boolean | null;
  idempotentReplay: boolean;
};

const inFlightGpsOps = new Map<string, Promise<GpsAbsenResult>>();

export async function submitAbsenGps(
  ctx: AuthUserContext,
  input: {
    latitude: number;
    longitude: number;
    akurasi: number;
    isMocked: boolean;
    kunciPermintaan: string;
    deviceId?: string;
  }
): Promise<GpsAbsenResult> {
  if (!ctx.siswaId) {
    throw new AppError(403, 'FORBIDDEN', 'Hanya siswa yang dapat melakukan absensi GPS.');
  }
  const todayStr = getWibParts(new Date()).dateStr;
  const inflightKey = `${ctx.siswaId}:${todayStr}:${input.kunciPermintaan}`;
  const pending = inFlightGpsOps.get(inflightKey);
  if (pending) {
    return pending;
  }
  const op = executeAbsenGps(ctx, ctx.siswaId, input).finally(() => {
    if (inFlightGpsOps.get(inflightKey) === op) {
      inFlightGpsOps.delete(inflightKey);
    }
  });
  inFlightGpsOps.set(inflightKey, op);
  return op;
}

async function executeAbsenGps(
  ctx: AuthUserContext,
  siswaId: number,
  input: {
    latitude: number;
    longitude: number;
    akurasi: number;
    isMocked: boolean;
    kunciPermintaan: string;
    deviceId?: string;
  }
): Promise<GpsAbsenResult> {
  const now = new Date();
  const wib = getWibParts(now);

  // AUDIT FIX (KRITIS): device binding wajib dari aplikasi Android & klaim token (bukan body).
  if (!ctx.deviceId) {
    throw new AppError(
      403,
      'DEVICE_REQUIRED',
      'Absensi GPS hanya dapat dilakukan melalui aplikasi Android sekolah. Gunakan aplikasi, atau ajukan absensi foto / laporkan kendala.'
    );
  }

  let boundDeviceId = ctx.siswaDeviceId;
  if (!boundDeviceId || boundDeviceId !== ctx.deviceId) {
    const siswaRecord = await prisma.siswa.findUnique({
      where: { id: siswaId },
      select: { deviceId: true },
    });
    boundDeviceId = siswaRecord?.deviceId ?? null;
    if (boundDeviceId === ctx.deviceId) {
      invalidateAuthCache(ctx.penggunaId);
    }
  }
  if (!boundDeviceId || boundDeviceId !== ctx.deviceId) {
    throw new AppError(
      403,
      'DEVICE_MISMATCH',
      'Perangkat tidak cocok dengan perangkat yang terdaftar. Login ulang atau hubungi Operator.'
    );
  }

  // Validasi awal DI LUAR transaksi (memakai cache 60 dtk) agar permintaan tidak sah/di luar radius/lewat jam
  // tidak membuka koneksi transaksi database sama sekali saat jam masuk sibuk.
  await ensureEffectiveSchoolDay(prisma, wib.dateUtc, now);
  const config = await getKonfigurasiSekolahCached();
  const arrival = classifyArrivalStatus(now, config.batasHadir, config.batasAlpa);
  if (arrival === 'LEWAT_BATAS') {
    const replay = await findReplayAfterLockWait(siswaId, input.kunciPermintaan, wib.dateStr, wib.dateUtc);
    if (replay) return replay;
    throw new AppError(
      400,
      'OUTSIDE_ATTENDANCE_WINDOW',
      `Waktu absensi GPS telah melewati pukul ${config.batasAlpa} WIB. Gunakan fitur Laporkan Kendala jika ada hal mendesak.`
    );
  }

  // Validasi GPS di server (BR-04 & BR-05 tanpa bocorkan jarak/radius ke siswa)
  const geoResult = validateGpsSubmission({
    lat: input.latitude,
    lng: input.longitude,
    akurasi: input.akurasi,
    isMocked: input.isMocked,
    schoolLat: config.latSekolah,
    schoolLng: config.lngSekolah,
    radiusMeter: config.radiusMeter,
    ambangAkurasiGps: config.ambangAkurasiGPS,
  });
  if (!geoResult.valid) {
    const replay = await findReplayAfterLockWait(siswaId, input.kunciPermintaan, wib.dateStr, wib.dateUtc);
    if (replay) return replay;
    throw new AppError(400, geoResult.reasonCode, geoResult.userMessage);
  }

  try {
    const txResult = await prisma.$transaction(
      async (tx) => {
        // Kunci baris absensi harian siswa (1 query pada jalur normal)
        const absensi = await lockOrCreateTodayAbsensi(tx, siswaId, wib.dateUtc);

        // Idempoten saat retry sinyal lemah
        if (absensi.kunciPermintaan && absensi.kunciPermintaan === input.kunciPermintaan) {
          return {
            id: absensi.id,
            tanggal: formatDateOnlyUtc(absensi.tanggal),
            jamAbsen: formatTimeWib(absensi.jamAbsen),
            status: absensi.status,
            metode: absensi.metode,
            lokasiValid: absensi.lokasiValid,
            idempotentReplay: true,
          };
        }

        const crossKey = await tx.absensi.findUnique({
          where: { kunciPermintaan: input.kunciPermintaan },
          select: { id: true },
        });
        if (crossKey) {
          throw new AppError(409, 'IDEMPOTENCY_CONFLICT', 'Kunci permintaan sudah digunakan.');
        }

        if (isFinalAttendanceStatus(absensi.status) || absensi.status !== StatusAbsensi.BELUM_ABSEN) {
          throw new AppError(
            409,
            'ATTENDANCE_ALREADY_SET',
            `Status absensi hari ini sudah tercatat sebagai ${absensi.status}.`
          );
        }

        // Pastikan tidak ada pengajuan PENDING / kendala BARU (1 query gabungan)
        const active = await findActiveProcesses(tx, {
          absensiId: absensi.id,
          siswaId,
          tanggalUtc: wib.dateUtc,
        });
        assertNoActiveProcess(active);

        // Simpan absensi + LokasiGPS dalam 1 operasi nested write Prisma
        const nextStatus = arrival === 'HADIR' ? StatusAbsensi.HADIR : StatusAbsensi.TELAT;
        const updated = await tx.absensi.update({
          where: { id: absensi.id },
          data: {
            jamAbsen: now,
            status: nextStatus,
            sumberStatus: SumberStatus.ABSEN_SISWA,
            metode: MetodeAbsensi.GPS,
            lokasiValid: true,
            jarakMeter: geoResult.jarakMeter,
            kunciPermintaan: input.kunciPermintaan,
            lokasiGps: {
              create: {
                latitude: input.latitude,
                longitude: input.longitude,
                akurasi: input.akurasi,
                isMocked: input.isMocked,
                waktuCatat: now,
              },
            },
          },
        });

        // BR-05: Jangan kembalikan jarakMeter atau koordinat sekolah ke Siswa
        return {
          id: updated.id,
          tanggal: formatDateOnlyUtc(updated.tanggal),
          jamAbsen: formatTimeWib(updated.jamAbsen),
          status: updated.status,
          metode: updated.metode,
          lokasiValid: true,
          idempotentReplay: false,
        };
      },
      { maxWait: 8_000, timeout: 15_000 }
    );
    invalidateDashboardSekolahCache();
    return txResult;
  } catch (err) {
    if (err instanceof Prisma.PrismaClientKnownRequestError && err.code === 'P2002') {
      const replay = await findTodayIdempotentReplay(siswaId, input.kunciPermintaan, wib.dateStr);
      if (replay) return replay;
    }
    throw err;
  }
}

export async function getRiwayatSiswa(ctx: AuthUserContext, bulan?: string) {
  if (!ctx.siswaId) {
    throw new AppError(403, 'FORBIDDEN', 'Hanya siswa yang dapat mengakses riwayat ini.');
  }

  let dateFilter: { gte: Date; lte: Date } | undefined;
  if (bulan) {
    if (!/^\d{4}-\d{2}$/.test(bulan)) {
      throw new AppError(400, 'INVALID_MONTH', 'Format bulan harus YYYY-MM.');
    }
    const [y, m] = bulan.split('-').map(Number);
    const start = new Date(Date.UTC(y, m - 1, 1));
    const end = new Date(Date.UTC(y, m, 0));
    dateFilter = { gte: start, lte: end };
  }

  const rows = await prisma.absensi.findMany({
    where: {
      siswaId: ctx.siswaId,
      ...(dateFilter ? { tanggal: dateFilter } : {}),
    },
    include: {
      pengajuanFoto: {
        orderBy: { createdAt: 'desc' },
        take: 1,
        select: {
          id: true,
          status: true,
          alasan: true,
          waktuPengajuan: true,
          waktuKeputusan: true,
          catatanKeputusan: true,
          pemeriksa: { select: { nama: true } },
        },
      },
      pengajuan: {
        orderBy: { createdAt: 'desc' },
        take: 1,
        select: {
          id: true,
          jenis: true,
          status: true,
          waktuPengajuan: true,
          waktuKeputusan: true,
          catatanKeputusan: true,
        },
      },
    },
    orderBy: { tanggal: 'desc' },
    take: 62,
  });

  // FR-14 & BR-05: tanpa GPS/jarak; jamAbsen null jika BELUM_ABSEN / PENDING / non-kehadiran
  return rows.map((row) => {
    const latestFoto = row.pengajuanFoto[0] ?? null;
    const latestIzin = row.pengajuan[0] ?? null;
    const isAttendanceTimeVisible =
      row.status === StatusAbsensi.HADIR || row.status === StatusAbsensi.TELAT;

    return {
      id: row.id,
      tanggal: formatDateOnlyUtc(row.tanggal),
      jamAbsen: isAttendanceTimeVisible ? formatTimeWib(row.jamAbsen) : null,
      status: row.status,
      sumberStatus: row.sumberStatus,
      metode: row.metode,
      pengajuanFoto: latestFoto
        ? {
            id: latestFoto.id,
            status: latestFoto.status,
            alasan: latestFoto.alasan,
            waktuPengajuan: formatTimeWib(latestFoto.waktuPengajuan),
            waktuKeputusan: formatTimeWib(latestFoto.waktuKeputusan),
            catatanKeputusan: latestFoto.catatanKeputusan,
            pemeriksa: latestFoto.pemeriksa?.nama ?? null,
          }
        : null,
      pengajuanSakitIzin: latestIzin
        ? {
            id: latestIzin.id,
            jenis: latestIzin.jenis,
            status: latestIzin.status,
            waktuPengajuan: formatTimeWib(latestIzin.waktuPengajuan),
            waktuKeputusan: formatTimeWib(latestIzin.waktuKeputusan),
            catatanKeputusan: latestIzin.catatanKeputusan,
          }
        : null,
    };
  });
}

export async function getStatusHariIniSiswa(ctx: AuthUserContext) {
  if (!ctx.siswaId) {
    throw new AppError(403, 'FORBIDDEN', 'Akses khusus siswa.');
  }

  const now = new Date();
  const wib = getWibParts(now);
  const isWeekend = wib.weekdayShort === 'Sat' || wib.weekdayShort === 'Sun';

  const [config, liburKeterangan, absensi, kendalaBaru] = await Promise.all([
    getKonfigurasiSekolahCached(),
    getHariLiburCached(wib.dateUtc),
    prisma.absensi.findUnique({
      where: { siswaId_tanggal: { siswaId: ctx.siswaId, tanggal: wib.dateUtc } },
      select: {
        status: true,
        jamAbsen: true,
        metode: true,
        pengajuanFoto: {
          orderBy: { createdAt: 'desc' },
          take: 1,
          select: {
            id: true,
            status: true,
            alasan: true,
            waktuPengajuan: true,
            waktuKeputusan: true,
            catatanKeputusan: true,
            pemeriksa: { select: { nama: true } },
          },
        },
        pengajuan: {
          orderBy: { createdAt: 'desc' },
          take: 1,
          select: {
            id: true,
            jenis: true,
            status: true,
            catatanKeputusan: true,
          },
        },
      },
    }),
    prisma.laporanKendala.findFirst({
      where: {
        siswaId: ctx.siswaId,
        tanggal: wib.dateUtc,
        status: 'BARU',
      },
      orderBy: { waktuLapor: 'desc' },
      select: {
        id: true,
        jenisKendala: true,
        status: true,
      },
    }),
  ]);

  const latestFoto = absensi?.pengajuanFoto[0] ?? null;
  const latestIzin = absensi?.pengajuan[0] ?? null;
  const statusAbsensi = absensi?.status ?? StatusAbsensi.BELUM_ABSEN;
  const isAttendanceTimeVisible =
    statusAbsensi === StatusAbsensi.HADIR || statusAbsensi === StatusAbsensi.TELAT;
  const hariEfektif = !isWeekend && !liburKeterangan;
  const keteranganHariNonEfektif = isWeekend ? 'Akhir pekan' : liburKeterangan;

  let bisaAbsenGps = true;
  let alasanTidakBisaAbsenGps: string | null = null;
  if (!hariEfektif) {
    bisaAbsenGps = false;
    alasanTidakBisaAbsenGps = `Hari ini bukan hari efektif sekolah (${keteranganHariNonEfektif ?? 'Libur'}). Absensi tidak dibuka.`;
  } else if (isFinalAttendanceStatus(statusAbsensi) || statusAbsensi !== StatusAbsensi.BELUM_ABSEN) {
    bisaAbsenGps = false;
    alasanTidakBisaAbsenGps = `Status absensi hari ini sudah tercatat sebagai ${statusAbsensi}.`;
  } else if (latestFoto?.status === StatusPengajuan.PENDING) {
    bisaAbsenGps = false;
    alasanTidakBisaAbsenGps = 'Masih ada pengajuan absensi foto yang menunggu persetujuan.';
  } else if (latestIzin?.status === StatusPengajuan.PENDING) {
    bisaAbsenGps = false;
    alasanTidakBisaAbsenGps = 'Masih ada pengajuan sakit/izin yang menunggu verifikasi wali kelas.';
  } else if (kendalaBaru) {
    bisaAbsenGps = false;
    alasanTidakBisaAbsenGps = 'Masih ada laporan kendala yang sedang diproses wali kelas.';
  } else if (classifyArrivalStatus(now, config.batasHadir, config.batasAlpa) === 'LEWAT_BATAS') {
    bisaAbsenGps = false;
    alasanTidakBisaAbsenGps = `Waktu absensi GPS telah melewati pukul ${config.batasAlpa} WIB. Gunakan menu Laporkan Kendala jika ada hal mendesak.`;
  }

  return {
    tanggal: wib.dateStr,
    waktuServerWib: wib.timeStr,
    hariEfektif,
    keteranganHariNonEfektif,
    batasHadir: config.batasHadir,
    batasAlpa: config.batasAlpa,
    batasPengajuan: config.batasPengajuan,
    ambangAkurasiGps: config.ambangAkurasiGPS,
    bisaAbsenGps,
    alasanTidakBisaAbsenGps,
    status: statusAbsensi,
    jamAbsen: isAttendanceTimeVisible ? formatTimeWib(absensi?.jamAbsen) : null,
    metode: absensi?.metode ?? null,
    pengajuanFotoAktif: latestFoto
      ? {
          id: latestFoto.id,
          status: latestFoto.status,
          alasan: latestFoto.alasan,
          waktuPengajuan: formatTimeWib(latestFoto.waktuPengajuan),
          waktuKeputusan: formatTimeWib(latestFoto.waktuKeputusan),
          catatanKeputusan: latestFoto.catatanKeputusan,
          pemeriksa: latestFoto.pemeriksa?.nama ?? null,
        }
      : null,
    pengajuanSakitIzinAktif: latestIzin
      ? {
          id: latestIzin.id,
          jenis: latestIzin.jenis,
          status: latestIzin.status,
          catatanKeputusan: latestIzin.catatanKeputusan,
        }
      : null,
    kendalaAktif: kendalaBaru
      ? {
          id: kendalaBaru.id,
          jenisKendala: kendalaBaru.jenisKendala,
          status: kendalaBaru.status,
        }
      : null,
  };
}

/**
 * UC-10, BR-12, FR-20:
 * Ekspor data kehadiran kelas Wali Kelas ke Excel (maks 31 hari).
 * Menyertakan Metode Absensi dan Status Pengajuan Foto; TIDAK menyertakan foto/tautan foto.
 */
export async function exportExcelKelas(
  ctx: AuthUserContext,
  tanggalMulaiStr: string,
  tanggalAkhirStr: string
): Promise<{ buffer: Buffer; fileName: string }> {
  if (!ctx.waliKelasKelasId) {
    throw new AppError(403, 'FORBIDDEN', 'Hanya wali kelas terdaftar yang dapat mengekspor data kelas.');
  }

  const { startUtc, endUtc } = validateExportRangeDays(tanggalMulaiStr, tanggalAkhirStr);

  const kelas = await prisma.kelas.findUnique({
    where: { id: ctx.waliKelasKelasId },
    select: { id: true, namaKelas: true },
  });
  if (!kelas) {
    throw new AppError(404, 'CLASS_NOT_FOUND', 'Kelas wali kelas tidak ditemukan.');
  }

  const rows = await prisma.absensi.findMany({
    where: {
      siswa: { kelasId: kelas.id },
      tanggal: { gte: startUtc, lte: endUtc },
    },
    include: {
      siswa: {
        include: {
          pengguna: { select: { nama: true } },
        },
      },
      pengajuanFoto: {
        orderBy: { createdAt: 'desc' },
        take: 1,
        select: { status: true },
      },
    },
    orderBy: [{ tanggal: 'asc' }, { siswa: { nis: 'asc' } }],
  });

  const workbook = new ExcelJS.Workbook();
  workbook.creator = 'Sistem Absensi SMPN 292 Jakarta Barat';
  workbook.created = new Date();

  const sheet = workbook.addWorksheet(`Absensi ${kelas.namaKelas}`);
  sheet.columns = [
    { header: 'Tanggal', key: 'tanggal', width: 14 },
    { header: 'NIS', key: 'nis', width: 16 },
    { header: 'Nama', key: 'nama', width: 28 },
    { header: 'Kelas', key: 'kelas', width: 10 },
    { header: 'Jam Absen', key: 'jamAbsen', width: 14 },
    { header: 'Status', key: 'status', width: 15 },
    { header: 'Metode Absensi', key: 'metode', width: 22 },
    { header: 'Status Pengajuan Foto', key: 'statusFoto', width: 22 },
  ];

  sheet.getRow(1).font = { bold: true };

  for (const row of rows) {
    const showTime =
      row.status === StatusAbsensi.HADIR || row.status === StatusAbsensi.TELAT;
    const fotoStatus: StatusPengajuan | null = row.pengajuanFoto[0]?.status ?? null;

    sheet.addRow({
      tanggal: formatDateOnlyUtc(row.tanggal),
      nis: row.siswa.nis,
      nama: row.siswa.pengguna.nama,
      kelas: kelas.namaKelas,
      jamAbsen: showTime ? formatTimeWib(row.jamAbsen) ?? '-' : '-',
      status: row.status,
      metode: row.metode ?? '-',
      statusFoto: fotoStatus ?? '-',
    });
  }

  const arrayBuffer = await workbook.xlsx.writeBuffer();
  const buffer = Buffer.from(arrayBuffer);
  const fileName = `Absensi_${kelas.namaKelas}_${tanggalMulaiStr}_sd_${tanggalAkhirStr}.xlsx`;
  return { buffer, fileName };
}

/**
 * AUDIT FIX (celah fitur): sebelumnya hanya Wali Kelas yang bisa ekspor (per kelas). Operator/Kepala
 * Sekolah/Wakasek kini bisa ekspor rekap seluruh sekolah atau satu kelas.
 * Seluruh sekolah dibatasi 8 hari agar aman untuk memori & batas waktu fungsi serverless;
 * untuk rentang hingga 31 hari pilih satu kelas.
 */
export async function exportExcelSekolah(
  tanggalMulaiStr: string,
  tanggalAkhirStr: string,
  kelasId?: number
): Promise<{ buffer: Buffer; fileName: string }> {
  const { startUtc, endUtc, totalDays } = validateExportRangeDays(tanggalMulaiStr, tanggalAkhirStr);
  if (!kelasId && totalDays > 8) {
    throw new AppError(
      400,
      'EXPORT_RANGE_EXCEEDED',
      'Ekspor seluruh sekolah maksimal 8 hari. Pilih satu kelas untuk rentang hingga 31 hari.'
    );
  }

  let labelKelas = 'Semua-Kelas';
  if (kelasId) {
    const kelas = await prisma.kelas.findUnique({ where: { id: kelasId }, select: { namaKelas: true } });
    if (!kelas) {
      throw new AppError(404, 'CLASS_NOT_FOUND', 'Kelas tidak ditemukan.');
    }
    labelKelas = kelas.namaKelas;
  }

  const rows = await prisma.absensi.findMany({
    where: {
      tanggal: { gte: startUtc, lte: endUtc },
      ...(kelasId ? { siswa: { kelasId } } : {}),
    },
    select: {
      tanggal: true,
      jamAbsen: true,
      status: true,
      metode: true,
      siswa: {
        select: {
          nis: true,
          kelas: { select: { namaKelas: true } },
          pengguna: { select: { nama: true } },
        },
      },
    },
    orderBy: [{ tanggal: 'asc' }, { siswa: { kelas: { namaKelas: 'asc' } } }, { siswa: { nis: 'asc' } }],
  });

  const workbook = new ExcelJS.Workbook();
  workbook.creator = 'Sistem Absensi SMPN 292 Jakarta Barat';
  workbook.created = new Date();
  const sheet = workbook.addWorksheet('Rekap Absensi');
  sheet.columns = [
    { header: 'Tanggal', key: 'tanggal', width: 14 },
    { header: 'Kelas', key: 'kelas', width: 10 },
    { header: 'NIS', key: 'nis', width: 16 },
    { header: 'Nama', key: 'nama', width: 28 },
    { header: 'Jam Absen', key: 'jamAbsen', width: 14 },
    { header: 'Status', key: 'status', width: 15 },
    { header: 'Metode Absensi', key: 'metode', width: 22 },
  ];
  sheet.getRow(1).font = { bold: true };

  for (const row of rows) {
    const showTime = row.status === StatusAbsensi.HADIR || row.status === StatusAbsensi.TELAT;
    sheet.addRow({
      tanggal: formatDateOnlyUtc(row.tanggal),
      kelas: row.siswa.kelas.namaKelas,
      nis: row.siswa.nis,
      nama: row.siswa.pengguna.nama,
      jamAbsen: showTime ? formatTimeWib(row.jamAbsen) ?? '-' : '-',
      status: row.status,
      metode: row.metode ?? '-',
    });
  }

  const buffer = Buffer.from(await workbook.xlsx.writeBuffer());
  const fileName = `Rekap_${labelKelas}_${tanggalMulaiStr}_sd_${tanggalAkhirStr}.xlsx`;
  return { buffer, fileName };
}

export function parseOptionalDateParam(dateStr?: string): Date {
  if (!dateStr) {
    return getWibParts(new Date()).dateUtc;
  }
  return parseDateOnlyUtc(dateStr);
}
