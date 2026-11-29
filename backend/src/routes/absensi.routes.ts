import { Router } from 'express';
import { Role } from '@prisma/client';
import { authenticate } from '../middlewares/auth.middleware';
import { requireRoles } from '../middlewares/rbac.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as absensiController from '../controllers/absensi.controller';

const router = Router();

router.use(authenticate);

router.get('/hari-ini', requireRoles(Role.SISWA), asyncHandler(absensiController.statusHariIni));
router.post('/gps', requireRoles(Role.SISWA), asyncHandler(absensiController.absenGps));
router.get('/riwayat', requireRoles(Role.SISWA), asyncHandler(absensiController.riwayatSiswa));
router.get('/ekspor', requireRoles(Role.WALI_KELAS), asyncHandler(absensiController.eksporExcel));
router.get(
  '/ekspor-sekolah',
  requireRoles(Role.OPERATOR, Role.KEPALA_SEKOLAH, Role.WAKIL_KEPALA_SEKOLAH),
  asyncHandler(absensiController.eksporExcelSekolah)
);

export default router;
