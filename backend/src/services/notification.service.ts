import { Prisma, Role } from '@prisma/client';
import { prisma } from '../config/prisma';
import { env } from '../config/env';
import { AppError } from '../utils/errors';

type DbClient = Prisma.TransactionClient | typeof prisma;

type WebPushModule = typeof import('web-push');
let webPushPromise: Promise<WebPushModule | null> | null = null;
let vapidConfigured = false;

async function getConfiguredWebPush(): Promise<WebPushModule | null> {
  if (!env.vapidPublicKey || !env.vapidPrivateKey) {
    return null;
  }
  if (!webPushPromise) {
    // Hindari TypeScript CommonJS mengubah dynamic import() menjadi require() (web-push versi terbaru berformat ESM).
    const nativeImport = new Function('specifier', 'return import(specifier)') as (
      specifier: string
    ) => Promise<WebPushModule & { default?: WebPushModule }>;
    webPushPromise = nativeImport('web-push')
      .then((mod) => (mod.default ? mod.default : mod))
      .catch(() => null);
  }
  const wp = await webPushPromise;
  if (!wp) return null;
  if (!vapidConfigured) {
    try {
      wp.setVapidDetails(env.vapidSubject, env.vapidPublicKey, env.vapidPrivateKey);
      vapidConfigured = true;
    } catch {
      return null;
    }
  }
  return wp;
}

export interface CreateNotificationInput {
  penggunaId: number;
  jenis: string;
  pesan: string;
  referensiTipe?: string;
  referensiId?: number;
}

export interface PushNotificationMeta {
  referensiTipe?: string;
  referensiId?: number;
  url?: string;
  tag?: string;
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

export async function saveWebPushSubscription(
  penggunaId: number,
  input: {
    endpoint: string;
    keys: { p256dh: string; auth: string };
    userAgent?: string;
  }
) {
  return prisma.webPushSubscription.upsert({
    where: { endpoint: input.endpoint },
    create: {
      penggunaId,
      endpoint: input.endpoint,
      p256dh: input.keys.p256dh,
      auth: input.keys.auth,
      userAgent: input.userAgent?.slice(0, 250) || null,
    },
    update: {
      penggunaId,
      p256dh: input.keys.p256dh,
      auth: input.keys.auth,
      userAgent: input.userAgent?.slice(0, 250) || null,
    },
    select: { id: true, endpoint: true },
  });
}

export async function removeWebPushSubscription(penggunaId: number, endpoint: string) {
  return prisma.webPushSubscription.deleteMany({
    where: { penggunaId, endpoint },
  });
}

export async function getUserWebPushStatus(penggunaId: number) {
  const subscribedCount = await prisma.webPushSubscription.count({
    where: { penggunaId },
  });
  return {
    subscribedCount,
    vapidReady: Boolean(env.vapidPublicKey && env.vapidPrivateKey),
  };
}

export async function sendTestWebPush(penggunaId: number): Promise<{
  sent: number;
  failed: number;
  totalSubscriptions: number;
}> {
  const webpush = await getConfiguredWebPush();
  if (!webpush) {
    throw new AppError(
      503,
      'PUSH_NOT_CONFIGURED',
      'Layanan push notifikasi server belum aktif.'
    );
  }

  const subs = await prisma.webPushSubscription.findMany({
    where: { penggunaId },
  });
  if (subs.length === 0) {
    return { sent: 0, failed: 0, totalSubscriptions: 0 };
  }

  const payload = JSON.stringify({
    title: 'MyAbsensi 292 • Notifikasi HP Aktif',
    body: 'Push notifikasi berhasil terhubung. Laporan izin, sakit, foto GPS error, & kendala siswa akan langsung masuk ke HP Anda.',
    url: '/#/wali?tab=antrean',
    tag: `myabsensi-test-${Date.now()}`,
    timestamp: Date.now(),
    referensiTipe: null,
    referensiId: null,
  });

  let sent = 0;
  let failed = 0;

  await Promise.allSettled(
    subs.map(async (sub) => {
      try {
        await webpush.sendNotification(
          {
            endpoint: sub.endpoint,
            keys: {
              p256dh: sub.p256dh,
              auth: sub.auth,
            },
          },
          payload,
          { TTL: 300, urgency: 'high' }
        );
        sent += 1;
      } catch (err: unknown) {
        failed += 1;
        const statusCode =
          typeof err === 'object' && err !== null && 'statusCode' in err
            ? Number((err as { statusCode?: unknown }).statusCode)
            : 0;
        if (statusCode === 404 || statusCode === 410) {
          await prisma.webPushSubscription.deleteMany({
            where: { id: sub.id },
          });
        }
      }
    })
  );

  return { sent, failed, totalSubscriptions: subs.length };
}

/**
 * Push Notification best-effort melalui Web Push (VAPID, Rp 0) dan opsional FCM.
 * Aman dipanggil meskipun salah satu kredensial belum dikonfigurasi.
 */
export async function sendPushNotificationsBestEffort(
  penggunaIds: number[],
  title: string,
  body: string,
  meta?: PushNotificationMeta
): Promise<void> {
  if (penggunaIds.length === 0) {
    return;
  }

  // 1. Web Push (PWA / Browser HP Wali Kelas)
  const webpush = await getConfiguredWebPush();
  if (webpush) {
    try {
      const subs = await prisma.webPushSubscription.findMany({
        where: { penggunaId: { in: penggunaIds } },
      });
      if (subs.length > 0) {
        const payload = JSON.stringify({
          title,
          body,
          url: meta?.url || '/#/wali',
          tag: meta?.tag || 'myabsensi-notif',
          timestamp: Date.now(),
          referensiTipe: meta?.referensiTipe ?? null,
          referensiId: meta?.referensiId ?? null,
        });

        await Promise.allSettled(
          subs.map(async (sub) => {
            try {
              await webpush.sendNotification(
                {
                  endpoint: sub.endpoint,
                  keys: {
                    p256dh: sub.p256dh,
                    auth: sub.auth,
                  },
                },
                payload,
                { TTL: 3600, urgency: 'high' }
              );
            } catch (err: unknown) {
              const statusCode =
                typeof err === 'object' && err !== null && 'statusCode' in err
                  ? Number((err as { statusCode?: unknown }).statusCode)
                  : 0;
              if (statusCode === 404 || statusCode === 410) {
                await prisma.webPushSubscription.deleteMany({
                  where: { id: sub.id },
                });
              }
            }
          })
        );
      }
    } catch {
      // Abaikan kegagalan web push agar transaksi utama tidak terganggu
    }
  }

  // 2. Opsional FCM Push (Mobile APK bila FCM_SERVER_KEY tersedia)
  if (!env.fcmServerKey) {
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
            data: meta ?? {},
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
