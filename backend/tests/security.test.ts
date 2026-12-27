import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import jwt from 'jsonwebtoken';
import { Role } from '@prisma/client';
import {
  checkPasswordPolicy,
  generateTempPassword,
  safeEqual,
  sanitizeFileName,
} from '../src/utils/security';
import { createRateLimiter } from '../src/middlewares/rate-limit.middleware';
import { signAccessToken, verifyAccessToken } from '../src/utils/jwt';
import { env } from '../src/config/env';
import { parseCsv } from '../scripts/csv';
import { AppError } from '../src/utils/errors';

test('Kebijakan password menolak password bawaan, terlalu pendek, tanpa angka, atau sama dengan username', () => {
  assert.equal(checkPasswordPolicy('smpn292@2026').ok, false); // password demo lama
  assert.equal(checkPasswordPolicy('abc123').ok, false); // < 8
  assert.equal(checkPasswordPolicy('hanyahuruf').ok, false); // tanpa angka
  assert.equal(checkPasswordPolicy('budi12345', 'budi12345').ok, false); // sama dengan username
  assert.equal(checkPasswordPolicy('Kucing7Terbang').ok, true);
});

test('Password sementara acak: panjang benar, memuat huruf & angka, tidak berulang', () => {
  const seen = new Set<string>();
  for (let i = 0; i < 200; i++) {
    const p = generateTempPassword();
    assert.equal(p.length, 10);
    assert.match(p, /[A-Za-z]/);
    assert.match(p, /\d/);
    assert.doesNotMatch(p, /[0OlI1]/); // tanpa karakter ambigu
    seen.add(p);
  }
  assert.equal(seen.size, 200);
});

test('safeEqual & sanitizeFileName', () => {
  assert.equal(safeEqual('Bearer abc', 'Bearer abc'), true);
  assert.equal(safeEqual('Bearer abc', 'Bearer abd'), false);
  assert.equal(safeEqual('a', 'panjang-berbeda'), false);
  assert.equal(sanitizeFileName('Absensi_VII A_2026-11-01.xlsx'), 'Absensi_VII_A_2026-11-01.xlsx');
  assert.equal(sanitizeFileName('x"\r\nSet-Cookie: a=b'), 'x_Set-Cookie_a_b');
  assert.equal(sanitizeFileName('///'), 'file');
});

test('Rate limiter memblokir setelah melewati batas dan pulih setelah jendela waktu', () => {
  const limiter = createRateLimiter({ windowMs: 50, max: 2, keyFn: () => 'k' });
  const run = () => {
    let captured: unknown = null;
    const res = { setHeader: () => undefined };
    limiter({} as never, res as never, (err?: unknown) => {
      captured = err ?? null;
    });
    return captured;
  };
  assert.equal(run(), null);
  assert.equal(run(), null);
  const blocked = run();
  assert.ok(blocked instanceof AppError && blocked.statusCode === 429);
  return new Promise<void>((resolve) =>
    setTimeout(() => {
      assert.equal(run(), null);
      resolve();
    }, 70)
  );
});

test('JWT: membawa tv & did, kedaluwarsa murid vs staf berbeda, menolak algoritma/secret lain', () => {
  const tokenSiswa = signAccessToken({ sub: 7, role: Role.SISWA, username: 'a', tv: 3, did: 'dev-1' });
  const p = verifyAccessToken(tokenSiswa);
  assert.equal(p.sub, 7);
  assert.equal(p.tv, 3);
  assert.equal(p.did, 'dev-1');

  const expSiswa = (jwt.decode(tokenSiswa) as { exp: number; iat: number });
  const tokenStaf = signAccessToken({ sub: 1, role: Role.OPERATOR, username: 'op', tv: 0 });
  const expStaf = (jwt.decode(tokenStaf) as { exp: number; iat: number });
  assert.ok(expStaf.exp - expStaf.iat < expSiswa.exp - expSiswa.iat);

  const forgedOtherSecret = jwt.sign({ sub: 1, role: 'OPERATOR', username: 'x', tv: 0 }, 'bukan-secret-asli', {
    algorithm: 'HS256',
    issuer: 'absensi-smpn292',
  });
  assert.throws(() => verifyAccessToken(forgedOtherSecret));

  const noneAlg = `${Buffer.from('{"alg":"none","typ":"JWT"}').toString('base64url')}.${Buffer.from(
    '{"sub":1,"role":"OPERATOR","username":"x","tv":0,"iss":"absensi-smpn292"}'
  ).toString('base64url')}.`;
  assert.throws(() => verifyAccessToken(noneAlg));

  // token tanpa klaim tv (token lama) tidak akan pernah cocok dengan tokenVersion DB (>= 0)
  const legacy = jwt.sign({ sub: 1, role: 'OPERATOR', username: 'x' }, env.jwtSecret, {
    algorithm: 'HS256',
    issuer: 'absensi-smpn292',
  });
  assert.equal(verifyAccessToken(legacy).tv, -1);
});

test('Production menolak start tanpa JWT_SECRET/CRON_SECRET kuat atau memakai nilai placeholder', () => {
  const run = (envOverride: Record<string, string>) =>
    spawnSync(
      process.execPath,
      ['--import', 'tsx', '-e', "import('./src/config/env.ts').then(()=>console.log('LOADED'))"],
      { env: { PATH: process.env.PATH ?? '', ...envOverride }, encoding: 'utf-8' }
    );

  const noSecret = run({ NODE_ENV: 'production' });
  assert.notEqual(noSecret.status, 0);
  assert.match(noSecret.stderr, /JWT_SECRET wajib/);

  const placeholder = run({
    NODE_ENV: 'production',
    JWT_SECRET: 'ganti-dengan-minimal-32-karakter-rahasia-yang-kuat',
    CRON_SECRET: 'x'.repeat(40),
  });
  assert.notEqual(placeholder.status, 0);

  const good = run({
    NODE_ENV: 'production',
    JWT_SECRET: 'a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8',
    CRON_SECRET: 'k9j8h7g6f5d4s3a2p1o0i9u8y7t6r5e4',
  });
  assert.equal(good.status, 0, good.stderr);
  assert.match(good.stdout, /LOADED/);
});

test('Parser CSV impor siswa: kutip, koma di dalam kutip, BOM, baris kosong', () => {
  const rows = parseCsv('\uFEFFnama,kelas,jabatan\r\n"Putri, Ayu",VII A,Siswa\n\n"Dimas ""DJ""",VII B,Siswa\n');
  assert.deepEqual(rows, [
    ['nama', 'kelas', 'jabatan'],
    ['Putri, Ayu', 'VII A', 'Siswa'],
    ['Dimas "DJ"', 'VII B', 'Siswa'],
  ]);
});
