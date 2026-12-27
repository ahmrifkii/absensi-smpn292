import {
  JenisBukti,
  JenisPengajuan,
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

export async function ajukanSakitIzin(
  ctx: AuthUserContext,
  input: {
    jenis: JenisPengajuan;
    alasan: string;
    tanggalMulai?: string;
    tanggalSelesai?: string;
    lampiran: Array<{
      jenisBukti: JenisBukti;
      namaFile: string;
      path: string;
    }>;
  }
) {
  if (!ctx.siswaId || !ctx.siswaKelasId) {
    throw new AppError(403, 'FORBIDDEN', 'Hanya siswa yang dapat mengajukan sakit/izin.');
  }
  const siswaId = ctx.siswaId;
  const siswaKelasId = ctx.siswaKelasId;

  if (!input.lampiran || input.lampiran.length === 0) {
    throw new AppError(400, 'ATTACHMENT_REQUIRED', 'Lampiran bukti wajib diunggah.');
  }

  // Validasi jenis bukti sesuai kategori Sakit/Izin
  const allowedSakitBukti = new Set<JenisBukti>([
    JenisBukti.SURAT_DOKTER,
    JenisBukti.SURAT_RAWAT_INAP,
  ]);
  const allowedIzinBukti = new Set<JenisBukti>([
    JenisBukti.SURAT_ORTU_WALI,
    JenisBukti.PEMBERITAHUAN_TERTULIS,
  ]);

  let requiresPeriod = false;
  for (const file of input.lampiran) {
    if (input.jenis === JenisPengajuan.SAKIT) {
      if (!allowedSakitBukti.has(file.jenisBukti)) {
        throw new AppError(
          400,
          'INVALID_ATTACHMENT_TYPE',
          'Pengajuan Sakit hanya menerima lampiran Surat Dokter atau Surat Rawat Inap.'
        );
      }
      requiresPeriod = true;
    } else if (input.jenis === JenisPengajuan.IZIN) {
      if (!allowedIzinBukti.has(file.jenisBukti)) {
        throw new AppError(
          400,
          'INVALID_ATTACHMENT_TYPE',
          'Pengajuan Izin hanya menerima lampiran Surat Orang Tua/Wali atau Pemberitahuan Tertulis.'
        );
      }
      if (file.jenisBukti === JenisBukti.SURAT_ORTU_WALI) {
        requiresPeriod = true;
      }
    }
    assertStudentStoragePath(siswaId, file.path);
  }

  let parsedMulai: Date | null = null;
  let parsedSelesai: Date | null = null;
  if (input.tanggalMulai || input.tanggalSelesai) {
    if (!input.tanggalMulai || !input.tanggalSelesai) {
      throw new AppError(
        400,
        'INVALID_PERIOD',
        'Tanggal mulai dan tanggal selesai periode surat wajib diisi bersama.'
      );
    }
    parsedMulai = parseDateOnlyUtc(input.tanggalMulai);
    parsedSelesai = parseDateOnlyUtc(input.tanggalSelesai);
    if (parsedSelesai.getTime() < parsedMulai.getTime()) {
      throw new AppError(
        400,
        'INVALID_PERIOD',
        'Tanggal selesai tidak boleh lebih awal dari tanggal mulai.'
      );
    }
    const diffDays = Math.round((parsedSelesai.getTime() - parsedMulai.getTime()) / 86_400_000) + 1;
    if (diffDays > 30) {
      throw new AppError(
        400,
        'PERIOD_TOO_LONG',
        'Rentang periode surat maksimal 30 hari.'
      );
    }
  } else if (requiresPeriod) {
    throw new AppError(
      400,
      'PERIOD_REQUIRED',
      'Periode aktif surat (tanggal mulai dan selesai) wajib dipilih.'
    );
  }
  // AUDIT FIX: pastikan berkas benar-benar ada di storage, ukuran & tipenya sesuai batas
  await Promise.all(
    input.lampiran.map((file) =>
      verifyUploadedObject(env.supabaseBucketLampiran, file.path, {
        maxBytes: env.maxUploadBytesLampiran,
        allowedMime: ['image/jpeg', 'image/png', 'image/webp', 'application/pdf'],
      })
    )
  );

  const now = new Date();
  const wib = getWibParts(now);

  const result = await prisma.$transaction(async (tx) => {
    await ensureEffectiveSchoolDay(tx, wib.dateUtc, now);
    const config = await getKonfigurasiSekolah(tx);

    // BR-15: Pengajuan sakit/izin hanya untuk hari yang sama sampai 07:30:00 WIB
    if (!isAtOrBeforeWibTime(now, config.batasPengajuan)) {
      throw new AppError(
        400,
        'SUBMISSION_TIME_EXCEEDED',
        'Pengajuan sakit/izin melewati batas waktu pukul 07:30:00 WIB.'
      );
    }

    const absensi = await lockOrCreateTodayAbsensi(tx, siswaId, wib.dateUtc);

    // BR-15: hanya saat BELUM_ABSEN atau ALPA
    if (
      absensi.status !== StatusAbsensi.BELUM_ABSEN &&
      absensi.status !== StatusAbsensi.ALPA
    ) {
      throw new AppError(
        409,
        'ATTENDANCE_ALREADY_FINAL',
        `Pengajuan ditolak karena status hari ini sudah tercatat sebagai ${absensi.status}.`
      );
    }

    const active = await findActiveProcesses(tx, {
      absensiId: absensi.id,
      siswaId,
      tanggalUtc: wib.dateUtc,
    });
    assertNoActiveProcess(active);

    const pengajuan = await tx.pengajuan.create({
      data: {
        siswaId,
        absensiId: absensi.id,
        jenis: input.jenis,
        tanggal: wib.dateUtc,
        tanggalMulai: parsedMulai,
        tanggalSelesai: parsedSelesai,
        alasan: input.alasan.trim(),
        status: StatusPengajuan.PENDING,
        waktuPengajuan: now,
        lampiran: {
          create: input.lampiran.map((item) => ({
            jenisBukti: item.jenisBukti,
            namaFile: item.namaFile,
            path: item.path,
          })),
        },
      },
      include: { lampiran: true },
    });

    const periodLabel =
      parsedMulai && parsedSelesai
        ? ` (${formatDateOnlyUtc(parsedMulai)} s.d. ${formatDateOnlyUtc(parsedSelesai)})`
        : '';

    const recipientIds = await notifyKelasVerifiers(tx, {
      kelasId: siswaKelasId,
      includeAdmins: false, // Hanya Wali Kelas (UC-08)
      jenis: `PENGAJUAN_${input.jenis}_BARU`,
      pesan: `${ctx.nama} mengajukan ${input.jenis}${periodLabel}.`,
      referensiTipe: 'PENGAJUAN',
      referensiId: pengajuan.id,
    });

    return { pengajuan, recipientIds, periodLabel };
  }, { maxWait: 10_000, timeout: 20_000 });

  invalidateDashboardSekolahCache();

  if (result.recipientIds.length > 0) {
    await sendPushNotificationsBestEffort(
      result.recipientIds,
      `Pengajuan ${input.jenis} Baru`,
      `${ctx.nama} mengirim pengajuan ${input.jenis}${result.periodLabel}.`,
      {
        referensiTipe: 'PENGAJUAN',
        referensiId: result.pengajuan.id,
        url: '/#/wali?tab=izin',
        tag: `pengajuan-${result.pengajuan.id}`,
      }
    );
  }

  return {
    id: result.pengajuan.id,
    jenis: result.pengajuan.jenis,
    tanggal: formatDateOnlyUtc(result.pengajuan.tanggal),
    tanggalMulai: result.pengajuan.tanggalMulai
      ? formatDateOnlyUtc(result.pengajuan.tanggalMulai)
      : null,
    tanggalSelesai: result.pengajuan.tanggalSelesai
      ? formatDateOnlyUtc(result.pengajuan.tanggalSelesai)
      : null,
    status: result.pengajuan.status,
    waktuPengajuan: formatTimeWib(result.pengajuan.waktuPengajuan),
    lampiranCount: result.pengajuan.lampiran.length,
  };
}

export async function listPengajuanSakitIzin(
  ctx: AuthUserContext,
  filters: { status?: StatusPengajuan; tanggal?: string }
) {
  const tanggalUtc = filters.tanggal ? parseDateOnlyUtc(filters.tanggal) : undefined;

  let whereScope = {};
  if (ctx.role === Role.SISWA && ctx.siswaId) {
    whereScope = { siswaId: ctx.siswaId };
  } else if (ctx.role === Role.WALI_KELAS && ctx.waliKelasKelasId) {
    whereScope = { siswa: { kelasId: ctx.waliKelasKelasId } };
  } else {
    throw new AppError(403, 'FORBIDDEN', 'Tidak berwenang melihat daftar pengajuan.');
  }

  const rows = await prisma.pengajuan.findMany({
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
      lampiran: { select: { id: true, jenisBukti: true, namaFile: true } },
    },
    orderBy: [{ status: 'asc' }, { waktuPengajuan: 'desc' }],
    take: 100,
  });

  return rows.map((row) => ({
    id: row.id,
    siswaId: row.siswaId,
    namaSiswa: row.siswa.pengguna.nama,
    namaKelas: row.siswa.kelas.namaKelas,
    jenis: row.jenis,
    tanggal: formatDateOnlyUtc(row.tanggal),
    tanggalMulai: row.tanggalMulai ? formatDateOnlyUtc(row.tanggalMulai) : null,
    tanggalSelesai: row.tanggalSelesai ? formatDateOnlyUtc(row.tanggalSelesai) : null,
    alasan: row.alasan,
    status: row.status,
    waktuPengajuan: formatTimeWib(row.waktuPengajuan),
    waktuKeputusan: formatTimeWib(row.waktuKeputusan),
    catatanKeputusan: row.catatanKeputusan,
    lampiran: row.lampiran,
  }));
}

