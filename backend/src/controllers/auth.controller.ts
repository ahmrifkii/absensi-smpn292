import { Request, Response } from 'express';
import { z } from 'zod';
import { ok } from '../utils/errors';
import * as authService from '../services/auth.service';

const loginSchema = z.object({
  username: z.string().trim().min(1, 'Username wajib diisi.').max(100),
  password: z.string().min(1, 'Password wajib diisi.').max(128),
  deviceId: z.string().trim().min(3).max(200).optional(),
});

const changePasswordSchema = z.object({
  passwordLama: z.string().min(1, 'Kata sandi lama wajib diisi.').max(128),
  passwordBaru: z.string().min(8, 'Kata sandi baru minimal 8 karakter.').max(128),
});

const fcmSchema = z.object({
  fcmToken: z.string().trim().min(10, 'Token FCM tidak valid.').max(4096),
});

export async function login(req: Request, res: Response) {
  const input = loginSchema.parse(req.body);
  const result = await authService.loginUser(input);
  return ok(res, result, 'Login berhasil.');
}

export async function changePassword(req: Request, res: Response) {
  const input = changePasswordSchema.parse(req.body);
  const result = await authService.changePassword(req.user!, input);
  return ok(res, result, 'Kata sandi berhasil diganti.');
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
  await authService.logoutUser(req.user!.penggunaId);
  return ok(res, { loggedOut: true }, 'Logout berhasil.');
}
