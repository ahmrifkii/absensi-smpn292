import { Router } from 'express';
import { authenticate } from '../middlewares/auth.middleware';
import { loginRateLimiter } from '../middlewares/rate-limit.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as authController from '../controllers/auth.controller';

const router = Router();

router.post('/login', loginRateLimiter, asyncHandler(authController.login));
router.post('/change-password', authenticate, asyncHandler(authController.changePassword));
router.get('/me', authenticate, asyncHandler(authController.me));
router.post('/fcm-token', authenticate, asyncHandler(authController.saveFcmToken));
router.post('/logout', authenticate, asyncHandler(authController.logout));

export default router;
