import dotenv from 'dotenv';

dotenv.config();

export const env = {
  port: Number(process.env.PORT || 3000),
  nodeEnv: process.env.NODE_ENV || 'development',
  corsOrigin: process.env.CORS_ORIGIN || '*',
  jwtSecret: process.env.JWT_SECRET || 'dev-only-secret-change-in-production-min-32',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '7d',
  supabaseUrl: process.env.SUPABASE_URL || '',
  supabaseServiceRoleKey: process.env.SUPABASE_SERVICE_ROLE_KEY || '',
  supabaseBucketFoto: process.env.SUPABASE_BUCKET_FOTO || 'bukti-foto',
  supabaseBucketLampiran: process.env.SUPABASE_BUCKET_LAMPIRAN || 'lampiran-surat',
  cronSecret: process.env.CRON_SECRET || 'dev-cron-secret',
  fcmServerKey: process.env.FCM_SERVER_KEY || '',
  appMinVersion: process.env.APP_MIN_VERSION || '1.0.0',
  appLatestVersion: process.env.APP_LATEST_VERSION || '1.0.0',
  appDownloadUrl: process.env.APP_DOWNLOAD_URL || '',
};
