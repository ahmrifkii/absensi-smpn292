import {
  MetodeAbsensi,
  Role,
  StatusAbsensi,
  StatusPengajuan,
  SumberStatus,
} from '@prisma/client';
import { prisma } from '../config/prisma';
import { env } from '../config/env';
import { createPrivateViewUrl, verifyUploadedObject } from '../config/supabase';
import { invalidateDashboardSekolahCache } from './dashboard.service';
import { AuthUserContext } from '../types/express';
import { AppError } from '../utils/errors';
import {
  classifyArrivalStatus,
  formatDateOnlyUtc,
  formatTimeWib,
  getWibParts,
  isAtOrBeforeWibTime,
  parseDateOnlyUtc,
} from '../utils/time';
import {
  applyAlpaOnRejectIfEligible,
  assertNoActiveProcess,
  assertStudentStoragePath,
  ensureEffectiveSchoolDay,
  findActiveProcesses,
  getKonfigurasiSekolah,
  isFinalAttendanceStatus,
  lockAbsensiById,
  lockOrCreateTodayAbsensi,
} from './shared-attendance.service';
import {
  createNotification,
  notifyKelasVerifiers,
  sendPushNotificationsBestEffort,
} from './notification.service';

function getAuthorizedKelasIdsForVerifier(ctx: AuthUserContext): number[] {
  if (ctx.role === Role.WALI_KELAS && ctx.waliKelasKelasId) {
    return [ctx.waliKelasKelasId];
  }
  if (ctx.role === Role.ADMIN) {
    return ctx.adminKelasIds;
  }
  return [];
}

/**
 * UC-12, FR-16, BR-20..BR-25:
 * Pengajuan alternatif foto wajah oleh siswa.
 * Menyimpan PENDING + waktuPengajuan dari server WIB; belum menghitung hadir.
 */
export async function ajukanFotoAlternatif(
  ctx: AuthUserContext,
  input: {
    fotoPath: string;
    alasan: string;
    kunciPermintaan: string;
    latitude?: number;
    longitude?: number;
    akurasi?: number;
  }
) {
  if (!ctx.siswaId || !ctx.siswaKelasId) {
    throw new AppError(403, 'FORBIDDEN', 'Hanya siswa yang dapat mengajukan absensi foto.');
  }
  const siswaId = ctx.siswaId;
  const siswaKelasId = ctx.siswaKelasId;
  assertStudentStoragePath(siswaId, input.fotoPath);
  await verifyUploadedObject(env.supabaseBucketFoto, input.fotoPath, {
    maxBytes: env.maxUploadBytesFoto,
    allowedMime: ['image/jpeg', 'image/png', 'image/webp'],
  });

  const now = new Date();
  const wib = getWibParts(now);

  const result = await prisma.$transaction(async (tx) => {
    const existingIdempotent = await tx.pengajuanFoto.findUnique({
      where: { kunciPermintaan: input.kunciPermintaan },
      include: { absensi: { select: { tanggal: true } } },
    });
    if (existingIdempotent) {
      if (existingIdempotent.siswaId !== siswaId) {
        throw new AppError(409, 'IDEMPOTENCY_CONFLICT', 'Kunci permintaan sudah digunakan.');
      }
      return {
        created: {
          id: existingIdempotent.id,
          tanggal: formatDateOnlyUtc(existingIdempotent.absensi.tanggal),
          status: existingIdempotent.status,
          waktuPengajuan: formatTimeWib(existingIdempotent.waktuPengajuan),
          jamAbsen: null,
          idempotentReplay: true,
        },
        recipientIds: [] as number[],
      };
    }

    await ensureEffectiveSchoolDay(tx, wib.dateUtc, now);
    const config = await getKonfigurasiSekolah(tx);

    // BR-23 & AT-10: diterima sampai 07:00:00 WIB; sesudahnya ke laporan kendala
    if (!isAtOrBeforeWibTime(now, config.batasAlpa)) {
      throw new AppError(
        400,
        'PHOTO_SUBMISSION_CLOSED',
        'Batas waktu pengajuan foto (07:00:00 WIB) telah berakhir. Silakan gunakan menu Laporkan Kendala.'
      );
    }

    const absensi = await lockOrCreateTodayAbsensi(tx, siswaId, wib.dateUtc);
    if (isFinalAttendanceStatus(absensi.status) || absensi.status !== StatusAbsensi.BELUM_ABSEN) {
      throw new AppError(
        409,
        'ATTENDANCE_ALREADY_SET',
        `Tidak dapat mengajukan foto karena status hari ini sudah ${absensi.status}.`
      );
    }

    const active = await findActiveProcesses(tx, {
      absensiId: absensi.id,
      siswaId,
      tanggalUtc: wib.dateUtc,
    });
    assertNoActiveProcess(active);

    const pengajuanFoto = await tx.pengajuanFoto.create({
      data: {
        siswaId,
        absensiId: absensi.id,
        fotoPath: input.fotoPath,
        alasan: input.alasan.trim(),
        waktuPengajuan: now,
        status: StatusPengajuan.PENDING,
        kunciPermintaan: input.kunciPermintaan,
        latitudeOpsional: input.latitude,
        longitudeOpsional: input.longitude,
        akurasiOpsional: input.akurasi,
      },
    });

    const recipientIds = await notifyKelasVerifiers(tx, {
      kelasId: siswaKelasId,
      includeAdmins: true,
      jenis: 'PENGAJUAN_FOTO_BARU',
      pesan: `${ctx.nama} mengajukan absensi foto alternatif untuk ditinjau.`,
      referensiTipe: 'PENGAJUAN_FOTO',
      referensiId: pengajuanFoto.id,
    });

    return {
      created: {
        id: pengajuanFoto.id,
        tanggal: wib.dateStr,
        status: pengajuanFoto.status,
        waktuPengajuan: wib.timeStr,
        jamAbsen: null,
        idempotentReplay: false,
      },
      recipientIds,
    };
  }, { maxWait: 10_000, timeout: 20_000 });

  invalidateDashboardSekolahCache();

  if (result.recipientIds.length > 0) {
    await sendPushNotificationsBestEffort(
      result.recipientIds,
      'Pengajuan Foto (GPS Error)',
      `${ctx.nama} mengajukan absensi alternatif foto.`,
      {
        referensiTipe: 'PENGAJUAN_FOTO',
        referensiId: result.created.id,
        url: '/#/wali?tab=antrean',
        tag: `foto-${result.created.id}`,
      }
    );
  }

  return result.created;
}

