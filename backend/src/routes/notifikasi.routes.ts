import { Router } from 'express';
import { authenticate } from '../middlewares/auth.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as notifikasiController from '../controllers/notifikasi.controller';

const router = Router();

router.use(authenticate);

router.get('/', asyncHandler(notifikasiController.list));
router.patch('/:id/baca', asyncHandler(notifikasiController.markRead));

export default router;
