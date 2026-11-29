import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import { env } from './config/env';
import { prisma } from './config/prisma';
import { fail, ok } from './utils/errors';
import { getWibParts } from './utils/time';
import { errorMiddleware } from './middlewares/error.middleware';

import authRoutes from './routes/auth.routes';
import absensiRoutes from './routes/absensi.routes';
import storageRoutes from './routes/storage.routes';
import pengajuanFotoRoutes from './routes/pengajuan-foto.routes';
import pengajuanRoutes from './routes/pengajuan.routes';
import kendalaRoutes from './routes/kendala.routes';
import dashboardRoutes from './routes/dashboard.routes';
import lokasiGpsRoutes from './routes/lokasi-gps.routes';
import notifikasiRoutes from './routes/notifikasi.routes';
import masterRoutes from './routes/master.routes';
import cronRoutes from './routes/cron.routes';

const app = express();

// Di belakang proxy Vercel: agar req.ip (dipakai pembatas laju) memakai IP klien sebenarnya
app.set('trust proxy', 1);

app.use(helmet());
app.use(
  cors({
    origin: env.corsOrigin === '*' ? '*' : env.corsOrigin.split(',').map((s) => s.trim()),
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization'],
  })
);
app.use(express.json({ limit: '100kb' }));

// Data pribadi murid: jangan pernah di-cache oleh browser/proxy
app.use('/api', (_req, res, next) => {
  res.setHeader('Cache-Control', 'no-store');
  next();
});

app.get('/api/health', async (_req, res) => {
  const wib = getWibParts();
  let dbConnected = false;
  try {
    await prisma.$queryRaw`SELECT 1`;
    dbConnected = true;
  } catch {
    dbConnected = false;
  }

  return res.status(dbConnected ? 200 : 503).json({
    success: dbConnected,
    ...(dbConnected
      ? {}
      : {
          error: {
            code: 'DB_UNAVAILABLE',
            message: 'Koneksi database sedang tidak tersedia.',
          },
        }),
    data: {
      service: 'absensi-smpn292-api',
      status: dbConnected ? 'ok' : 'degraded',
      dbConnected,
      serverDateWib: wib.dateStr,
      serverTimeWib: wib.timeStr,
    },
  });
});

app.get('/api/app-version', (_req, res) => {
  return ok(res, {
    minVersion: env.appMinVersion,
    latestVersion: env.appLatestVersion,
    downloadUrl: env.appDownloadUrl,
  });
});

app.use('/api/auth', authRoutes);
app.use('/api/absensi', absensiRoutes);
app.use('/api/storage', storageRoutes);
app.use('/api/pengajuan-foto', pengajuanFotoRoutes);
app.use('/api/pengajuan', pengajuanRoutes);
app.use('/api/kendala', kendalaRoutes);
app.use('/api/dashboard', dashboardRoutes);
app.use('/api/lokasi-gps', lokasiGpsRoutes);
app.use('/api/notifikasi', notifikasiRoutes);
app.use('/api/master', masterRoutes);
app.use('/api/cron', cronRoutes);

app.use((_req, res) => {
  return fail(res, 404, 'ROUTE_NOT_FOUND', 'Endpoint API tidak ditemukan.');
});

app.use(errorMiddleware);

export default app;