export async function listAntreanFoto(
  ctx: AuthUserContext,
  filters: { status?: StatusPengajuan; tanggal?: string }
) {
  const allowedKelasIds = getAuthorizedKelasIdsForVerifier(ctx);
  if (allowedKelasIds.length === 0) {
    return [];
  }

  const tanggalUtc = filters.tanggal ? parseDateOnlyUtc(filters.tanggal) : undefined;

  const items = await prisma.pengajuanFoto.findMany({
    where: {
      siswa: { kelasId: { in: allowedKelasIds } },
      ...(filters.status ? { status: filters.status } : {}),
      ...(tanggalUtc ? { absensi: { tanggal: tanggalUtc } } : {}),
    },
    include: {
      siswa: {
        include: {
          pengguna: { select: { nama: true } },
          kelas: { select: { id: true, namaKelas: true } },
        },
      },
      absensi: { select: { tanggal: true, status: true } },
      pemeriksa: { select: { id: true, nama: true } },
    },
    orderBy: [{ status: 'asc' }, { waktuPengajuan: 'asc' }],
    take: 100,
  });

  return items.map((item) => ({
    id: item.id,
    siswaId: item.siswaId,
    namaSiswa: item.siswa.pengguna.nama,
    kelasId: item.siswa.kelas.id,
    namaKelas: item.siswa.kelas.namaKelas,
    tanggal: formatDateOnlyUtc(item.absensi.tanggal),
    statusAbsensi: item.absensi.status,
    status: item.status,
    alasan: item.alasan,
    waktuPengajuan: formatTimeWib(item.waktuPengajuan),
    waktuKeputusan: formatTimeWib(item.waktuKeputusan),
    catatanKeputusan: item.catatanKeputusan,
    pemeriksa: item.pemeriksa?.nama ?? null,
  }));
}

