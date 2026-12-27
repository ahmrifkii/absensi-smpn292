import { Request, Response } from 'express';
import { z } from 'zod';
import { env } from '../config/env';
import { AppError, ok } from '../utils/errors';
import * as notificationService from '../services/notification.service';

const subscribeSchema = z.object({
  endpoint: z
    .string()
    .trim()
    .url('Endpoint push tidak valid.')
    .refine((v) => v.startsWith('https://'), 'Endpoint push wajib HTTPS.'),
  keys: z.object({
    p256dh: z.string().trim().min(10).max(255),
    auth: z.string().trim().min(6).max(128),
  }),
  userAgent: z.string().trim().max(250).optional(),
});

const unsubscribeSchema = z.object({
  endpoint: z.string().trim().url('Endpoint push tidak valid.'),
});

export async function list(req: Request, res: Response) {
  const items = await notificationService.listUserNotifications(req.user!.penggunaId);
  return ok(res, items);
}

export async function markRead(req: Request, res: Response) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    throw new AppError(400, 'INVALID_ID', 'ID notifikasi tidak valid.');
  }
  await notificationService.markNotificationRead(req.user!.penggunaId, id);
  return ok(res, { dibaca: true });
}

export async function getVapidPublicKey(_req: Request, res: Response) {
  return ok(res, { publicKey: env.vapidPublicKey || null });
}

export async function subscribeWebPush(req: Request, res: Response) {
  const input = subscribeSchema.parse(req.body);
  const result = await notificationService.saveWebPushSubscription(req.user!.penggunaId, input);
  return ok(res, result, 'Notifikasi perangkat berhasil diaktifkan.', 201);
}

export async function unsubscribeWebPush(req: Request, res: Response) {
  const input = unsubscribeSchema.parse(req.body);
  await notificationService.removeWebPushSubscription(req.user!.penggunaId, input.endpoint);
  return ok(res, { unsubscribed: true });
}

export async function getWebPushStatus(req: Request, res: Response) {
  const status = await notificationService.getUserWebPushStatus(req.user!.penggunaId);
  return ok(res, status);
}

export async function sendTestWebPush(req: Request, res: Response) {
  const result = await notificationService.sendTestWebPush(req.user!.penggunaId);
  return ok(
    res,
    result,
    result.sent > 0
      ? 'Notifikasi tes berhasil dikirim ke HP terdaftar.'
      : 'Belum ada perangkat HP yang terdaftar untuk push notifikasi.'
  );
}
