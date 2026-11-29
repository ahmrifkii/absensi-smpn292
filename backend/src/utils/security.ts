import crypto from 'crypto';

/** Perbandingan string konstan-waktu (anti timing attack) untuk secret/token. */
export function safeEqual(a: string, b: string): boolean {
  const ha = crypto.createHash('sha256').update(a).digest();
  const hb = crypto.createHash('sha256').update(b).digest();
  return crypto.timingSafeEqual(ha, hb);
}

const KNOWN_WEAK_PASSWORDS = new Set([
  'smpn292@2026',
  'smpn292@2025',
  'password',
  'password1',
  '12345678',
  '123456789',
  'qwerty123',
  'admin123',
]);

export interface PasswordPolicyResult {
  ok: boolean;
  message?: string;
}

/**
 * Kebijakan password sederhana namun efektif untuk sekolah:
 * minimal 8 karakter, ada huruf dan angka, bukan password umum/default,
 * dan tidak sama dengan username.
 */
export function checkPasswordPolicy(password: string, username?: string): PasswordPolicyResult {
  if (password.length < 8) {
    return { ok: false, message: 'Kata sandi minimal 8 karakter.' };
  }
  if (password.length > 128) {
    return { ok: false, message: 'Kata sandi maksimal 128 karakter.' };
  }
  if (!/[A-Za-z]/.test(password) || !/\d/.test(password)) {
    return { ok: false, message: 'Kata sandi harus mengandung huruf dan angka.' };
  }
  if (KNOWN_WEAK_PASSWORDS.has(password.toLowerCase())) {
    return { ok: false, message: 'Kata sandi terlalu umum atau merupakan kata sandi bawaan. Pilih yang lain.' };
  }
  if (username && password.toLowerCase() === username.toLowerCase()) {
    return { ok: false, message: 'Kata sandi tidak boleh sama dengan username.' };
  }
  return { ok: true };
}

// Tanpa karakter ambigu (0/O, 1/l/I) agar mudah dibacakan/dicetak di kartu login.
const TEMP_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';

/** Password sementara acak (kriptografis) 10 karakter, dijamin memuat huruf & angka. */
export function generateTempPassword(length = 10): string {
  for (;;) {
    let out = '';
    for (let i = 0; i < length; i++) {
      out += TEMP_ALPHABET[crypto.randomInt(0, TEMP_ALPHABET.length)];
    }
    if (/[A-Za-z]/.test(out) && /\d/.test(out)) return out;
  }
}

/** Nama file aman untuk header Content-Disposition (tanpa kutip/newline/path). */
export function sanitizeFileName(name: string): string {
  const cleaned = name.replace(/[^A-Za-z0-9._-]+/g, '_').replace(/^_+|_+$/g, '');
  return cleaned.slice(0, 120) || 'file';
}
