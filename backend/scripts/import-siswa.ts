import 'dotenv/config';
import fs from 'fs';
import bcrypt from 'bcryptjs';
import { PrismaClient, Role } from '@prisma/client';
import { generateTempPassword } from '../src/utils/security';
import { parseCsv } from './csv';

/**
 * Impor massal siswa dari CSV (jalankan dari laptop/PC admin, BUKAN lewat endpoint serverless
 * karena hashing bcrypt ratusan akun melebihi batas waktu fungsi).
 *
 *   npm run import:siswa -- data-siswa.csv            (uji coba / dry-run, tidak menulis DB)
 *   npm run import:siswa -- data-siswa.csv --commit   (tulis ke database)
 *
 * Format CSV (baris pertama = header): username,nama,kelas
 *   - kelas harus sudah ada (nama persis, mis. "VII A")
 *
 * Hasil: kartu-login.csv berisi password sementara acak per siswa (cetak, bagikan, lalu HAPUS file).
 * Setiap siswa wajib ganti password saat login pertama.
 */
const prisma = new PrismaClient();

async function main() {
  const file = process.argv[2];
  const commit = process.argv.includes('--commit');
  if (!file) throw new Error('Pemakaian: npm run import:siswa -- <file.csv> [--commit]');

  const rows = parseCsv(fs.readFileSync(file, 'utf-8'));
  const [header, ...data] = rows;
  const idx = (name: string) => header.findIndex((h) => h.trim().toLowerCase() === name);
  const iNama = idx('nama');
  const iKelas = idx('kelas');
  const iUser = idx('username');
  if (iUser < 0 || iNama < 0 || iKelas < 0) {
    throw new Error('Header CSV harus memuat kolom: username, nama, kelas.');
  }

  const kelasList = await prisma.kelas.findMany();
  const kelasByName = new Map(kelasList.map((k) => [k.namaKelas.trim().toLowerCase(), k.id]));

  const errors: string[] = [];
  const seenUser = new Set<string>();
  const prepared: { nama: string; username: string; kelasId: number }[] = [];

  data.forEach((r, i) => {
    const line = i + 2;
    const nama = (r[iNama] ?? '').trim();
    const kelasName = (r[iKelas] ?? '').trim();
    const username = (r[iUser] ?? '').trim().toLowerCase();
    const kelasId = kelasByName.get(kelasName.toLowerCase());

    if (nama.length < 2) errors.push(`Baris ${line}: nama kosong.`);
    if (!kelasId) errors.push(`Baris ${line}: kelas "${kelasName}" belum ada di master kelas.`);
    if (!/^[a-z0-9._-]{3,32}$/.test(username)) errors.push(`Baris ${line}: username tidak valid.`);
    else if (seenUser.has(username)) errors.push(`Baris ${line}: username ${username} ganda di file.`);

    seenUser.add(username);
    if (kelasId) prepared.push({ nama, username, kelasId });
  });

  const existingUser = await prisma.pengguna.findMany({
    where: { username: { in: [...seenUser] } },
    select: { username: true },
  });
  existingUser.forEach((e) => errors.push(`Username ${e.username} sudah dipakai.`));

  if (errors.length > 0) {
    console.error(`Ditemukan ${errors.length} masalah, tidak ada data yang ditulis:`);
    errors.slice(0, 50).forEach((e) => console.error(' - ' + e));
    process.exitCode = 1;
    return;
  }

  console.log(`${prepared.length} siswa valid.`);
  if (!commit) {
    console.log('Dry-run selesai. Tambahkan --commit untuk menulis ke database.');
    return;
  }

  const cards: string[] = ['nama,kelas,username,password_sementara'];
  const kelasName = new Map(kelasList.map((k) => [k.id, k.namaKelas]));

  for (const item of prepared) {
    const password = generateTempPassword();
    const passwordHash = await bcrypt.hash(password, 10);
    await prisma.$transaction(async (tx) => {
      const pengguna = await tx.pengguna.create({
        data: {
          nama: item.nama,
          username: item.username,
          passwordHash,
          role: Role.SISWA,
          mustChangePassword: true,
        },
      });
      await tx.siswa.create({
        data: { penggunaId: pengguna.id, kelasId: item.kelasId },
      });
    });
    cards.push(
      [item.nama, kelasName.get(item.kelasId) ?? '', item.username, password]
        .map((v) => `"${v.replace(/"/g, '""')}"`)
        .join(',')
    );
  }

  fs.writeFileSync('kartu-login.csv', cards.join('\n') + '\n', { mode: 0o600 });
  console.log('Selesai. kartu-login.csv dibuat (berisi password sementara) -> cetak lalu HAPUS file tersebut.');
}

main()
  .catch((err) => {
    console.error(err instanceof Error ? err.message : err);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
