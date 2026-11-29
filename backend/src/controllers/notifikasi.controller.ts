import { Request, Response } from 'express';
import { AppError, ok } from '../utils/errors';
import * as notificationService from '../services/notification.service';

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
