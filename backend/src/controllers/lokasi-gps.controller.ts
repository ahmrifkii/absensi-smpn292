import { Request, Response } from 'express';
import { AppError, ok } from '../utils/errors';
import * as lokasiGpsService from '../services/lokasi-gps.service';

function parseOptionalPositiveInt(raw: unknown, name: string): number | undefined {
  if (raw === undefined || raw === '') return undefined;
  const n = Number(raw);
  if (!Number.isInteger(n) || n <= 0) {
    throw new AppError(400, 'INVALID_QUERY', `Parameter ${name} harus berupa angka bulat positif.`);
  }
  return n;
}

export async function listLokasiGps(req: Request, res: Response) {
  const tanggal = typeof req.query.tanggal === 'string' ? req.query.tanggal : undefined;
  const kelasId = parseOptionalPositiveInt(req.query.kelasId, 'kelasId');
  const siswaId = parseOptionalPositiveInt(req.query.siswaId, 'siswaId');
  const limit = parseOptionalPositiveInt(req.query.limit, 'limit');
  const cursorId = parseOptionalPositiveInt(req.query.cursorId, 'cursorId');

  const result = await lokasiGpsService.getLokasiGps(req.user!, {
    tanggal,
    kelasId,
    siswaId,
    limit,
    cursorId,
  });

  return ok(res, result);
}
