import 'dotenv/config';
import bcrypt from 'bcryptjs';
import {
  MetodeAbsensi,
  PrismaClient,
  Role,
  StatusAbsensi,
  StatusPengajuan,
  SumberStatus,
} from '@prisma/client';
import { getWibParts } from '../src/utils/time';

const prisma = new PrismaClient();

function addDaysUtc(baseUtc: Date, offsetDays: number): Date {
  const d = new Date(baseUtc.getTime());
  d.setUTCDate(d.getUTCDate() + offsetDays);
  return d;
}

function makeWibTimeOnDate(baseDateUtc: Date, hourWib: number, minuteWib: number): Date {
  // WIB = UTC+7 -> UTC = baseDateUtc + (hourWib - 7) jam
  return new Date(baseDateUtc.getTime() + (hourWib - 7) * 3600_000 + minuteWib * 60_000);
}

async function main() {
  // AUDIT FIX (KRITIS): seed ini hanya untuk DEMO/uji. Password tidak lagi ditanam di kode:
  // wajib diberikan lewat SEED_DEFAULT_PASSWORD, dan seed selalu ditolak di production
  // tanpa pengecualian env var. Untuk production gunakan: npm run create:operator
  if (process.env.NODE_ENV === 'production') {
    throw new Error('Seed demo ditolak di production. Pakai "npm run create:operator" untuk akun pertama.');
  }
  const seedPassword = process.env.SEED_DEFAULT_PASSWORD ?? '';
  if (seedPassword.length < 8) {
    throw new Error('Set SEED_DEFAULT_PASSWORD (minimal 8 karakter) sebelum menjalankan seed demo.');
  }
  const defaultPassword = await bcrypt.hash(seedPassword, 10);

  // 1. Konfigurasi Sekolah SMPN 292 Jakarta Barat
  await prisma.konfigurasiSekolah.upsert({
    where: { id: 1 },
    update: {
      namaSekolah: 'SMP Negeri 292 Jakarta Barat',
    },
    create: {
      id: 1,
      namaSekolah: 'SMP Negeri 292 Jakarta Barat',
      latSekolah: -6.1539,
      lngSekolah: 106.7318,
      radiusMeter: 70,
      batasHadir: '06:30:00',
      batasAlpa: '07:00:00',
      batasPengajuan: '07:30:00',
      ambangAkurasiGPS: 50,
      retensiGPSBulan: 1,
      retensiFotoBulan: 3,
    },
  });

  // 2. Stakeholder Operator, Kepala Sekolah, Wakil Kepala Sekolah, Admin Verifikator
  const fixedUsers = [
    {
      username: 'operator1',
      nama: 'Operator Utama SMPN 292',
      role: Role.OPERATOR,
    },
    {
      username: 'operator2',
      nama: 'Operator Tata Usaha SMPN 292',
      role: Role.OPERATOR,
    },
    {
      username: 'kepsek',
      nama: 'Drs. H. Ahmad Fauzi, M.Pd.',
      role: Role.KEPALA_SEKOLAH,
    },
    {
      username: 'wakasek',
      nama: 'Dra. Ratna Kusuma',
      role: Role.WAKIL_KEPALA_SEKOLAH,
    },
    {
      username: 'admin_piket_1',
      nama: 'Siti Rahma (Admin Piket 1)',
      role: Role.ADMIN,
    },
    {
      username: 'admin_piket_2',
      nama: 'Rizky Pratama (Admin Piket 2)',
      role: Role.ADMIN,
    },
  ];

  const userByUsername = new Map<string, number>();
  for (const u of fixedUsers) {
    const created = await prisma.pengguna.upsert({
      where: { username: u.username },
      update: { nama: u.nama, role: u.role },
      create: {
        nama: u.nama,
        username: u.username,
        passwordHash: defaultPassword,
        mustChangePassword: true,
        role: u.role,
      },
    });
    userByUsername.set(u.username, created.id);
  }

  // 3. 6 Kelas (VII A - IX B) & 6 Wali Kelas (NIP unik untuk multi-ID login)
  const kelasDefs = [
    {
      namaKelas: 'VII A',
      nip: '198501012010011001',
      waliUsername: 'wali_7a',
      waliNama: 'Ibu Rina Sari, S.Pd.',
      siswaList: [
        { username: 'aditya.pratama', nama: 'Aditya Pratama', nis: '292001' },
        { username: 'siswa_7a_2', nama: 'Nadia Putri', nis: '292002' },
        { username: 'siswa_7a_3', nama: 'Fajar Ramadhan', nis: '292003' },
      ],
    },
    {
      namaKelas: 'VII B',
      nip: '198502022010011002',
      waliUsername: 'wali_7b',
      waliNama: 'Bapak Hendra Wijaya, S.Pd.',
      siswaList: [
        { username: 'siswa_7b_1', nama: 'Bima Sakti', nis: '292004' },
        { username: 'siswa_7b_2', nama: 'Citra Kirana', nis: '292005' },
        { username: 'siswa_7b_3', nama: 'Dimas Pratama', nis: '292006' },
      ],
    },
    {
      namaKelas: 'VIII A',
      nip: '198603032011011003',
      waliUsername: 'wali_8a',
      waliNama: 'Ibu Dewi Lestari, S.Pd.',
      siswaList: [
        { username: 'siswa_8a_1', nama: 'Eka Wulandari', nis: '292007' },
        { username: 'siswa_8a_2', nama: 'Farhan Hakim', nis: '292008' },
        { username: 'siswa_8a_3', nama: 'Gita Savitri', nis: '292009' },
      ],
    },
    {
      namaKelas: 'VIII B',
      nip: '198604042011011004',
      waliUsername: 'wali_8b',
      waliNama: 'Bapak Agus Santoso, S.Pd.',
      siswaList: [
        { username: 'siswa_8b_1', nama: 'Hana Pertiwi', nis: '292010' },
        { username: 'siswa_8b_2', nama: 'Ilham Maulana', nis: '292011' },
        { username: 'siswa_8b_3', nama: 'Jihan Aulia', nis: '292012' },
      ],
    },
    {
      namaKelas: 'IX A',
      nip: '198705052012011005',
      waliUsername: 'wali_9a',
      waliNama: 'Ibu Fitri Handayani, S.Pd.',
      siswaList: [
        { username: 'siswa_9a_1', nama: 'Kevin Wijaya', nis: '292013' },
        { username: 'siswa_9a_2', nama: 'Laila Nuraini', nis: '292014' },
        { username: 'siswa_9a_3', nama: 'Muhammad Rizki', nis: '292015' },
      ],
    },
    {
      namaKelas: 'IX B',
      nip: '198706062012011006',
      waliUsername: 'wali_9b',
      waliNama: 'Bapak Budi Prasetyo, S.Pd.',
      siswaList: [
        { username: 'siswa_9b_1', nama: 'Nabila Azzahra', nis: '292016' },
        { username: 'siswa_9b_2', nama: 'Oscar Saputra', nis: '292017' },
        { username: 'siswa_9b_3', nama: 'Putri Maharani', nis: '292018' },
      ],
    },
  ];

  const kelasMap = new Map<string, number>();
  const siswaMap = new Map<string, number>();

  for (const def of kelasDefs) {
    const penggunaWali = await prisma.pengguna.upsert({
      where: { username: def.waliUsername },
      update: { nama: def.waliNama },
      create: {
        nama: def.waliNama,
        username: def.waliUsername,
        passwordHash: defaultPassword,
        mustChangePassword: true,
        role: Role.WALI_KELAS,
      },
    });
    userByUsername.set(def.waliUsername, penggunaWali.id);

    const wali = await prisma.waliKelas.upsert({
      where: { penggunaId: penggunaWali.id },
      update: { nip: def.nip },
      create: {
        penggunaId: penggunaWali.id,
        nip: def.nip,
      },
    });

    const kelas = await prisma.kelas.upsert({
      where: { namaKelas: def.namaKelas },
      update: { waliKelasId: wali.id },
      create: {
        namaKelas: def.namaKelas,
        waliKelasId: wali.id,
      },
    });
    kelasMap.set(def.namaKelas, kelas.id);

    for (const s of def.siswaList) {
      const penggunaSiswa = await prisma.pengguna.upsert({
        where: { username: s.username },
        update: { nama: s.nama },
        create: {
          nama: s.nama,
          username: s.username,
          passwordHash: defaultPassword,
        mustChangePassword: true,
          role: Role.SISWA,
        },
      });

      const siswa = await prisma.siswa.upsert({
        where: { penggunaId: penggunaSiswa.id },
        update: { nis: s.nis, kelasId: kelas.id },
        create: {
          penggunaId: penggunaSiswa.id,
          nis: s.nis,
          kelasId: kelas.id,
        },
      });
      siswaMap.set(s.username, siswa.id);
    }
  }

  // 4. Penugasan kelas untuk Admin Verifikator (BR-13)
  const admin1Id = userByUsername.get('admin_piket_1')!;
  const admin2Id = userByUsername.get('admin_piket_2')!;
  const admin1Kelas = ['VII A', 'VII B', 'VIII A'];
  const admin2Kelas = ['VIII B', 'IX A', 'IX B'];

  for (const namaKelas of admin1Kelas) {
    const kelasId = kelasMap.get(namaKelas)!;
    await prisma.adminPenugasanKelas.upsert({
      where: { adminPenggunaId_kelasId: { adminPenggunaId: admin1Id, kelasId } },
      update: {},
      create: { adminPenggunaId: admin1Id, kelasId },
    });
  }
  for (const namaKelas of admin2Kelas) {
    const kelasId = kelasMap.get(namaKelas)!;
    await prisma.adminPenugasanKelas.upsert({
      where: { adminPenggunaId_kelasId: { adminPenggunaId: admin2Id, kelasId } },
      update: {},
      create: { adminPenggunaId: admin2Id, kelasId },
    });
  }

  // 5. Data demo idempoten untuk pratinjau langsung
  const todayUtc = getWibParts(new Date()).dateUtc;
  const yesterdayUtc = addDaysUtc(todayUtc, -1);
  const twoDaysAgoUtc = addDaysUtc(todayUtc, -2);

  const adityaId = siswaMap.get('aditya.pratama')!;
  const nadiaId = siswaMap.get('siswa_7a_2')!;
  const fajarId = siswaMap.get('siswa_7a_3')!;
  const hanaId = siswaMap.get('siswa_8b_1')!;
  const wali7aUserId = userByUsername.get('wali_7a')!;

  // Riwayat Aditya kemarin (HADIR via GPS)
  const adityaYesterday = await prisma.absensi.upsert({
    where: { siswaId_tanggal: { siswaId: adityaId, tanggal: yesterdayUtc } },
    update: {},
    create: {
      siswaId: adityaId,
      tanggal: yesterdayUtc,
      jamAbsen: makeWibTimeOnDate(yesterdayUtc, 6, 22),
      status: StatusAbsensi.HADIR,
      sumberStatus: SumberStatus.ABSEN_SISWA,
      metode: MetodeAbsensi.GPS,
      lokasiValid: true,
      jarakMeter: 12.4,
      kunciPermintaan: 'seed-aditya-yesterday',
    },
  });

  await prisma.lokasiGPS.upsert({
    where: { absensiId: adityaYesterday.id },
    update: {},
    create: {
      absensiId: adityaYesterday.id,
      latitude: -6.15395,
      longitude: 106.73182,
      akurasi: 12,
      isMocked: false,
      waktuCatat: makeWibTimeOnDate(yesterdayUtc, 6, 22),
    },
  });

  // Riwayat Aditya 2 hari lalu (TELAT via Foto Alternatif Disetujui)
  const adityaTwoDays = await prisma.absensi.upsert({
    where: { siswaId_tanggal: { siswaId: adityaId, tanggal: twoDaysAgoUtc } },
    update: {},
    create: {
      siswaId: adityaId,
      tanggal: twoDaysAgoUtc,
      jamAbsen: makeWibTimeOnDate(twoDaysAgoUtc, 6, 41),
      status: StatusAbsensi.TELAT,
      sumberStatus: SumberStatus.FOTO_DISETUJUI,
      metode: MetodeAbsensi.FOTO_ALTERNATIF,
      lokasiValid: false,
      kunciPermintaan: 'seed-aditya-twodays',
    },
  });

  await prisma.pengajuanFoto.upsert({
    where: { kunciPermintaan: 'seed-foto-aditya-twodays' },
    update: {},
    create: {
      siswaId: adityaId,
      absensiId: adityaTwoDays.id,
      fotoPath: 'demo/aditya-wajah.jpg',
      alasan: 'GPS gagal membaca lokasi meskipun saya berada di sekolah.',
      waktuPengajuan: makeWibTimeOnDate(twoDaysAgoUtc, 6, 41),
      status: StatusPengajuan.APPROVED,
      pemeriksaId: wali7aUserId,
      waktuKeputusan: makeWibTimeOnDate(twoDaysAgoUtc, 7, 40),
      catatanKeputusan: 'Disetujui sesuai foto wajah di area gerbang sekolah.',
      kunciPermintaan: 'seed-foto-aditya-twodays',
    },
  });

  // Nadia Putri hari ini HADIR via GPS -> langsung muncul di Portal Web Operator Data Lokasi GPS
  const nadiaToday = await prisma.absensi.upsert({
    where: { siswaId_tanggal: { siswaId: nadiaId, tanggal: todayUtc } },
    update: {},
    create: {
      siswaId: nadiaId,
      tanggal: todayUtc,
      jamAbsen: makeWibTimeOnDate(todayUtc, 6, 25),
      status: StatusAbsensi.HADIR,
      sumberStatus: SumberStatus.ABSEN_SISWA,
      metode: MetodeAbsensi.GPS,
      lokasiValid: true,
      jarakMeter: 8.7,
      kunciPermintaan: 'seed-nadia-today',
    },
  });

  await prisma.lokasiGPS.upsert({
    where: { absensiId: nadiaToday.id },
    update: {},
    create: {
      absensiId: nadiaToday.id,
      latitude: -6.15392,
      longitude: 106.73184,
      akurasi: 14,
      isMocked: false,
      waktuCatat: makeWibTimeOnDate(todayUtc, 6, 25),
    },
  });

  // Fajar Ramadhan (VII A) -> antrean PENDING untuk wali_7a & admin_piket_1
  const fajarToday = await prisma.absensi.upsert({
    where: { siswaId_tanggal: { siswaId: fajarId, tanggal: todayUtc } },
    update: {},
    create: {
      siswaId: fajarId,
      tanggal: todayUtc,
      status: StatusAbsensi.BELUM_ABSEN,
    },
  });

  await prisma.pengajuanFoto.upsert({
    where: { kunciPermintaan: 'seed-demo-foto-7a-3' },
    update: {},
    create: {
      siswaId: fajarId,
      absensiId: fajarToday.id,
      fotoPath: 'demo/fajar-wajah.jpg',
      alasan: 'GPS gagal membaca lokasi meskipun saya berada di sekolah.',
      waktuPengajuan: makeWibTimeOnDate(todayUtc, 6, 25),
      status: StatusPengajuan.PENDING,
      kunciPermintaan: 'seed-demo-foto-7a-3',
    },
  });

  // Hana Pertiwi (VIII B) -> antrean PENDING untuk wali_8b & admin_piket_2
  const hanaToday = await prisma.absensi.upsert({
    where: { siswaId_tanggal: { siswaId: hanaId, tanggal: todayUtc } },
    update: {},
    create: {
      siswaId: hanaId,
      tanggal: todayUtc,
      status: StatusAbsensi.BELUM_ABSEN,
    },
  });

  await prisma.pengajuanFoto.upsert({
    where: { kunciPermintaan: 'seed-demo-foto-8b-1' },
    update: {},
    create: {
      siswaId: hanaId,
      absensiId: hanaToday.id,
      fotoPath: 'demo/hana-wajah.jpg',
      alasan: 'Sinyal GPS di kelas VIII B tidak terdeteksi.',
      waktuPengajuan: makeWibTimeOnDate(todayUtc, 6, 27),
      status: StatusPengajuan.PENDING,
      kunciPermintaan: 'seed-demo-foto-8b-1',
    },
  });

  console.log('Seed DEMO SMPN 292 selesai. Semua akun wajib ganti password saat login pertama.');
}

main()
  .catch((error) => {
    console.error('Seed gagal:', error);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
