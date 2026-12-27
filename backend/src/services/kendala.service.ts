import {
  JenisKendala,
  MetodeAbsensi,
  Role,
  StatusAbsensi,
  StatusKendala,
  SumberStatus,
} from '@prisma/client';
import { prisma } from '../config/prisma';
import { invalidateDashboardSekolahCache } from './dashboard.service';
import { AuthUserContext } from '../types/express';
import { AppError } from '../utils/errors';
import {
  formatDateOnlyUtc,
  formatTimeWib,
  getWibParts,
  parseDateOnlyUtc,
} from '../utils/time';
import {
  applyAlpaOnRejectIfEligible,
  assertNoActiveProcess,
  ensureEffectiveSchoolDay,
  findActiveProcesses,
  getKonfigurasiSekolahCached,
  isFinalAttendanceStatus,
  lockOrCreateTodayAbsensi,
} from './shared-attendance.service';
import {
  createNotification,
  notifyKelasVerifiers,
  sendPushNotificationsBestEffort,
} from './notification.service';

export async function laporkanKendala(
  ctx: AuthUserContext,
  input: {
    siswaId?: number;
    jenisKendala: JenisKendala;
    keterangan: string;
    pesanError?: string;
    latitude?: number;
    longitude?: number;
    akurasi?: number;
  }
) {
  const now = new Date();
  const wib = getWibParts(now);

  let targetSiswaId: number;
  let targetKelasId: number;
  let targetSiswaNama = ctx.nama;
  const isWaliReporter = ctx.role === Role.WALI_KELAS;

  if (ctx.role === Role.SISWA && ctx.siswaId && ctx.siswaKelasId) {
    targetSiswaId = ctx.siswaId;
    targetKelasId = ctx.siswaKelasId;
  } else if (ctx.role === Role.WALI_KELAS && ctx.waliKelasKelasId) {
    if (!input.siswaId) {
      throw new AppError(
        400,
        'SISWA_ID_REQUIRED',
        'Wali kelas wajib memilih siswa saat membuat laporan kendala atas nama siswa.'
      );
    }
    const siswa = await prisma.siswa.findUnique({
      where: { id: input.siswaId },
      include: { pengguna: { select: { nama: true } } },
    });
    if (!siswa || siswa.kelasId !== ctx.waliKelasKelasId) {
      throw new AppError(403, 'FORBIDDEN_CLASS_SCOPE', 'Siswa tidak berada di kelas Anda.');
    }
    targetSiswaId = siswa.id;
    targetKelasId = siswa.kelasId;
    targetSiswaNama = siswa.pengguna.nama;
  } else {
    throw new AppError(403, 'FORBIDDEN', 'Role ini tidak dapat membuat laporan kendala.');
  }

  const txResult = await prisma.$transaction(async (tx) => {
    await ensureEffectiveSchoolDay(tx, wib.dateUtc, now);
    const absensi = await lockOrCreateTodayAbsensi(tx, targetSiswaId, wib.dateUtc);

    if (isFinalAttendanceStatus(absensi.status)) {
      throw new AppError(
        409,
        'ATTENDANCE_ALREADY_FINAL',
        `Tidak perlu melaporkan kendala karena status absensi hari ini sudah ${absensi.status}.`
      );
    }

    const active = await findActiveProcesses(tx, {
      absensiId: absensi.id,
      siswaId: targetSiswaId,
      tanggalUtc: wib.dateUtc,
    });
    assertNoActiveProcess(active);

    const laporan = await tx.laporanKendala.create({
      data: {
        siswaId: targetSiswaId,
        pelaporId: ctx.penggunaId,
        waliKelasId: isWaliReporter ? ctx.waliKelasId : undefined,
        tanggal: wib.dateUtc,
        jenisKendala: input.jenisKendala,
        keterangan: input.keterangan.trim(),
        waktuLapor: now,
        pesanError: input.pesanError?.trim() || null,
        status: StatusKendala.BARU,
      },
    });

    if (
      input.latitude !== undefined &&
      input.longitude !== undefined &&
      input.akurasi !== undefined
    ) {
      await tx.lokasiGPS.create({
        data: {
          laporanKendalaId: laporan.id,
          latitude: input.latitude,
          longitude: input.longitude,
          akurasi: input.akurasi,
          isMocked: false,
          waktuCatat: now,
        },
      });
    }

    if (isWaliReporter) {
      await tx.auditLog.create({
        data: {
          pelakuId: ctx.penggunaId,
          aksi: 'BUAT_LAPORAN_KENDALA_SISWA',
          entitas: 'LaporanKendala',
          idEntitas: laporan.id,
          nilaiBaru: {
            siswaId: targetSiswaId,
            jenisKendala: laporan.jenisKendala,
          },
          alasan: input.keterangan.trim(),
          waktu: now,
        },
      });
      return { laporan, recipientIds: [] as number[] };
    }

    const recipientIds = await notifyKelasVerifiers(tx, {
      kelasId: targetKelasId,
      includeAdmins: false,
      jenis: 'LAPORAN_KENDALA_BARU',
      pesan: `${targetSiswaNama} melaporkan kendala absensi (${input.jenisKendala}).`,
      referensiTipe: 'LAPORAN_KENDALA',
      referensiId: laporan.id,
    });

    return { laporan, recipientIds };
  }, { maxWait: 10_000, timeout: 20_000 });

  invalidateDashboardSekolahCache();

  if (txResult.recipientIds.length > 0) {
    await sendPushNotificationsBestEffort(
      txResult.recipientIds,
      'Laporan Kendala Absensi',
      `${targetSiswaNama} melaporkan kendala (${input.jenisKendala}).`,
      {
        referensiTipe: 'LAPORAN_KENDALA',
        referensiId: txResult.laporan.id,
        url: '/#/wali?tab=kendala',
        tag: `kendala-${txResult.laporan.id}`,
      }
    );
  }

  return {
    id: txResult.laporan.id,
    tanggal: formatDateOnlyUtc(txResult.laporan.tanggal),
    jenisKendala: txResult.laporan.jenisKendala,
    status: txResult.laporan.status,
    waktuLapor: formatTimeWib(txResult.laporan.waktuLapor),
  };
}

