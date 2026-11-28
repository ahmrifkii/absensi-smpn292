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
}

declare global {
  namespace Express {
    interface Request {
      user?: AuthUserContext;
    }
  }
}

export {};
