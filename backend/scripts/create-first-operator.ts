import 'dotenv/config';
import bcrypt from 'bcryptjs';
import { PrismaClient, Role } from '@prisma/client';
import { checkPasswordPolicy, generateTempPassword } from '../src/utils/security';

/**
 * Membuat akun OPERATOR pertama untuk production (tanpa seed demo).
 *
 *   OPERATOR_USERNAME=operator.tu OPERATOR_NAMA="Nama Operator" npm run create:operator
 *   (opsional) OPERATOR_PASSWORD=...  -> jika kosong, dibuat password sementara acak
 *
 * Akun wajib ganti password saat login pertama. Password sementara hanya dicetak sekali di sini.
 */
const prisma = new PrismaClient();

async function main() {
  const username = (process.env.OPERATOR_USERNAME ?? '').trim();
  const nama = (process.env.OPERATOR_NAMA ?? '').trim();
  if (username.length < 3 || nama.length < 2) {
    throw new Error('Isi OPERATOR_USERNAME (min 3 karakter) dan OPERATOR_NAMA (min 2 karakter).');
  }

  const password = process.env.OPERATOR_PASSWORD || generateTempPassword(12);
  const policy = checkPasswordPolicy(password, username);
  if (!policy.ok) {
    throw new Error(policy.message);
  }

  const existing = await prisma.pengguna.findUnique({ where: { username } });
  if (existing) {
    throw new Error(`Username "${username}" sudah ada.`);
  }

  const created = await prisma.pengguna.create({
    data: {
      nama,
      username,
      role: Role.OPERATOR,
      passwordHash: await bcrypt.hash(password, 10),
      mustChangePassword: true,
    },
  });

  console.log('Operator dibuat.');
  console.log(`  username : ${created.username}`);
  console.log(`  password : ${password}   (SEMENTARA, wajib diganti saat login pertama)`);
}

main()
  .catch((err) => {
    console.error(err instanceof Error ? err.message : err);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
