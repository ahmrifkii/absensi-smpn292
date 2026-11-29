import { Router } from 'express';
import { Role } from '@prisma/client';
import { authenticate } from '../middlewares/auth.middleware';
import { requireRoles } from '../middlewares/rbac.middleware';
import { uploadRateLimiter } from '../middlewares/rate-limit.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as storageController from '../controllers/storage.controller';

const router = Router();

router.post(
  '/signed-upload',
  authenticate,
  requireRoles(Role.SISWA),
  uploadRateLimiter,
  asyncHandler(storageController.createSignedUpload)
);

export default router;
