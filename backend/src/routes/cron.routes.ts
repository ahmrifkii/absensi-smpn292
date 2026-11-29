import { Router } from 'express';
import { requireCronSecret } from '../middlewares/rbac.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as cronController from '../controllers/cron.controller';

const router = Router();

router.use(requireCronSecret);

router.post('/init-harian', asyncHandler(cronController.initHarian));
router.post('/tetapkan-alpa', asyncHandler(cronController.tetapkanAlpa));
router.post('/retensi-harian', asyncHandler(cronController.retensiHarian));

export default router;
