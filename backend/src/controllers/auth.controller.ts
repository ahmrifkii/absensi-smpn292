import { Request, Response } from 'express';
import { z } from 'zod';
import { ok } from '../utils/errors';
import * as authService from '../services/auth.service';

const loginSchema = z.object({
  username: z.string().trim().min(1, 'Username wajib diisi.'),
  password: z.string().min(1, 'Password wajib diisi.'),
  deviceId: z.string().trim().min(3).max(200).optional(),
});

const fcmSchema = z.object({
  fcmToken: z.string().trim().min(10, 'Token FCM tidak valid.'),
});

export async function login(req: Request, res: Response) {
  const input = loginSchema.parse(req.body);
  const result = await authService.loginUser(input);
  return ok(res, result, 'Login berhasil.');
}

export async function me(req: Request, res: Response) {
  const profile = await authService.getMeProfile(req.user!);
  return ok(res, profile);
}

export async function saveFcmToken(req: Request, res: Response) {
  const { fcmToken } = fcmSchema.parse(req.body);
  await authService.updateFcmToken(req.user!.penggunaId, fcmToken);
  return ok(res, { saved: true }, 'Token notifikasi disimpan.');
}

export async function logout(req: Request, res: Response) {
  await authService.updateFcmToken(req.user!.penggunaId, null);
  return ok(res, { loggedOut: true }, 'Logout berhasil.');
}
