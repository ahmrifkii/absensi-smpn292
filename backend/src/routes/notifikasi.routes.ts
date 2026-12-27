import { Router } from 'express';
import { authenticate } from '../middlewares/auth.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as notifikasiController from '../controllers/notifikasi.controller';

const router = Router();

router.use(authenticate);

router.get('/', asyncHandler(notifikasiController.list));
router.get('/vapid-public-key', asyncHandler(notifikasiController.getVapidPublicKey));
router.get('/web-push-status', asyncHandler(notifikasiController.getWebPushStatus));
router.post('/web-push-subscribe', asyncHandler(notifikasiController.subscribeWebPush));
router.post('/web-push-unsubscribe', asyncHandler(notifikasiController.unsubscribeWebPush));
router.post('/web-push-test', asyncHandler(notifikasiController.sendTestWebPush));
router.patch('/:id/baca', asyncHandler(notifikasiController.markRead));

export default router;