export async function listLaporanKendala(
  ctx: AuthUserContext,
  filters: { status?: StatusKendala; tanggal?: string }
) {
  const tanggalUtc = filters.tanggal ? parseDateOnlyUtc(filters.tanggal) : undefined;

  let whereScope = {};
  if (ctx.role === Role.SISWA && ctx.siswaId) {
    whereScope = { siswaId: ctx.siswaId };
  } else if (ctx.role === Role.WALI_KELAS && ctx.waliKelasKelasId) {
    whereScope = { siswa: { kelasId: ctx.waliKelasKelasId } };
  } else {
    throw new AppError(403, 'FORBIDDEN', 'Tidak berwenang melihat laporan kendala.');
  }

  const rows = await prisma.laporanKendala.findMany({
    where: {
      ...whereScope,
      ...(filters.status ? { status: filters.status } : {}),
      ...(tanggalUtc ? { tanggal: tanggalUtc } : {}),
    },
    include: {
      siswa: {
        include: {
          pengguna: { select: { nama: true } },
          kelas: { select: { namaKelas: true } },
        },
      },
      pelapor: { select: { nama: true, role: true } },
      lokasiGps: { select: { latitude: true, longitude: true, akurasi: true } },
    },
    orderBy: [{ status: 'asc' }, { waktuLapor: 'desc' }],
    take: 100,
  });

  return rows.map((row) => ({
    id: row.id,
    siswaId: row.siswaId,
    namaSiswa: row.siswa.pengguna.nama,
    namaKelas: row.siswa.kelas.namaKelas,
    pelapor: row.pelapor.nama,
    tanggal: formatDateOnlyUtc(row.tanggal),
    jenisKendala: row.jenisKendala,
    keterangan: row.keterangan,
    pesanError: row.pesanError,
    status: row.status,
    waktuLapor: formatTimeWib(row.waktuLapor),
    catatanTindakLanjut: row.catatanTindakLanjut,
    waktuTindakLanjut: formatTimeWib(row.waktuTindakLanjut),
    dataTeknisGps: ctx.role === Role.WALI_KELAS ? row.lokasiGps : null,
  }));
}

