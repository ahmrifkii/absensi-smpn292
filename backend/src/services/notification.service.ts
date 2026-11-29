import { Prisma, Role } from '@prisma/client';
import { prisma } from '../config/prisma';
import { env } from '../config/env';

type DbClient = Prisma.TransactionClient | typeof prisma;

export interface CreateNotificationInput {
  penggunaId: number;
  jenis: string;
  pesan: string;
  referensiTipe?: string;
  referensiId?: number;
}

export async function createNotification(db: DbClient, input: CreateNotificationInput) {
  return db.notifikasi.create({
    data: {
      penggunaId: input.penggunaId,
      jenis: input.jenis,
      pesan: input.pesan,
      referensiTipe: input.referensiTipe,
      referensiId: input.referensiId,
    },
  });
}

export async function notifyKelasVerifiers(
  db: DbClient,
  params: {
    kelasId: number;
    includeAdmins: boolean;
    jenis: string;
    pesan: string;
    referensiTipe: string;
    referensiId: number;
  }
): Promise<number[]> {
  const recipientIds = new Set<number>();

  const kelas = await db.kelas.findUnique({
    where: { id: params.kelasId },
    include: { waliKelas: { select: { penggunaId: true } } },
  });

  if (kelas?.waliKelas?.penggunaId) {
    recipientIds.add(kelas.waliKelas.penggunaId);
  }

  if (params.includeAdmins) {
    const admins = await db.adminPenugasanKelas.findMany({
      where: {
        kelasId: params.kelasId,
        admin: { role: Role.ADMIN, isActive: true },
      },
      select: { adminPenggunaId: true },
    });
    for (const row of admins) {
      recipientIds.add(row.adminPenggunaId);
    }
  }

  const ids = [...recipientIds];
  if (ids.length > 0) {
    await db.notifikasi.createMany({
      data: ids.map((penggunaId) => ({
        penggunaId,
        jenis: params.jenis,
        pesan: params.pesan,
        referensiTipe: params.referensiTipe,
        referensiId: params.referensiId,
      })),
    });
  }

  return ids;
}

/**
 * Opsional FCM Push Notification (Spark Plan Rp 0).
 * Aman dipanggil meskipun FCM_SERVER_KEY belum dikonfigurasi.
 */
export async function sendPushNotificationsBestEffort(
  penggunaIds: number[],
  title: string,
  body: string
): Promise<void> {
  if (!env.fcmServerKey || penggunaIds.length === 0) {
    return;
  }

  try {
    const users = await prisma.pengguna.findMany({
      where: { id: { in: penggunaIds }, fcmToken: { not: null } },
      select: { fcmToken: true },
    });
    const tokens = users.map((u) => u.fcmToken).filter((t): t is string => Boolean(t));
    if (tokens.length === 0) return;

    await Promise.allSettled(
      tokens.map((token) =>
        fetch('https://fcm.googleapis.com/fcm/send', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `key=${env.fcmServerKey}`,
          },
          body: JSON.stringify({
            to: token,
            notification: { title, body },
          }),
          signal: AbortSignal.timeout(3000),
        })
      )
    );
  } catch {
    // Abaikan kegagalan push agar transaksi utama tidak terganggu
  }
}

export async function listUserNotifications(penggunaId: number) {
  return prisma.notifikasi.findMany({
    where: { penggunaId },
    orderBy: { waktu: 'desc' },
    take: 50,
  });
}

export async function markNotificationRead(penggunaId: number, notifikasiId: number) {
  return prisma.notifikasi.updateMany({
    where: { id: notifikasiId, penggunaId },
    data: { dibaca: true },
  });
}
