import { NextFunction, Request, Response } from 'express';
import { Prisma } from '@prisma/client';
import { ZodError } from 'zod';
import { AppError, fail } from '../utils/errors';

export function errorMiddleware(
  err: unknown,
  _req: Request,
  res: Response,
  _next: NextFunction
) {
  if (err instanceof AppError) {
    return fail(res, err.statusCode, err.code, err.message, err.details);
  }

  if (err instanceof ZodError) {
    const firstIssue = err.issues[0];
    return fail(
      res,
      400,
      'VALIDATION_ERROR',
      firstIssue?.message || 'Data masukan tidak valid.',
      err.issues.map((i) => ({ path: i.path.join('.'), message: i.message }))
    );
  }

  if (err instanceof Prisma.PrismaClientKnownRequestError) {
    if (err.code === 'P2002') {
      return fail(
        res,
        409,
        'DUPLICATE_RECORD',
        'Data sudah tercatat sebelumnya (duplikasi dicegah).'
      );
    }
    if (err.code === 'P2025') {
      return fail(res, 404, 'NOT_FOUND', 'Data tidak ditemukan.');
    }
  }

  console.error('[UnhandledError]', err);
  return fail(res, 500, 'INTERNAL_SERVER_ERROR', 'Terjadi kesalahan pada server.');
}
