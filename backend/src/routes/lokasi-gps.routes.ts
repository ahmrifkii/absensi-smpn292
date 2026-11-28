import { Router } from 'express';
import { Role } from '@prisma/client';
import { authenticate } from '../middlewares/auth.middleware';
import { requireRoles } from '../middlewares/rbac.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as lokasiGpsController from '../controllers/lokasi-gps.controller';

const router = Router();

router.get(
  '/',
  authenticate,
  requireRoles(
    Role.WALI_KELAS,
    Role.OPERATOR,
    Role.KEPALA_SEKOLAH,
    Role.WAKIL_KEPALA_SEKOLAH
  ),
  asyncHandler(lokasiGpsController.listLokasiGps)
);

export default router;
