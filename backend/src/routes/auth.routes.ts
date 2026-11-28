import { Router } from 'express';
import { authenticate } from '../middlewares/auth.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as authController from '../controllers/auth.controller';

const router = Router();

router.post('/login', asyncHandler(authController.login));
router.get('/me', authenticate, asyncHandler(authController.me));
router.post('/fcm-token', authenticate, asyncHandler(authController.saveFcmToken));
router.post('/logout', authenticate, asyncHandler(authController.logout));

export default router;