export async function getDetailPengajuanSakitIzin(ctx: AuthUserContext, pengajuanId: number) {
  const row = await prisma.pengajuan.findUnique({
    where: { id: pengajuanId },
    include: {
      siswa: {
        include: {
          pengguna: { select: { nama: true } },
          kelas: { select: { id: true, namaKelas: true } },
        },
      },
      lampiran: true,
      pemeriksa: { select: { nama: true } },
    },
  });

  if (!row) {
    throw new AppError(404, 'SUBMISSION_NOT_FOUND', 'Pengajuan tidak ditemukan.');
  }

  const isOwner = ctx.role === Role.SISWA && ctx.siswaId === row.siswaId;
  const isWaliKelas =
    ctx.role === Role.WALI_KELAS && ctx.waliKelasKelasId === row.siswa.kelasId;
  if (!isOwner && !isWaliKelas) {
    throw new AppError(403, 'FORBIDDEN_CLASS_SCOPE', 'Akses kelas ditolak (BR-13).');
  }

  const lampiranWithUrl = await Promise.all(
    row.lampiran.map(async (item) => ({
      id: item.id,
      jenisBukti: item.jenisBukti,
      namaFile: item.namaFile,
      signedUrl: await createPrivateViewUrl(env.supabaseBucketLampiran, item.path, 300),
    }))
  );

  return {
    id: row.id,
    siswaId: row.siswaId,
    namaSiswa: row.siswa.pengguna.nama,
    namaKelas: row.siswa.kelas.namaKelas,
    jenis: row.jenis,
    tanggal: formatDateOnlyUtc(row.tanggal),
    tanggalMulai: row.tanggalMulai ? formatDateOnlyUtc(row.tanggalMulai) : null,
    tanggalSelesai: row.tanggalSelesai ? formatDateOnlyUtc(row.tanggalSelesai) : null,
    alasan: row.alasan,
    status: row.status,
    waktuPengajuan: formatTimeWib(row.waktuPengajuan),
    waktuKeputusan: formatTimeWib(row.waktuKeputusan),
    catatanKeputusan: row.catatanKeputusan,
    pemeriksa: row.pemeriksa?.nama ?? null,
    lampiran: lampiranWithUrl,
  };
}

