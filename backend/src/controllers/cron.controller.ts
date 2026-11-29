import { Request, Response } from 'express';
import { ok } from '../utils/errors';
import * as cronService from '../services/cron.service';

export async function initHarian(_req: Request, res: Response) {
  const result = await cronService.runInitHarian();
  return ok(res, result);
}

export async function tetapkanAlpa(_req: Request, res: Response) {
  const result = await cronService.runTetapkanAlpa();
  return ok(res, result);
}

export async function retensiHarian(_req: Request, res: Response) {
  const result = await cronService.runRetensiHarian();
  return ok(res, result);
}
