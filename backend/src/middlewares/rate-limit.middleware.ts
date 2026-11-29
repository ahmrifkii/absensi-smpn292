import { NextFunction, Request, Response } from 'express';
import { AppError } from '../utils/errors';

interface Bucket {
  count: number;
  resetAt: number;
}

interface RateLimitOptions {
  windowMs: number;
  max: number;
  code?: string;
  message?: string;
  /** Kunci pembatas; default: IP klien. */
  keyFn?: (req: Request) => string;
}

/**
 * Pembatas laju sederhana tanpa dependensi.
 * CATATAN PENTING: di Vercel (serverless) memori tiap instance terpisah, jadi pembatas ini
 * hanya menahan lonjakan per-instance. Perlindungan brute force yang sebenarnya untuk login
 * adalah penguncian akun berbasis database (lihat auth.service.ts). Untuk pembatasan global
 * tambahkan aturan rate limit di Vercel Firewall.
 */
export function createRateLimiter(options: RateLimitOptions) {
  const buckets = new Map<string, Bucket>();
  const { windowMs, max } = options;

  function sweep(now: number) {
    if (buckets.size < 5000) return;
    for (const [key, bucket] of buckets) {
      if (bucket.resetAt <= now) buckets.delete(key);
    }
    if (buckets.size >= 5000) buckets.clear();
  }

  return (req: Request, res: Response, next: NextFunction) => {
    const now = Date.now();
    sweep(now);

    const key = options.keyFn ? options.keyFn(req) : req.ip || 'unknown';
    let bucket = buckets.get(key);
    if (!bucket || bucket.resetAt <= now) {
      bucket = { count: 0, resetAt: now + windowMs };
      buckets.set(key, bucket);
    }
    bucket.count += 1;

    if (bucket.count > max) {
      const retryAfterSec = Math.max(1, Math.ceil((bucket.resetAt - now) / 1000));
      res.setHeader('Retry-After', String(retryAfterSec));
      return next(
        new AppError(
          429,
          options.code ?? 'TOO_MANY_REQUESTS',
          options.message ?? 'Terlalu banyak permintaan. Coba lagi beberapa saat lagi.'
        )
      );
    }
    return next();
  };
}

// Login: pisahkan pembatas per (IP + username) agar ratusan siswa di Wi-Fi sekolah (1 IP NAT)
// tidak saling memblokir, sambil tetap menjaga batas brute force per akun & burst per IP.
const loginPerAccountLimiter = createRateLimiter({
  windowMs: 10 * 60 * 1000,
  max: 15,
  code: 'TOO_MANY_LOGIN_ATTEMPTS',
  message: 'Terlalu banyak percobaan login untuk akun ini. Coba lagi dalam beberapa menit.',
  keyFn: (req) => {
    const rawUser =
      typeof (req.body as { username?: unknown } | undefined)?.username === 'string'
        ? (req.body as { username: string }).username.trim().toLowerCase()
        : '';
    return `${req.ip || 'unknown'}:${rawUser || '_'}`;
  },
});

const LOGIN_IP_BURST_MAX = Math.max(
  100,
  Number.parseInt(process.env.LOGIN_IP_BURST_MAX ?? '2000', 10) || 2000
);

const loginPerIpBurstLimiter = createRateLimiter({
  windowMs: 10 * 60 * 1000,
  max: LOGIN_IP_BURST_MAX,
  code: 'TOO_MANY_LOGIN_ATTEMPTS',
  message: 'Terlalu banyak percobaan login dari jaringan ini. Coba lagi dalam beberapa menit.',
});

export function loginRateLimiter(req: Request, res: Response, next: NextFunction) {
  loginPerIpBurstLimiter(req, res, (err) => {
    if (err) return next(err);
    return loginPerAccountLimiter(req, res, next);
  });
}

// Permintaan URL unggah: 20 / 10 menit / murid (cegah penyalahgunaan kuota storage).
export const uploadRateLimiter = createRateLimiter({
  windowMs: 10 * 60 * 1000,
  max: 20,
  code: 'TOO_MANY_UPLOADS',
  message: 'Terlalu banyak permintaan unggah. Coba lagi beberapa menit lagi.',
  keyFn: (req) => `u:${req.user?.penggunaId ?? req.ip}`,
});