/**
 * UC-08, FR-08, BR-09, BR-16:
 * Verifikasi pengajuan sakit/izin oleh Wali Kelas.
 */
export async function putuskanPengajuanSakitIzin(
  ctx: AuthUserContext,
  pengajuanId: number,
  input: {
    keputusan: 'APPROVED' | 'REJECTED';
    catatanKeputusan?: string;
  }
) {
  if (ctx.role !== Role.WALI_KELAS || !ctx.waliKelasKelasId) {
    throw new AppError(403, 'FORBIDDEN', 'Hanya wali kelas yang dapat memverifikasi sakit/izin.');
  }
  const waliKelasKelasId = ctx.waliKelasKelasId;
  const catatan = input.catatanKeputusan?.trim() || '';
  if (input.keputusan === 'REJECTED' && !catatan) {
    throw new AppError(400, 'REJECTION_REASON_REQUIRED', 'Catatan penolakan wajib diisi.');
  }

  const now = new Date();

  const txResult = await prisma.$transaction(async (tx) => {
    await tx.$queryRaw`
      SELECT id FROM pengajuan WHERE id = ${pengajuanId} FOR UPDATE
    `;

    const pengajuan = await tx.pengajuan.findUnique({
      where: { id: pengajuanId },
      include: {
        siswa: { include: { pengguna: { select: { id: true, nama: true } } } },
      },
    });

    if (!pengajuan) {
      throw new AppError(404, 'SUBMISSION_NOT_FOUND', 'Pengajuan tidak ditemukan.');
    }

    if (pengajuan.siswa.kelasId !== waliKelasKelasId) {
      throw new AppError(403, 'FORBIDDEN_CLASS_SCOPE', 'Pengajuan bukan milik kelas Anda.');
    }

    if (pengajuan.status !== StatusPengajuan.PENDING) {
      throw new AppError(409, 'ALREADY_DECIDED', 'Pengajuan sudah diputuskan sebelumnya.');
    }

    const absensi = await lockAbsensiById(tx, pengajuan.absensiId);
    if (isFinalAttendanceStatus(absensi.status)) {
      throw new AppError(
        409,
        'ATTENDANCE_ALREADY_FINAL',
        `Status absensi sudah final (${absensi.status}) dan tidak dapat ditimpa.`
      );
    }

    const config = await getKonfigurasiSekolah(tx);

    if (input.keputusan === 'APPROVED') {
      const targetStatus =
        pengajuan.jenis === JenisPengajuan.SAKIT ? StatusAbsensi.SAKIT : StatusAbsensi.IZIN;

      const updatedPengajuan = await tx.pengajuan.update({
        where: { id: pengajuan.id },
        data: {
          status: StatusPengajuan.APPROVED,
          pemeriksaId: ctx.penggunaId,
          waktuKeputusan: now,
          catatanKeputusan: catatan || 'Disetujui wali kelas',
        },
      });

      const updatedAbsensi = await tx.absensi.update({
        where: { id: absensi.id },
        data: {
          status: targetStatus,
          sumberStatus: SumberStatus.PENGAJUAN_DISETUJUI,
        },
      });

      // Bila pengajuan memiliki rentang periode multi-hari, sinkronkan hari efektif sekolah (Senin-Jumat, non-libur)
      if (pengajuan.tanggalMulai && pengajuan.tanggalSelesai) {
        const startMs = pengajuan.tanggalMulai.getTime();
        const endMs = pengajuan.tanggalSelesai.getTime();
        const dayMs = 86_400_000;
        if (endMs >= startMs) {
          const liburRows = await tx.hariLibur.findMany({
            where: {
              tanggal: {
                gte: pengajuan.tanggalMulai,
                lte: pengajuan.tanggalSelesai,
              },
            },
            select: { tanggal: true },
          });
          const liburSet = new Set(liburRows.map((h) => formatDateOnlyUtc(h.tanggal)));
          const siswaRecord = await tx.siswa.findUnique({
            where: { id: pengajuan.siswaId },
            select: { kelasId: true },
          });

          for (let ms = startMs; ms <= endMs; ms += dayMs) {
            const dt = new Date(ms);
            const dayOfWeek = dt.getUTCDay(); // 0=Minggu, 6=Sabtu
            if (dayOfWeek === 0 || dayOfWeek === 6) continue;
            const dateStr = formatDateOnlyUtc(dt);
            if (liburSet.has(dateStr)) continue;
            if (ms === absensi.tanggal.getTime()) continue;

            const existingDay = await tx.absensi.findUnique({
              where: {
                siswaId_tanggal: {
                  siswaId: pengajuan.siswaId,
                  tanggal: dt,
                },
              },
            });
            if (!existingDay) {
              await tx.absensi.create({
                data: {
                  siswaId: pengajuan.siswaId,
                  kelasId: siswaRecord?.kelasId ?? null,
                  tanggal: dt,
                  status: targetStatus,
                  sumberStatus: SumberStatus.PENGAJUAN_DISETUJUI,
                },
              });
            } else if (!isFinalAttendanceStatus(existingDay.status)) {
              await tx.absensi.update({
                where: { id: existingDay.id },
                data: {
                  status: targetStatus,
                  sumberStatus: SumberStatus.PENGAJUAN_DISETUJUI,
                },
              });
            }
          }
        }
      }

      await tx.auditLog.create({
        data: {
          pelakuId: ctx.penggunaId,
          aksi: 'APPROVE_PENGAJUAN',
          entitas: 'Pengajuan',
          idEntitas: pengajuan.id,
          nilaiLama: { pengajuanStatus: pengajuan.status, absensiStatus: absensi.status },
          nilaiBaru: { pengajuanStatus: updatedPengajuan.status, absensiStatus: updatedAbsensi.status },
          alasan: catatan || 'Disetujui wali kelas',
          waktu: now,
        },
      });

      await createNotification(tx, {
        penggunaId: pengajuan.siswa.pengguna.id,
        jenis: 'KEPUTUSAN_PENGAJUAN',
        pesan: `Pengajuan ${pengajuan.jenis} Anda telah disetujui wali kelas.`,
        referensiTipe: 'PENGAJUAN',
        referensiId: pengajuan.id,
      });

      return {
        id: updatedPengajuan.id,
        status: updatedPengajuan.status,
        absensiStatus: updatedAbsensi.status,
        siswaPenggunaId: pengajuan.siswa.pengguna.id,
        notifMsg: `Pengajuan ${pengajuan.jenis} Anda disetujui.`,
      };
    } else {
      const updatedPengajuan = await tx.pengajuan.update({
        where: { id: pengajuan.id },
        data: {
          status: StatusPengajuan.REJECTED,
          pemeriksaId: ctx.penggunaId,
          waktuKeputusan: now,
          catatanKeputusan: catatan,
        },
      });

      const updatedAbsensi = await applyAlpaOnRejectIfEligible(tx, {
        absensi,
        siswaId: pengajuan.siswaId,
        tanggalUtc: absensi.tanggal,
        now,
        batasAlpa: config.batasAlpa,
        excludePengajuanId: pengajuan.id,
      });

      await tx.auditLog.create({
        data: {
          pelakuId: ctx.penggunaId,
          aksi: 'REJECT_PENGAJUAN',
          entitas: 'Pengajuan',
          idEntitas: pengajuan.id,
          nilaiLama: { pengajuanStatus: pengajuan.status, absensiStatus: absensi.status },
          nilaiBaru: { pengajuanStatus: updatedPengajuan.status, absensiStatus: updatedAbsensi.status },
          alasan: catatan,
          waktu: now,
        },
      });

      await createNotification(tx, {
        penggunaId: pengajuan.siswa.pengguna.id,
        jenis: 'KEPUTUSAN_PENGAJUAN',
        pesan: `Pengajuan ${pengajuan.jenis} ditolak: ${catatan}`,
        referensiTipe: 'PENGAJUAN',
        referensiId: pengajuan.id,
      });

      return {
        id: updatedPengajuan.id,
        status: updatedPengajuan.status,
        absensiStatus: updatedAbsensi.status,
        siswaPenggunaId: pengajuan.siswa.pengguna.id,
        notifMsg: `Pengajuan ${pengajuan.jenis} ditolak: ${catatan}`,
      };
    }
  }, { maxWait: 10_000, timeout: 20_000 });

  invalidateDashboardSekolahCache();

  await sendPushNotificationsBestEffort(
    [txResult.siswaPenggunaId],
    'Keputusan Pengajuan',
    txResult.notifMsg
  );

  return {
    id: txResult.id,
    status: txResult.status,
    absensiStatus: txResult.absensiStatus,
  };
}
