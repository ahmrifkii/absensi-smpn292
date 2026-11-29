import test from 'node:test';
import assert from 'node:assert/strict';
import { TtlCache } from '../src/utils/cache';
import { validateGpsSubmission } from '../src/utils/geo';
import { loginRateLimiter } from '../src/middlewares/rate-limit.middleware';
import { AppError } from '../src/utils/errors';
import { detectFileMimeFromBytes } from '../src/config/supabase';

test('TtlCache: hit, kadaluarsa TTL, batas maxEntries, delete, dan singleflight deduplication', async () => {
  const cache = new TtlCache<number>(2);
  cache.set('a', 1, 100);
  cache.set('b', 2, 100);
  assert.equal(cache.get('a'), 1);
  assert.equal(cache.get('b'), 2);

  // Evict entri tertua ('a') saat menambah entri ke-3
  cache.set('c', 3, 100);
  assert.equal(cache.get('a'), undefined);
  assert.equal(cache.get('b'), 2);
  assert.equal(cache.get('c'), 3);

  cache.delete('b');
  assert.equal(cache.get('b'), undefined);

  // TTL expiry
  cache.set('short', 99, 30);
  assert.equal(cache.get('short'), 99);
  await new Promise((r) => setTimeout(r, 45));
  assert.equal(cache.get('short'), undefined);

  // Singleflight: 50 pemanggil bersamaan hanya menjalankan loader 1 kali
  let loaderCalls = 0;
  const results = await Promise.all(
    Array.from({ length: 50 }, () =>
      cache.getOrLoad('hot-key', 500, async () => {
        loaderCalls += 1;
        await new Promise((r) => setTimeout(r, 15));
        return 777;
      })
    )
  );
  assert.equal(loaderCalls, 1);
  assert.ok(results.every((v) => v === 777));
});

test('validateGpsSubmission: menolak (0, 0) Null Island dan koordinat NaN tanpa membocorkan angka (BR-05)', () => {
  const schoolLat = -6.1539;
  const schoolLng = 106.7318;

  const nullIsland = validateGpsSubmission({
    lat: 0,
    lng: 0,
    akurasi: 10,
    isMocked: false,
    schoolLat,
    schoolLng,
    radiusMeter: 70,
    ambangAkurasiGps: 50,
  });
  assert.equal(nullIsland.valid, false);
  assert.equal(nullIsland.reasonCode, 'INVALID_GPS_COORDINATES');
  assert.equal(/\d/.test(nullIsland.userMessage), false);

  const nanCoord = validateGpsSubmission({
    lat: Number.NaN,
    lng: schoolLng,
    akurasi: 10,
    isMocked: false,
    schoolLat,
    schoolLng,
    radiusMeter: 70,
    ambangAkurasiGps: 50,
  });
  assert.equal(nanCoord.valid, false);
  assert.equal(nanCoord.reasonCode, 'INVALID_GPS_COORDINATES');
  assert.equal(/\d/.test(nanCoord.userMessage), false);

  const valid = validateGpsSubmission({
    lat: -6.154,
    lng: 106.73185,
    akurasi: 15,
    isMocked: false,
    schoolLat,
    schoolLng,
    radiusMeter: 70,
    ambangAkurasiGps: 50,
  });
  assert.equal(valid.valid, true);
  assert.equal(valid.reasonCode, 'OK');
});

test('loginRateLimiter: memblokir percobaan ke-16 per akun namun mengizinkan 40+ siswa berbeda di 1 Wi-Fi sekolah', () => {
  const callLogin = (ip: string, username: string) => {
    let captured: unknown = null;
    const req = { ip, body: { username } };
    const res = { setHeader: () => undefined };
    loginRateLimiter(req as never, res as never, (err?: unknown) => {
      captured = err ?? null;
    });
    return captured;
  };

  // 45 siswa berbeda dari 1 IP NAT Wi-Fi sekolah harus tetap lolos
  for (let i = 1; i <= 45; i++) {
    assert.equal(callLogin('203.0.113.10', `siswa_wifi_${i}`), null);
  }

  // 15 percobaan pada akun yang sama dari IP sama lolos, ke-16 diblokir 429
  for (let i = 1; i <= 15; i++) {
    assert.equal(callLogin('203.0.113.99', 'target.akun'), null);
  }
  const blocked = callLogin('203.0.113.99', 'TARGET.AKUN');
  assert.ok(blocked instanceof AppError && blocked.statusCode === 429);

  // 1.000 siswa berbeda di belakang 1 IP NAT Wi-Fi sekolah harus tetap lolos
  for (let i = 1; i <= 1000; i++) {
    assert.equal(callLogin('203.0.113.50', `nat_siswa_${i}`), null);
  }
});

test('TtlCache: mencegah stale write setelah clear() atau delete() saat loader in-flight', async () => {
  const cache = new TtlCache<string>(10);

  const p1 = cache.getOrLoad('cfg', 1000, async () => {
    await new Promise((r) => setTimeout(r, 25));
    return 'stale-value';
  });
  cache.clear();
  const resolved1 = await p1;
  assert.equal(resolved1, 'stale-value');
  assert.equal(cache.get('cfg'), undefined);

  const p2 = cache.getOrLoad('user-1', 1000, async () => {
    await new Promise((r) => setTimeout(r, 25));
    return 'old-role';
  });
  cache.delete('user-1');
  const resolved2 = await p2;
  assert.equal(resolved2, 'old-role');
  assert.equal(cache.get('user-1'), undefined);
});

test('detectFileMimeFromBytes: memvalidasi magic bytes JPEG, PNG, WebP, PDF dan menolak payload asing', () => {
  assert.equal(detectFileMimeFromBytes(new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00])), 'image/jpeg');
  assert.equal(
    detectFileMimeFromBytes(new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00])),
    'image/png'
  );
  assert.equal(
    detectFileMimeFromBytes(
      new Uint8Array([0x52, 0x49, 0x46, 0x46, 0x24, 0x00, 0x00, 0x00, 0x57, 0x45, 0x42, 0x50])
    ),
    'image/webp'
  );
  assert.equal(
    detectFileMimeFromBytes(new Uint8Array([0x25, 0x50, 0x44, 0x46, 0x2d, 0x31, 0x2e, 0x34])),
    'application/pdf'
  );
  assert.equal(detectFileMimeFromBytes(Buffer.from('<svg><script>alert(1)</script></svg>')), null);
  assert.equal(detectFileMimeFromBytes(new Uint8Array([0x4d, 0x5a, 0x90, 0x00])), null);
});
