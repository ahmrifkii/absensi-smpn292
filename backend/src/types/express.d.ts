import { Role } from '@prisma/client';

export interface AuthUserContext {
  penggunaId: number;
  nama: string;
  username: string;
  role: Role;
  siswaId?: number;
  nis?: string;
  siswaKelasId?: number;
  waliKelasId?: number;
  waliKelasKelasId?: number;
  adminKelasIds: number[];
  /** ID perangkat dari klaim token (diverifikasi saat login). Kosong jika login dari web. */
  deviceId?: string;
  /** ID perangkat terikat pada profil siswa saat ini (untuk fast-path absen GPS). */
  siswaDeviceId?: string | null;
}

declare global {
  namespace Express {
    interface Request {
      user?: AuthUserContext;
    }
  }
}

export {};
