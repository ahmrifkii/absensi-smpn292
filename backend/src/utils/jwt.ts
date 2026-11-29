import jwt, { SignOptions } from 'jsonwebtoken';
import { Role } from '@prisma/client';
import { env } from '../config/env';

export interface AccessTokenPayload {
  sub: number;
  role: Role;
  username: string;
  /** Versi token: dinaikkan saat password diganti/direset/akun dinonaktifkan (revoke semua sesi lama). */
  tv: number;
  /** ID perangkat yang terikat (hanya ada jika murid login dari aplikasi Android). */
  did?: string;
}

const ALGORITHM = 'HS256' as const;
const ISSUER = 'absensi-smpn292';

export function signAccessToken(payload: AccessTokenPayload): string {
  const options: SignOptions = {
    algorithm: ALGORITHM,
    issuer: ISSUER,
    expiresIn: (payload.role === Role.SISWA
      ? env.jwtExpiresIn
      : env.jwtExpiresInStaff) as SignOptions['expiresIn'],
  };
  return jwt.sign(payload, env.jwtSecret, options);
}

export function verifyAccessToken(token: string): AccessTokenPayload {
  const decoded = jwt.verify(token, env.jwtSecret, {
    algorithms: [ALGORITHM],
    issuer: ISSUER,
  }) as unknown as {
    sub: number | string;
    role: Role;
    username: string;
    tv?: number;
    did?: string;
  };
  return {
    sub: Number(decoded.sub),
    role: decoded.role,
    username: decoded.username,
    tv: Number(decoded.tv ?? -1),
    did: decoded.did,
  };
}
