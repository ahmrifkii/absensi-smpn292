import { createClient, SupabaseClient } from '@supabase/supabase-js';
import { env } from './env';
import { AppError } from '../utils/errors';

let cachedClient: SupabaseClient | null = null;

function getSupabaseClient(): SupabaseClient {
  if (!env.supabaseUrl || !env.supabaseServiceRoleKey) {
    throw new AppError(
      503,
      'STORAGE_NOT_CONFIGURED',
      'Penyimpanan berkas privat (Supabase Storage) belum dikonfigurasi pada server.'
    );
  }
  if (!cachedClient) {
    cachedClient = createClient(env.supabaseUrl, env.supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
  }
  return cachedClient;
}

export async function createPrivateUploadUrl(bucket: string, path: string): Promise<string> {
  const supabase = getSupabaseClient();
  const { data, error } = await supabase.storage.from(bucket).createSignedUploadUrl(path);
  if (error || !data) {
    throw new AppError(
      502,
      'STORAGE_UPLOAD_URL_FAILED',
      'Gagal membuat tautan unggah privat.'
    );
  }
  return data.signedUrl;
}

export async function createPrivateViewUrl(
  bucket: string,
  path: string,
  expiresInSeconds = 300
): Promise<string> {
  if (!env.supabaseUrl || !env.supabaseServiceRoleKey) {
    return '';
  }
  const supabase = getSupabaseClient();
  const { data, error } = await supabase.storage
    .from(bucket)
    .createSignedUrl(path, expiresInSeconds);
  if (error || !data) {
    return '';
  }
  return data.signedUrl;
}

export function detectFileMimeFromBytes(bytes: Uint8Array): string | null {
  if (bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return 'image/jpeg';
  }
  if (
    bytes.length >= 8 &&
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47 &&
    bytes[4] === 0x0d &&
    bytes[5] === 0x0a &&
    bytes[6] === 0x1a &&
    bytes[7] === 0x0a
  ) {
    return 'image/png';
  }
  if (
    bytes.length >= 12 &&
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  ) {
    return 'image/webp';
  }
  if (
    bytes.length >= 5 &&
    bytes[0] === 0x25 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x44 &&
    bytes[3] === 0x46 &&
    bytes[4] === 0x2d
  ) {
    return 'application/pdf';
  }
  return null;
}

export async function removePrivateFiles(
  bucket: string,
  paths: string[]
): Promise<{ removedPaths: string[]; failedCount: number }> {
  if (paths.length === 0 || !env.supabaseUrl || !env.supabaseServiceRoleKey) {
    return { removedPaths: [], failedCount: paths.length };
  }
  const supabase = getSupabaseClient();
  const { data, error } = await supabase.storage.from(bucket).remove(paths);
  if (error) {
    return { removedPaths: [], failedCount: paths.length };
  }
  const returnedNames = (data ?? [])
    .map((item) => item.name)
    .filter((name): name is string => Boolean(name));
  const removedPaths =
    returnedNames.length > 0 ? paths.filter((p) => returnedNames.includes(p)) : data ? paths : [];
  return {
    removedPaths,
    failedCount: Math.max(0, paths.length - removedPaths.length),
  };
}

/**
 * AUDIT FIX: validasi keberadaan, ukuran > 0 & <= maxBytes, metadata MIME, DAN magic bytes
 * di SISI SERVER setelah klien mengunggah lewat signed URL.
 */
export async function verifyUploadedObject(
  bucket: string,
  path: string,
  options: { maxBytes: number; allowedMime: string[] }
): Promise<void> {
  if (!env.supabaseUrl || !env.supabaseServiceRoleKey) {
    if (env.isProduction) {
      throw new AppError(503, 'STORAGE_NOT_CONFIGURED', 'Penyimpanan berkas belum dikonfigurasi.');
    }
    return; // mode pengembangan lokal tanpa Supabase
  }
  const supabase = getSupabaseClient();
  const { data, error } = await supabase.storage.from(bucket).info(path);
  if (error || !data) {
    throw new AppError(
      400,
      'UPLOAD_NOT_FOUND',
      'Berkas belum terunggah dengan benar. Ulangi proses unggah lalu kirim kembali.'
    );
  }
  if (typeof data.size !== 'number' || data.size <= 0) {
    throw new AppError(400, 'UPLOAD_INVALID_SIZE', 'Berkas kosong atau ukuran berkas tidak terbaca.');
  }
  if (data.size > options.maxBytes) {
    throw new AppError(
      400,
      'UPLOAD_TOO_LARGE',
      `Ukuran berkas melebihi batas ${Math.floor(options.maxBytes / (1024 * 1024))} MB.`
    );
  }
  const mime = (data.contentType ?? '').split(';')[0].trim().toLowerCase();
  if (!options.allowedMime.includes(mime)) {
    throw new AppError(400, 'UPLOAD_INVALID_TYPE', 'Tipe berkas tidak diizinkan (hanya JPG, PNG, WebP, atau PDF).');
  }

  const { data: downloaded, error: dlError } = await supabase.storage.from(bucket).download(path);
  if (dlError || !downloaded) {
    throw new AppError(400, 'UPLOAD_NOT_FOUND', 'Berkas tidak dapat diverifikasi di penyimpanan.');
  }
  const bytes = new Uint8Array(await downloaded.arrayBuffer());
  if (bytes.length === 0 || bytes.length > options.maxBytes) {
    throw new AppError(
      400,
      'UPLOAD_TOO_LARGE',
      `Ukuran berkas tidak valid atau melebihi batas ${Math.floor(options.maxBytes / (1024 * 1024))} MB.`
    );
  }
  const detectedMime = detectFileMimeFromBytes(bytes);
  if (!detectedMime || !options.allowedMime.includes(detectedMime)) {
    throw new AppError(
      400,
      'UPLOAD_INVALID_SIGNATURE',
      'Isi berkas tidak sesuai dengan format JPG, PNG, WebP, atau PDF yang valid.'
    );
  }
}
