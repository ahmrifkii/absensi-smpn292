import { Router } from 'express';
import { Role } from '@prisma/client';
import { authenticate } from '../middlewares/auth.middleware';
import { requireRoles } from '../middlewares/rbac.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as dashboardController from '../controllers/dashboard.controller';

const router = Router();

router.use(authenticate);

router.get(
  '/kelas',
  requireRoles(Role.WALI_KELAS),
  asyncHandler(dashboardController.dashboardKelas)
);

router.get(
  '/sekolah',
  requireRoles(Role.OPERATOR, Role.KEPALA_SEKOLAH, Role.WAKIL_KEPALA_SEKOLAH),
  asyncHandler(dashboardController.dashboardSekolah)
);

export default router;
