import { NextFunction, Request, Response } from 'express';
import { Role } from '@prisma/client';
import { env } from '../config/env';
import { AppError } from '../utils/errors';
import { safeEqual } from '../utils/security';

export function requireRoles(...allowedRoles: Role[]) {
  return (req: Request, _res: Response, next: NextFunction) => {
    if (!req.user) {
      return next(new AppError(401, 'UNAUTHORIZED', 'Sesi login diperlukan.'));
    }
    if (!allowedRoles.includes(req.user.role)) {
      return next(
        new AppError(403, 'FORBIDDEN', 'Anda tidak memiliki hak akses untuk fitur ini.')
      );
    }
    return next();
  };
}

export function requireCronSecret(req: Request, _res: Response, next: NextFunction) {
  const authHeader = req.headers.authorization;
  const expected = `Bearer ${env.cronSecret}`;
  if (!authHeader || !safeEqual(authHeader, expected)) {
    return next(new AppError(401, 'UNAUTHORIZED_CRON', 'Kredensial penjadwal tidak valid.'));
  }
  return next();
}
