import ExcelJS from 'exceljs';
import {
  MetodeAbsensi,
  StatusAbsensi,
  StatusPengajuan,
  SumberStatus,
} from '@prisma/client';
import { prisma } from '../config/prisma';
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
  getKonfigurasiSekolah,
  isFinalAttendanceStatus,
  lockOrCreateTodayAbsensi,
} from './shared-attendance.service';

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
) {
  if (!ctx.siswaId) {
    throw new AppError(403, 'FORBIDDEN', 'Hanya siswa yang dapat melakukan absensi GPS.');
  }
  const siswaId = ctx.siswaId;
  const now = new Date();
  const wib = getWibParts(now);

  return prisma.$transaction(async (tx) => {
    // UC-02 A4 & FR-20: Idempotency check jika request dikirim ulang
    const existingIdempotent = await tx.absensi.findUnique({
      where: { kunciPermintaan: input.kunciPermintaan },
    });
    if (existingIdempotent) {
      if (existingIdempotent.siswaId !== siswaId) {
        throw new AppError(409, 'IDEMPOTENCY_CONFLICT', 'Kunci permintaan sudah digunakan.');
      }
      return {
        id: existingIdempotent.id,
        tanggal: formatDateOnlyUtc(existingIdempotent.tanggal),
        jamAbsen: formatTimeWib(existingIdempotent.jamAbsen),
        status: existingIdempotent.status,
        metode: existingIdempotent.metode,
        lokasiValid: existingIdempotent.lokasiValid,
        idempotentReplay: true,
      };
    }

    // Cek device binding siswa jika perangkat terikat
    const siswaRecord = await tx.siswa.findUnique({
      where: { id: siswaId },
      select: { deviceId: true },
    });
    if (siswaRecord?.deviceId && input.deviceId && siswaRecord.deviceId !== input.deviceId) {
      throw new AppError(
        403,
        'DEVICE_MISMATCH',
        'Perangkat tidak cocok dengan perangkat yang terdaftar.'
      );
    }

    // 1. Cek hari efektif sekolah (BR-19)
    await ensureEffectiveSchoolDay(tx, wib.dateUtc, now);

    // 2. Cek batas waktu server WIB <= batasAlpa (07:00:00 WIB) (BR-02, BR-03, BR-14)
    const config = await getKonfigurasiSekolah(tx);
    const arrival = classifyArrivalStatus(now, config.batasHadir, config.batasAlpa);
    if (arrival === 'LEWAT_BATAS') {
      throw new AppError(
        400,
        'OUTSIDE_ATTENDANCE_WINDOW',
        'Waktu absensi GPS telah melewati pukul 07:00:00 WIB. Gunakan fitur Laporkan Kendala jika ada hal mendesak.'
      );
    }

    // 3. Kunci baris absensi harian siswa (SELECT ... FOR UPDATE)
    const absensi = await lockOrCreateTodayAbsensi(tx, siswaId, wib.dateUtc);
    if (isFinalAttendanceStatus(absensi.status) || absensi.status !== StatusAbsensi.BELUM_ABSEN) {
      throw new AppError(
        409,
        'ATTENDANCE_ALREADY_SET',
        `Status absensi hari ini sudah tercatat sebagai ${absensi.status}.`
      );
    }

    // 4. Pastikan tidak ada pengajuan PENDING / kendala BARU (BR-14)
    const active = await findActiveProcesses(tx, {
      absensiId: absensi.id,
      siswaId,
      tanggalUtc: wib.dateUtc,
    });
    assertNoActiveProcess(active);

    // 5. Validasi GPS di server (BR-04 & BR-05 tanpa bocorkan jarak/radius ke siswa)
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
      throw new AppError(400, geoResult.reasonCode, geoResult.userMessage);
    }

    // 6. Simpan absensi + LokasiGPS dalam 1 transaksi atomik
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
      },
    });

    await tx.lokasiGPS.create({
      data: {
        absensiId: updated.id,
        latitude: input.latitude,
        longitude: input.longitude,
        akurasi: input.akurasi,
        isMocked: input.isMocked,
        waktuCatat: now,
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
  });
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
  const config = await getKonfigurasiSekolah(prisma);
  const libur = await prisma.hariLibur.findUnique({ where: { tanggal: wib.dateUtc } });
  const isWeekend = wib.weekdayShort === 'Sat' || wib.weekdayShort === 'Sun';

  const absensi = await prisma.absensi.findUnique({
    where: { siswaId_tanggal: { siswaId: ctx.siswaId, tanggal: wib.dateUtc } },
    include: {
      pengajuanFoto: {
        orderBy: { createdAt: 'desc' },
        take: 1,
        include: {
          pemeriksa: { select: { nama: true } },
        },
      },
      pengajuan: {
        orderBy: { createdAt: 'desc' },
        take: 1,
      },
    },
  });

  const kendalaBaru = await prisma.laporanKendala.findFirst({
    where: {
      siswaId: ctx.siswaId,
      tanggal: wib.dateUtc,
      status: 'BARU',
    },
    orderBy: { waktuLapor: 'desc' },
  });

  const latestFoto = absensi?.pengajuanFoto[0] ?? null;
  const latestIzin = absensi?.pengajuan[0] ?? null;
  const statusAbsensi = absensi?.status ?? StatusAbsensi.BELUM_ABSEN;
  const isAttendanceTimeVisible =
    statusAbsensi === StatusAbsensi.HADIR || statusAbsensi === StatusAbsensi.TELAT;

  return {
    tanggal: wib.dateStr,
    waktuServerWib: wib.timeStr,
    hariEfektif: !isWeekend && !libur,
    keteranganHariNonEfektif: isWeekend ? 'Akhir pekan' : libur?.keterangan ?? null,
    batasHadir: config.batasHadir,
    batasAlpa: config.batasAlpa,
    batasPengajuan: config.batasPengajuan,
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

export function parseOptionalDateParam(dateStr?: string): Date {
  if (!dateStr) {
    return getWibParts(new Date()).dateUtc;
  }
  return parseDateOnlyUtc(dateStr);
}