export async function getDetailPengajuanFoto(ctx: AuthUserContext, pengajuanFotoId: number) {
  const item = await prisma.pengajuanFoto.findUnique({
    where: { id: pengajuanFotoId },
    include: {
      siswa: {
        include: {
          pengguna: { select: { id: true, nama: true } },
          kelas: { select: { id: true, namaKelas: true } },
        },
      },
      absensi: { select: { id: true, tanggal: true, status: true, jamAbsen: true } },
      pemeriksa: { select: { id: true, nama: true } },
    },
  });

  if (!item) {
    throw new AppError(404, 'PHOTO_SUBMISSION_NOT_FOUND', 'Pengajuan foto tidak ditemukan.');
  }

  // BR-25: Hanya siswa pemilik dan pemeriksa berwenang kelas terkait yang dapat melihat bukti foto
  const isOwner = ctx.role === Role.SISWA && ctx.siswaId === item.siswaId;
  const allowedKelasIds = getAuthorizedKelasIdsForVerifier(ctx);
  const isVerifier = allowedKelasIds.includes(item.siswa.kelasId);

  if (!isOwner && !isVerifier) {
    throw new AppError(
      403,
      'FORBIDDEN_CLASS_SCOPE',
      'Anda tidak berwenang mengakses pengajuan foto di luar cakupan kelas Anda.'
    );
  }

  const fotoSignedUrl = await createPrivateViewUrl(env.supabaseBucketFoto, item.fotoPath, 300);

  return {
    id: item.id,
    siswaId: item.siswaId,
    namaSiswa: item.siswa.pengguna.nama,
    kelasId: item.siswa.kelasId,
    namaKelas: item.siswa.kelas.namaKelas,
    tanggal: formatDateOnlyUtc(item.absensi.tanggal),
    statusAbsensi: item.absensi.status,
    status: item.status,
    alasan: item.alasan,
    fotoSignedUrl,
    waktuPengajuan: formatTimeWib(item.waktuPengajuan),
    waktuKeputusan: formatTimeWib(item.waktuKeputusan),
    catatanKeputusan: item.catatanKeputusan,
    pemeriksa: item.pemeriksa?.nama ?? null,
  };
}

/**
 * UC-13, FR-17..FR-20, BR-22..BR-25, AT-04..AT-10:
 * Keputusan Setujui/Tolak dalam transaksi atomik + row lock.
 */
