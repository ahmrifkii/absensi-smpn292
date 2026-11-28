import { Request, Response } from 'express';
import { ok } from '../utils/errors';
import * as lokasiGpsService from '../services/lokasi-gps.service';

export async function listLokasiGps(req: Request, res: Response) {
  const tanggal = typeof req.query.tanggal === 'string' ? req.query.tanggal : undefined;
  const kelasId = req.query.kelasId ? Number(req.query.kelasId) : undefined;
  const siswaId = req.query.siswaId ? Number(req.query.siswaId) : undefined;

  const result = await lokasiGpsService.getLokasiGps(req.user!, {
    tanggal,
    kelasId: Number.isInteger(kelasId) ? kelasId : undefined,
    siswaId: Number.isInteger(siswaId) ? siswaId : undefined,
  });

  return ok(res, result);
}
