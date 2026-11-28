import { Router } from 'express';
import { Role } from '@prisma/client';
import { authenticate } from '../middlewares/auth.middleware';
import { requireRoles } from '../middlewares/rbac.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as kendalaController from '../controllers/kendala.controller';

const router = Router();

router.use(authenticate);

router.post(
  '/',
  requireRoles(Role.SISWA, Role.WALI_KELAS),
  asyncHandler(kendalaController.lapor)
);
router.get(
  '/',
  requireRoles(Role.SISWA, Role.WALI_KELAS),
  asyncHandler(kendalaController.list)
);
router.patch(
  '/:id/tindaklanjut',
  requireRoles(Role.WALI_KELAS),
  asyncHandler(kendalaController.tindakLanjut)
);

export default router;
