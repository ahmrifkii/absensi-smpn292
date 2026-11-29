import { Router } from 'express';
import { Role } from '@prisma/client';
import { authenticate } from '../middlewares/auth.middleware';
import { requireRoles } from '../middlewares/rbac.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as pengajuanFotoController from '../controllers/pengajuan-foto.controller';

const router = Router();

router.use(authenticate);

router.post('/', requireRoles(Role.SISWA), asyncHandler(pengajuanFotoController.ajukan));
router.get(
  '/',
  requireRoles(Role.WALI_KELAS, Role.ADMIN),
  asyncHandler(pengajuanFotoController.list)
);
router.get(
  '/:id',
  requireRoles(Role.SISWA, Role.WALI_KELAS, Role.ADMIN),
  asyncHandler(pengajuanFotoController.detail)
);
router.patch(
  '/:id/keputusan',
  requireRoles(Role.WALI_KELAS, Role.ADMIN),
  asyncHandler(pengajuanFotoController.putuskan)
);

export default router;
