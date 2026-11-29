import { Router } from 'express';
import { Role } from '@prisma/client';
import { authenticate } from '../middlewares/auth.middleware';
import { requireRoles } from '../middlewares/rbac.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as pengajuanController from '../controllers/pengajuan.controller';

const router = Router();

router.use(authenticate);

router.post('/', requireRoles(Role.SISWA), asyncHandler(pengajuanController.ajukan));
router.get(
  '/',
  requireRoles(Role.SISWA, Role.WALI_KELAS),
  asyncHandler(pengajuanController.list)
);
router.get(
  '/:id',
  requireRoles(Role.SISWA, Role.WALI_KELAS),
  asyncHandler(pengajuanController.detail)
);
router.patch(
  '/:id/keputusan',
  requireRoles(Role.WALI_KELAS),
  asyncHandler(pengajuanController.putuskan)
);

export default router;
