import { Request, Response } from 'express';
import { ok } from '../utils/errors';
import * as dashboardService from '../services/dashboard.service';

export async function dashboardKelas(req: Request, res: Response) {
  const tanggal = typeof req.query.tanggal === 'string' ? req.query.tanggal : undefined;
  const result = await dashboardService.getDashboardKelas(req.user!, tanggal);
  return ok(res, result);
}

export async function dashboardSekolah(req: Request, res: Response) {
  const tanggal = typeof req.query.tanggal === 'string' ? req.query.tanggal : undefined;
  const result = await dashboardService.getDashboardSekolah(tanggal);
  return ok(res, result);
}