export async function putuskanPengajuanFoto(
  ctx: AuthUserContext,
  pengajuanFotoId: number,
  input: {
    keputusan: 'APPROVED' | 'REJECTED';
    catatanKeputusan?: string;
  }
) {
  const allowedKelasIds = getAuthorizedKelasIdsForVerifier(ctx);
  if (allowedKelasIds.length === 0) {
    throw new AppError(403, 'FORBIDDEN', 'Anda tidak memiliki wewenang verifikasi foto.');
  }

  const catatan = input.catatanKeputusan?.trim() || '';
  if (input.keputusan === 'REJECTED' && !catatan) {
    throw new AppError(
      400,
      'REJECTION_REASON_REQUIRED',
      'Alasan penolakan wajib diisi saat menolak pengajuan foto (BR-22).'
    );
  }

  const now = new Date();

  const txResult = await prisma.$transaction(async (tx) => {
    // Kunci baris PengajuanFoto agar keputusan paralel (AT-07) hanya memenangkan transaksi pertama
    await tx.$queryRaw`
      SELECT id FROM pengajuan_foto WHERE id = ${pengajuanFotoId} FOR UPDATE
    `;

    const pengajuanFoto = await tx.pengajuanFoto.findUnique({
      where: { id: pengajuanFotoId },
      include: {
        siswa: {
          include: {
            pengguna: { select: { id: true, nama: true } },
            kelas: { select: { id: true, namaKelas: true } },
          },
        },
      },
    });

    if (!pengajuanFoto) {
      throw new AppError(404, 'PHOTO_SUBMISSION_NOT_FOUND', 'Pengajuan foto tidak ditemukan.');
    }

    if (!allowedKelasIds.includes(pengajuanFoto.siswa.kelasId)) {
      throw new AppError(
        403,
        'FORBIDDEN_CLASS_SCOPE',
        'Pengajuan ini berasal dari kelas di luar penugasan Anda (BR-13).'
      );
    }

    if (pengajuanFoto.status !== StatusPengajuan.PENDING) {
      throw new AppError(
        409,
        'ALREADY_DECIDED',
        `Pengajuan foto ini sudah diputuskan sebelumnya (${pengajuanFoto.status}).`
      );
    }

    const absensi = await lockAbsensiById(tx, pengajuanFoto.absensiId);
    if (isFinalAttendanceStatus(absensi.status)) {
      throw new AppError(
        409,
        'ATTENDANCE_ALREADY_FINAL',
        `Status absensi siswa sudah final (${absensi.status}) dan tidak dapat ditimpa.`
      );
    }

    const config = await getKonfigurasiSekolah(tx);

    if (input.keputusan === 'APPROVED') {
      // BR-24 & AT-09: Jam & status hadir berasal dari waktuPengajuan diterima server WIB!
      const arrival = classifyArrivalStatus(
        pengajuanFoto.waktuPengajuan,
        config.batasHadir,
        config.batasAlpa
      );
      if (arrival === 'LEWAT_BATAS') {
        throw new AppError(
          400,
          'INVALID_SUBMISSION_TIME',
          'Waktu pengajuan foto melewati batas kedatangan.'
        );
      }

      const nextStatus =
        arrival === 'HADIR' ? StatusAbsensi.HADIR : StatusAbsensi.TELAT;

      const updatedFoto = await tx.pengajuanFoto.update({
        where: { id: pengajuanFoto.id },
        data: {
          status: StatusPengajuan.APPROVED,
          pemeriksaId: ctx.penggunaId,
          waktuKeputusan: now,
          catatanKeputusan: catatan || 'Disetujui pemeriksa',
        },
      });

      const updatedAbsensi = await tx.absensi.update({
        where: { id: absensi.id },
        data: {
          status: nextStatus,
          jamAbsen: pengajuanFoto.waktuPengajuan,
          sumberStatus: SumberStatus.FOTO_DISETUJUI,
          metode: MetodeAbsensi.FOTO_ALTERNATIF,
          lokasiValid: false,
        },
      });

      await tx.auditLog.create({
        data: {
          pelakuId: ctx.penggunaId,
          aksi: 'APPROVE_PENGAJUAN_FOTO',
          entitas: 'PengajuanFoto',
          idEntitas: pengajuanFoto.id,
          nilaiLama: {
            pengajuanStatus: pengajuanFoto.status,
            absensiStatus: absensi.status,
          },
          nilaiBaru: {
            pengajuanStatus: updatedFoto.status,
            absensiStatus: updatedAbsensi.status,
            jamAbsen: formatTimeWib(updatedAbsensi.jamAbsen),
          },
          alasan: catatan || 'Disetujui pemeriksa',
          waktu: now,
        },
      });

      await createNotification(tx, {
        penggunaId: pengajuanFoto.siswa.pengguna.id,
        jenis: 'KEPUTUSAN_FOTO',
        pesan: `Pengajuan absensi foto Anda disetujui (${nextStatus}).`,
        referensiTipe: 'PENGAJUAN_FOTO',
        referensiId: pengajuanFoto.id,
      });

      return {
        id: updatedFoto.id,
        status: updatedFoto.status,
        absensiStatus: updatedAbsensi.status,
        jamAbsen: formatTimeWib(updatedAbsensi.jamAbsen),
        waktuKeputusan: formatTimeWib(updatedFoto.waktuKeputusan),
        siswaPenggunaId: pengajuanFoto.siswa.pengguna.id,
        notifMsg: `Pengajuan absensi foto disetujui (${nextStatus}).`,
      };
    } else {
      const updatedFoto = await tx.pengajuanFoto.update({
        where: { id: pengajuanFoto.id },
        data: {
          status: StatusPengajuan.REJECTED,
          pemeriksaId: ctx.penggunaId,
          waktuKeputusan: now,
          catatanKeputusan: catatan,
        },
      });

      const updatedAbsensi = await applyAlpaOnRejectIfEligible(tx, {
        absensi,
        siswaId: pengajuanFoto.siswaId,
        tanggalUtc: absensi.tanggal,
        now,
        batasAlpa: config.batasAlpa,
        excludeFotoId: pengajuanFoto.id,
      });

      await tx.auditLog.create({
        data: {
          pelakuId: ctx.penggunaId,
          aksi: 'REJECT_PENGAJUAN_FOTO',
          entitas: 'PengajuanFoto',
          idEntitas: pengajuanFoto.id,
          nilaiLama: {
            pengajuanStatus: pengajuanFoto.status,
            absensiStatus: absensi.status,
          },
          nilaiBaru: {
            pengajuanStatus: updatedFoto.status,
            absensiStatus: updatedAbsensi.status,
          },
          alasan: catatan,
          waktu: now,
        },
      });

      await createNotification(tx, {
        penggunaId: pengajuanFoto.siswa.pengguna.id,
        jenis: 'KEPUTUSAN_FOTO',
        pesan: `Pengajuan absensi foto ditolak: ${catatan}`,
        referensiTipe: 'PENGAJUAN_FOTO',
        referensiId: pengajuanFoto.id,
      });

      return {
        id: updatedFoto.id,
        status: updatedFoto.status,
        absensiStatus: updatedAbsensi.status,
        jamAbsen: null,
        waktuKeputusan: formatTimeWib(updatedFoto.waktuKeputusan),
        siswaPenggunaId: pengajuanFoto.siswa.pengguna.id,
        notifMsg: `Pengajuan absensi foto ditolak: ${catatan}`,
      };
    }
  }, { maxWait: 10_000, timeout: 20_000 });

  invalidateDashboardSekolahCache();

  await sendPushNotificationsBestEffort(
    [txResult.siswaPenggunaId],
    'Keputusan Pengajuan Foto',
    txResult.notifMsg
  );

  return {
    id: txResult.id,
    status: txResult.status,
    absensiStatus: txResult.absensiStatus,
    jamAbsen: txResult.jamAbsen,
    waktuKeputusan: txResult.waktuKeputusan,
  };
}
