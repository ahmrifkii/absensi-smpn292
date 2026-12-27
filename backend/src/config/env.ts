import dotenv from 'dotenv';

dotenv.config();

const nodeEnv = process.env.NODE_ENV || 'development';
const isProduction = nodeEnv === 'production';

const PLACEHOLDER_PREFIXES = ['ganti-dengan', 'changeme', 'dev-only', 'dev-cron'];

/**
 * AUDIT FIX (KRITIS): sebelumnya JWT_SECRET & CRON_SECRET punya nilai bawaan yang
 * diketahui publik. Jika variabel lupa diisi di Vercel, siapa pun bisa memalsukan
 * token OPERATOR. Di production sekarang server menolak start tanpa secret yang kuat.
 */
function requireSecret(name: string, devFallback: string, minLength: number): string {
  const value = process.env[name]?.trim() ?? '';
  const looksLikePlaceholder = PLACEHOLDER_PREFIXES.some((p) => value.toLowerCase().startsWith(p));

  if (value.length >= minLength && !looksLikePlaceholder) {
    return value;
  }
  if (isProduction) {
    throw new Error(
      `[CONFIG] ${name} wajib diisi dengan nilai acak minimal ${minLength} karakter di production.`
    );
  }
  return value || devFallback;
}

const corsOrigin = process.env.CORS_ORIGIN || '*';
if (isProduction && corsOrigin === '*') {
  console.warn(
    '[CONFIG] CORS_ORIGIN=* di production. Isi dengan domain web Vercel Anda (pisahkan koma jika lebih dari satu).'
  );
}

export const env = {
  port: Number(process.env.PORT || 3000),
  nodeEnv,
  isProduction,
  corsOrigin,
  jwtSecret: requireSecret('JWT_SECRET', 'dev-only-secret-change-in-production-min-32', 32),
  // Murid memakai token lebih panjang (sinyal lemah, login ulang menyulitkan); staf lebih pendek.
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '7d',
  jwtExpiresInStaff: process.env.JWT_EXPIRES_IN_STAFF || '12h',
  supabaseUrl: process.env.SUPABASE_URL || '',
  supabaseServiceRoleKey: process.env.SUPABASE_SERVICE_ROLE_KEY || '',
  supabaseBucketFoto: process.env.SUPABASE_BUCKET_FOTO || 'bukti-foto',
  supabaseBucketLampiran: process.env.SUPABASE_BUCKET_LAMPIRAN || 'lampiran-surat',
  cronSecret: requireSecret('CRON_SECRET', 'dev-cron-secret-local-only', 24),
  fcmServerKey: process.env.FCM_SERVER_KEY || '',
  firebaseServiceAccountJson: process.env.FIREBASE_SERVICE_ACCOUNT_JSON?.trim() || '',
  firebaseProjectId: process.env.FIREBASE_PROJECT_ID?.trim() || '',
  firebaseClientEmail: process.env.FIREBASE_CLIENT_EMAIL?.trim() || '',
  firebasePrivateKey: (process.env.FIREBASE_PRIVATE_KEY || '').replace(/\\n/g, '\n').trim(),
  vapidPublicKey: process.env.VAPID_PUBLIC_KEY?.trim() || '',
  vapidPrivateKey: process.env.VAPID_PRIVATE_KEY?.trim() || '',
  vapidSubject: process.env.VAPID_SUBJECT?.trim() || 'mailto:admin@smpn292jakarta.sch.id',
  appMinVersion: process.env.APP_MIN_VERSION || '1.0.0',
  appLatestVersion: process.env.APP_LATEST_VERSION || '1.0.0',
  appDownloadUrl: process.env.APP_DOWNLOAD_URL || '',
  // Batas ukuran unggahan (byte) yang diverifikasi server setelah file masuk storage
  maxUploadBytesFoto: Number(process.env.MAX_UPLOAD_BYTES_FOTO || 3 * 1024 * 1024),
  maxUploadBytesLampiran: Number(process.env.MAX_UPLOAD_BYTES_LAMPIRAN || 5 * 1024 * 1024),
};
