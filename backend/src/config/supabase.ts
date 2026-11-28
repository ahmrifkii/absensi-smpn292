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

export async function removePrivateFiles(bucket: string, paths: string[]): Promise<number> {
  if (paths.length === 0 || !env.supabaseUrl || !env.supabaseServiceRoleKey) {
    return 0;
  }
  const supabase = getSupabaseClient();
  const { data, error } = await supabase.storage.from(bucket).remove(paths);
  if (error) {
    return 0;
  }
  return data?.length ?? paths.length;
}