/**
 * UC-09, FR-15, BR-06, BR-17:
 * Tindak lanjut laporan kendala oleh Wali Kelas (pencatatan pengganti wajib alasan + audit trail, atau tolak).
 */
export async function tindakLanjutiKendala(
  ctx: AuthUserContext,
  laporanId: number,
  input: {
    aksi: 'CATAT_PENGGANTI' | 'TOLAK';
    statusPengganti?: 'HADIR' | 'TELAT' | 'SAKIT' | 'IZIN';
    alasan: string;
  }
) {
  if (ctx.role !== Role.WALI_KELAS || !ctx.waliKelasKelasId || !ctx.waliKelasId) {
    throw new AppError(403, 'FORBIDDEN', 'Hanya wali kelas yang dapat menindaklanjuti kendala.');
  }
  const waliKelasKelasId = ctx.waliKelasKelasId;
  const waliKelasId = ctx.waliKelasId;
  const alasan = input.alasan.trim();
  if (!alasan) {
    throw new AppError(400, 'REASON_REQUIRED', 'Alasan tindak lanjut wajib diisi (BR-17).');
  }

  if (input.aksi === 'CATAT_PENGGANTI' && !input.statusPengganti) {
    throw new AppError(
      400,
      'REPLACEMENT_STATUS_REQUIRED',
      'Pilih status pengganti (HADIR, TELAT, SAKIT, atau IZIN).'
    );
  }

  const now = new Date();

  const txResult = await prisma.$transaction(async (tx) => {
    await tx.$queryRaw`
      SELECT id FROM laporan_kendala WHERE id = ${laporanId} FOR UPDATE
    `;

    const laporan = await tx.laporanKendala.findUnique({
      where: { id: laporanId },
      include: {
        siswa: { include: { pengguna: { select: { id: true, nama: true } } } },
      },
    });

    if (!laporan) {
      throw new AppError(404, 'ISSUE_REPORT_NOT_FOUND', 'Laporan kendala tidak ditemukan.');
    }

    if (laporan.siswa.kelasId !== waliKelasKelasId) {
      throw new AppError(403, 'FORBIDDEN_CLASS_SCOPE', 'Laporan bukan dari kelas Anda.');
    }

    if (laporan.status !== StatusKendala.BARU) {
      throw new AppError(409, 'ALREADY_HANDLED', 'Laporan kendala ini sudah ditindaklanjuti.');
    }

    const absensi = await lockOrCreateTodayAbsensi(tx, laporan.siswaId, laporan.tanggal);
    if (isFinalAttendanceStatus(absensi.status)) {
      throw new AppError(
        409,
        'ATTENDANCE_ALREADY_FINAL',
        `Status absensi siswa sudah final (${absensi.status}) dan tidak dapat ditimpa.`
      );
    }

    const config = await getKonfigurasiSekolahCached();

    if (input.aksi === 'CATAT_PENGGANTI' && input.statusPengganti) {
      const nextStatus = input.statusPengganti as StatusAbsensi;
      const setArrivalTime =
        nextStatus === StatusAbsensi.HADIR || nextStatus === StatusAbsensi.TELAT;

      const updatedLaporan = await tx.laporanKendala.update({
        where: { id: laporan.id },
        data: {
          status: StatusKendala.DITINDAKLANJUTI,
          waliKelasId,
          catatanTindakLanjut: alasan,
          waktuTindakLanjut: now,
        },
      });

      const updatedAbsensi = await tx.absensi.update({
        where: { id: absensi.id },
        data: {
          status: nextStatus,
          jamAbsen: setArrivalTime ? laporan.waktuLapor : null,
          sumberStatus: SumberStatus.DICATAT_WALI_KELAS,
          metode: MetodeAbsensi.PENCATATAN_PENGGANTI,
          alasanPengganti: alasan,
          laporanKendalaId: laporan.id,
        },
      });

      await tx.auditLog.create({
        data: {
          pelakuId: ctx.penggunaId,
          aksi: 'PENCATATAN_PENGGANTI_KENDALA',
          entitas: 'Absensi',
          idEntitas: absensi.id,
          nilaiLama: { status: absensi.status, laporanStatus: laporan.status },
          nilaiBaru: {
            status: updatedAbsensi.status,
            sumberStatus: updatedAbsensi.sumberStatus,
            metode: updatedAbsensi.metode,
            laporanStatus: updatedLaporan.status,
          },
          alasan,
          waktu: now,
        },
      });

      await createNotification(tx, {
        penggunaId: laporan.siswa.pengguna.id,
        jenis: 'KEPUTUSAN_KENDALA',
        pesan: `Laporan kendala Anda ditindaklanjuti wali kelas menjadi ${nextStatus}.`,
        referensiTipe: 'LAPORAN_KENDALA',
        referensiId: laporan.id,
      });

      return {
        id: updatedLaporan.id,
        statusLaporan: updatedLaporan.status,
        statusAbsensi: updatedAbsensi.status,
        siswaPenggunaId: laporan.siswa.pengguna.id,
        notifMsg: `Laporan kendala ditindaklanjuti: ${nextStatus}.`,
      };
    } else {
      const updatedLaporan = await tx.laporanKendala.update({
        where: { id: laporan.id },
        data: {
          status: StatusKendala.DITOLAK,
          waliKelasId,
          catatanTindakLanjut: alasan,
          waktuTindakLanjut: now,
        },
      });

      const updatedAbsensi = await applyAlpaOnRejectIfEligible(tx, {
        absensi,
        siswaId: laporan.siswaId,
        tanggalUtc: laporan.tanggal,
        now,
        batasAlpa: config.batasAlpa,
        excludeKendalaId: laporan.id,
      });

      await tx.auditLog.create({
        data: {
          pelakuId: ctx.penggunaId,
          aksi: 'TOLAK_LAPORAN_KENDALA',
          entitas: 'LaporanKendala',
          idEntitas: laporan.id,
          nilaiLama: { laporanStatus: laporan.status, absensiStatus: absensi.status },
          nilaiBaru: {
            laporanStatus: updatedLaporan.status,
            absensiStatus: updatedAbsensi.status,
          },
          alasan,
          waktu: now,
        },
      });

      await createNotification(tx, {
        penggunaId: laporan.siswa.pengguna.id,
        jenis: 'KEPUTUSAN_KENDALA',
        pesan: `Laporan kendala Anda ditolak: ${alasan}`,
        referensiTipe: 'LAPORAN_KENDALA',
        referensiId: laporan.id,
      });

      return {
        id: updatedLaporan.id,
        statusLaporan: updatedLaporan.status,
        statusAbsensi: updatedAbsensi.status,
        siswaPenggunaId: laporan.siswa.pengguna.id,
        notifMsg: `Laporan kendala ditolak: ${alasan}`,
      };
    }
  }, { maxWait: 10_000, timeout: 20_000 });

  invalidateDashboardSekolahCache();

  await sendPushNotificationsBestEffort(
    [txResult.siswaPenggunaId],
    'Tindak Lanjut Kendala',
    txResult.notifMsg
  );

  return {
    id: txResult.id,
    statusLaporan: txResult.statusLaporan,
    statusAbsensi: txResult.statusAbsensi,
  };
}
