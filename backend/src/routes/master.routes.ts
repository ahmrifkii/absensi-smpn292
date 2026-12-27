import { Router } from 'express';
import { Role } from '@prisma/client';
import { authenticate } from '../middlewares/auth.middleware';
import { requireRoles } from '../middlewares/rbac.middleware';
import { asyncHandler } from '../utils/async-handler';
import * as masterController from '../controllers/master.controller';

const router = Router();

router.use(authenticate);

// Daftar kelas boleh dibaca juga oleh Kepsek/Wakasek untuk filter monitoring & peta GPS
router.get(
  '/kelas',
  requireRoles(Role.OPERATOR, Role.KEPALA_SEKOLAH, Role.WAKIL_KEPALA_SEKOLAH),
  asyncHandler(masterController.getKelas)
);

// Seluruh pengelolaan master data hanya untuk OPERATOR
router.use(requireRoles(Role.OPERATOR));

router.get('/pengguna', asyncHandler(masterController.getPengguna));
router.post('/pengguna', asyncHandler(masterController.postPengguna));
router.patch('/pengguna/:id', asyncHandler(masterController.patchPengguna));
router.patch('/pengguna/:id/status', asyncHandler(masterController.patchStatusPengguna));
router.post('/pengguna/:id/reset-password', asyncHandler(masterController.postResetPassword));
router.post('/pengguna/:id/hapus', asyncHandler(masterController.postHapusPengguna));

router.post('/kelas', asyncHandler(masterController.postKelas));
router.put('/kelas/:id/wali', asyncHandler(masterController.putWaliKelas));
router.get('/siswa', asyncHandler(masterController.getSiswa));
router.post('/siswa', asyncHandler(masterController.postSiswa));
router.post('/siswa/:id/reset-device', asyncHandler(masterController.postResetDevice));
router.patch('/siswa/:id/kelas', asyncHandler(masterController.patchKelasSiswa));

router.get('/admin-penugasan', asyncHandler(masterController.getAdminPenugasan));
router.post('/admin-penugasan', asyncHandler(masterController.postAdminPenugasan));
router.delete('/admin-penugasan/:id', asyncHandler(masterController.deleteAdminPenugasan));

router.get('/hari-libur', asyncHandler(masterController.getHariLibur));
router.post('/hari-libur', asyncHandler(masterController.postHariLibur));
router.delete('/hari-libur/:id', asyncHandler(masterController.deleteHariLibur));

router.get('/konfigurasi', asyncHandler(masterController.getKonfigurasi));
router.put('/konfigurasi', asyncHandler(masterController.putKonfigurasi));

router.get('/audit-log', asyncHandler(masterController.getAuditLogs));

export default router;
