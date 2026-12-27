import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import {
  Absensi,
  JenisKendala,
  JenisPengajuan,
  MetodeAbsensi,
  Prisma,
  Role,
  StatusAbsensi,
  StatusKendala,
  StatusPengajuan,
  SumberStatus,
} from '@prisma/client';
import app from '../src/app';
import { prisma } from '../src/config/prisma';
import { signAccessToken } from '../src/utils/jwt';
import { invalidateAuthCache } from '../src/middlewares/auth.middleware';
import {
  invalidateHariLiburCache,
  invalidateSchoolConfigCache,
} from '../src/services/shared-attendance.service';

interface MockUser {
  id: number;
  nama: string;
  username: string;
  role: Role;
  isActive: boolean;
  tokenVersion: number;
  mustChangePassword: boolean;
  siswa?: { id: number; kelasId: number; deviceId: string | null };
  waliKelas?: { id: number; kelas: { id: number } | null };
  adminPenugasan: Array<{ kelasId: number }>;
}

interface MockLokasiGps {
  id: number;
  absensiId: number | null;
  laporanKendalaId: number | null;
  latitude: number;
  longitude: number;
  akurasi: number;
  isMocked: boolean;
  waktuCatat: Date;
}

const SCHOOL_LAT = -6.1539;
const SCHOOL_LNG = 106.7318;
// ~15m dari titik sekolah (valid di dalam radius 70m)
const INSIDE_LAT = -6.1540;
const INSIDE_LNG = 106.73185;
// ~180m dari titik sekolah (di luar radius 70m)
const OUTSIDE_LAT = -6.1552;
const OUTSIDE_LNG = 106.7328;

test('Backend GPS E2E Experiment Suite (HTTP + Express + Auth + Service + Geo)', async (t) => {
  const server = http.createServer(app);
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  if (!address || typeof address === 'string') {
    throw new Error('Gagal memulai HTTP server uji.');
  }
  const baseUrl = `http://127.0.0.1:${address.port}`;

  // Stateful in-memory database backing the real Prisma singleton
  const state = {
    users: new Map<number, MockUser>(),
    siswaById: new Map<number, { id: number; penggunaId: number; kelasId: number; namaKelas: string; nama: string; deviceId: string | null }>(),
    absensiList: [] as Absensi[],
    lokasiList: [] as MockLokasiGps[],
    pengajuanFotoList: [] as Array<{ id: number; absensiId: number; status: StatusPengajuan; alasan: string; waktuPengajuan: Date; waktuKeputusan: Date | null; catatanKeputusan: string | null; pemeriksaNama: string | null }>,
    pengajuanList: [] as Array<{ id: number; absensiId: number; jenis: JenisPengajuan; status: StatusPengajuan; catatanKeputusan: string | null }>,
    kendalaList: [] as Array<{ id: number; siswaId: number; tanggal: Date; status: StatusKendala; jenisKendala: JenisKendala; waktuLapor: Date }>,
    hariLiburList: [] as Array<{ tanggal: Date; keterangan: string }>,
    config: {
      id: 1,
      namaSekolah: 'SMPN 292 Jakarta Barat',
      latSekolah: SCHOOL_LAT,
      lngSekolah: SCHOOL_LNG,
      radiusMeter: 70,
      batasHadir: '06:30:00',
      batasAlpa: '07:00:00',
      batasPengajuan: '07:30:00',
      ambangAkurasiGPS: 50,
      retensiGPSBulan: 1,
      retensiFotoBulan: 3,
      updatedAt: new Date('2026-11-01T00:00:00.000Z'),
    },
    metrics: {
      configDbCalls: 0,
      liburDbCalls: 0,
      txCalls: 0,
      authDbCalls: 0,
    },
    nextAbsensiId: 1,
    nextLokasiId: 1,
  };

  function dateKey(d: Date): string {
    return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, '0')}-${String(d.getUTCDate()).padStart(2, '0')}`;
  }

  function seedDefaultUsers(studentCount = 3) {
    state.users.clear();
    state.siswaById.clear();
    state.absensiList = [];
    state.lokasiList = [];
    state.pengajuanFotoList = [];
    state.pengajuanList = [];
    state.kendalaList = [];
    state.hariLiburList = [];
    state.config = {
      id: 1,
      namaSekolah: 'SMPN 292 Jakarta Barat',
      latSekolah: SCHOOL_LAT,
      lngSekolah: SCHOOL_LNG,
      radiusMeter: 70,
      batasHadir: '06:30:00',
      batasAlpa: '07:00:00',
      batasPengajuan: '07:30:00',
      ambangAkurasiGPS: 50,
      retensiGPSBulan: 1,
      retensiFotoBulan: 3,
      updatedAt: new Date('2026-11-01T00:00:00.000Z'),
    };
    state.metrics = { configDbCalls: 0, liburDbCalls: 0, txCalls: 0, authDbCalls: 0 };
    state.nextAbsensiId = 1;
    state.nextLokasiId = 1;
    invalidateSchoolConfigCache();
    invalidateHariLiburCache();

    // Operator (id 900)
    state.users.set(900, {
      id: 900,
      nama: 'Operator Sekolah',
      username: 'operator1',
      role: Role.OPERATOR,
      isActive: true,
      tokenVersion: 0,
      mustChangePassword: false,
      adminPenugasan: [],
    });
    invalidateAuthCache(900);

    // Wali Kelas VII A (id 901, kelasId 1)
    state.users.set(901, {
      id: 901,
      nama: 'Ibu Wali 7A',
      username: 'wali_7a',
      role: Role.WALI_KELAS,
      isActive: true,
      tokenVersion: 0,
      mustChangePassword: false,
      waliKelas: { id: 1, kelas: { id: 1 } },
      adminPenugasan: [],
    });
    invalidateAuthCache(901);

    for (let i = 1; i <= studentCount; i++) {
      const deviceId = `android-dev-${i}`;
      const nama = `Siswa Uji ${i}`;
      const kelasId = i === 2 ? 2 : 1;
      const namaKelas = kelasId === 1 ? 'VII A' : 'VII B';
      state.users.set(i, {
        id: i,
        nama,
        username: `siswa_${i}`,
        role: Role.SISWA,
        isActive: true,
        tokenVersion: 0,
        mustChangePassword: false,
        siswa: { id: i, kelasId, deviceId },
        adminPenugasan: [],
      });
      state.siswaById.set(i, {
        id: i,
        penggunaId: i,
        kelasId,
        namaKelas,
        nama,
        deviceId,
      });
      invalidateAuthCache(i);
    }
  }

  // Save original Prisma delegates and patch with in-memory test double
  const p = prisma as unknown as Record<string, unknown>;
  const originals = {
    pengguna: p.pengguna,
    siswa: p.siswa,
    absensi: p.absensi,
    lokasiGPS: p.lokasiGPS,
    konfigurasiSekolah: p.konfigurasiSekolah,
    hariLibur: p.hariLibur,
    laporanKendala: p.laporanKendala,
    $transaction: p.$transaction,
    $queryRaw: p.$queryRaw,
    $executeRaw: p.$executeRaw,
  };

  function makeAbsensiModel() {
    return {
      findUnique: async (args: { where: { kunciPermintaan?: string; siswaId_tanggal?: { siswaId: number; tanggal: Date } } }) => {
        let found: Absensi | undefined;
        if (args.where.kunciPermintaan) {
          found = state.absensiList.find((a) => a.kunciPermintaan === args.where.kunciPermintaan);
        } else if (args.where.siswaId_tanggal) {
          const dk = dateKey(args.where.siswaId_tanggal.tanggal);
          found = state.absensiList.find(
            (a) => a.siswaId === args.where.siswaId_tanggal!.siswaId && dateKey(a.tanggal) === dk
          );
        }
        if (!found) return null;
        return {
          ...found,
          pengajuanFoto: state.pengajuanFotoList
            .filter((pf) => pf.absensiId === found!.id)
            .map((pf) => ({ ...pf, pemeriksa: pf.pemeriksaNama ? { nama: pf.pemeriksaNama } : null })),
          pengajuan: state.pengajuanList.filter((pg) => pg.absensiId === found!.id),
        };
      },
      update: async (args: {
        where: { id: number };
        data: Partial<Absensi> & {
          lokasiGps?: { create: Omit<MockLokasiGps, 'id' | 'absensiId' | 'laporanKendalaId'> };
        };
      }) => {
        const idx = state.absensiList.findIndex((a) => a.id === args.where.id);
        if (idx < 0) throw new Error('Absensi not found in mock');
        if (
          args.data.kunciPermintaan &&
          state.absensiList.some(
            (a) => a.id !== args.where.id && a.kunciPermintaan === args.data.kunciPermintaan
          )
        ) {
          throw new Prisma.PrismaClientKnownRequestError('Unique constraint failed', {
            code: 'P2002',
            clientVersion: '6.19.3',
          });
        }
        const { lokasiGps, ...fields } = args.data;
        const updated: Absensi = {
          ...state.absensiList[idx],
          ...fields,
          updatedAt: new Date(),
        };
        state.absensiList[idx] = updated;
        if (lokasiGps?.create) {
          state.lokasiList.push({
            id: state.nextLokasiId++,
            absensiId: updated.id,
            laporanKendalaId: null,
            ...lokasiGps.create,
          });
        }
        return updated;
      },
    };
  }

  function makeQueryRaw() {
    return async (strings: TemplateStringsArray, ...values: unknown[]) => {
      const sql = strings.join(' ');
      if (sql.includes('FROM absensi') && (sql.includes('FOR UPDATE') || sql.includes('FOR SHARE'))) {
        const siswaId = Number(values[0]);
        const dk = dateKey(values[1] as Date);
        const found = state.absensiList.find((a) => a.siswaId === siswaId && dateKey(a.tanggal) === dk);
        return found ? [{ ...found }] : [];
      }
      if (sql.includes('pendingFotoId')) {
        const nums = values.filter((v): v is number => typeof v === 'number');
        const dateVal = values.find((v): v is Date => v instanceof Date);
        const absensiId = nums[0];
        const siswaId = nums[nums.length - 1];
        const dk = dateKey(dateVal!);
        const pf = state.pengajuanFotoList.find(
          (x) => x.absensiId === absensiId && x.status === StatusPengajuan.PENDING
        );
        const pg = state.pengajuanList.find(
          (x) => x.absensiId === absensiId && x.status === StatusPengajuan.PENDING
        );
        const lk = state.kendalaList.find(
          (x) => x.siswaId === siswaId && dateKey(x.tanggal) === dk && x.status === StatusKendala.BARU
        );
        return [
          {
            pendingFotoId: pf?.id ?? null,
            pendingPengajuanId: pg?.id ?? null,
            baruKendalaId: lk?.id ?? null,
          },
        ];
      }
      return [];
    };
  }

  function makeExecuteRaw() {
    return async (strings: TemplateStringsArray, ...values: unknown[]) => {
      const sql = strings.join(' ');
      if (sql.includes('INSERT INTO absensi')) {
        const tanggal = (values[0] instanceof Date ? values[0] : values[1]) as Date;
        const siswaId = Number(values[0] instanceof Date ? values[1] : values[0]);
        const dk = dateKey(tanggal);
        const exists = state.absensiList.some((a) => a.siswaId === siswaId && dateKey(a.tanggal) === dk);
        if (!exists) {
          const now = new Date();
          state.absensiList.push({
            id: state.nextAbsensiId++,
            siswaId,
            kelasId: state.siswaById.get(siswaId)?.kelasId ?? null,
            tanggal: new Date(tanggal.getTime()),
            jamAbsen: null,
            status: StatusAbsensi.BELUM_ABSEN,
            sumberStatus: null,
            metode: null,
            lokasiValid: null,
            jarakMeter: null,
            alasanPengganti: null,
            kunciPermintaan: null,
            laporanKendalaId: null,
            createdAt: now,
            updatedAt: now,
          });
          return 1;
        }
      }
      return 0;
    };
  }

  const absensiModel = makeAbsensiModel();
  const queryRawFn = makeQueryRaw();
  const executeRawFn = makeExecuteRaw();

  p.pengguna = {
    findUnique: async (args: { where: { id: number } }) => {
      state.metrics.authDbCalls += 1;
      const u = state.users.get(args.where.id);
      return u ? { ...u } : null;
    },
    update: async (args: {
      where: { id: number };
      data: { tokenVersion?: { increment: number }; fcmToken?: string | null };
    }) => {
      const u = state.users.get(args.where.id);
      if (!u) throw new Error('User not found in mock');
      if (args.data.tokenVersion && typeof args.data.tokenVersion.increment === 'number') {
        u.tokenVersion += args.data.tokenVersion.increment;
      }
      return { ...u };
    },
  };
  p.siswa = {
    findUnique: async (args: { where: { id: number } }) => {
      const s = state.siswaById.get(args.where.id);
      return s ? { deviceId: s.deviceId } : null;
    },
  };
  p.absensi = absensiModel;
  p.konfigurasiSekolah = {
    findUnique: async () => {
      state.metrics.configDbCalls += 1;
      return { ...state.config };
    },
  };
  p.hariLibur = {
    findUnique: async (args: { where: { tanggal: Date } }) => {
      state.metrics.liburDbCalls += 1;
      const dk = dateKey(args.where.tanggal);
      const found = state.hariLiburList.find((h) => dateKey(h.tanggal) === dk);
      return found ? { keterangan: found.keterangan } : null;
    },
  };
  p.laporanKendala = {
    findFirst: async (args: { where: { siswaId: number; tanggal: Date; status: StatusKendala } }) => {
      const dk = dateKey(args.where.tanggal);
      return (
        state.kendalaList.find(
          (k) =>
            k.siswaId === args.where.siswaId &&
            dateKey(k.tanggal) === dk &&
            k.status === args.where.status
        ) ?? null
      );
    },
  };
  p.lokasiGPS = {
    findUnique: async (args: { where: { id: number } }) => {
      const found = state.lokasiList.find((l) => l.id === args.where.id);
      return found ? { id: found.id, waktuCatat: found.waktuCatat } : null;
    },
    count: async (args: { where: { absensi: { tanggal: Date; siswa?: { kelasId?: number; id?: number } } } }) => {
      return filterLokasi(args.where).length;
    },
    findMany: async (args: {
      where: {
        absensi: { tanggal: Date; siswa?: { kelasId?: number; id?: number } };
        OR?: Array<{ waktuCatat?: { lt: Date } | Date; id?: { lt: number } }>;
      };
      take?: number;
    }) => {
      let list = filterLokasi(args.where);
      if (args.where.OR && args.where.OR.length === 2) {
        const ltCond = args.where.OR[0].waktuCatat as { lt: Date };
        const eqTime = args.where.OR[1].waktuCatat as Date;
        const ltId = args.where.OR[1].id!.lt;
        list = list.filter(
          (l) =>
            l.waktuCatat.getTime() < ltCond.lt.getTime() ||
            (l.waktuCatat.getTime() === eqTime.getTime() && l.id < ltId)
        );
      }
      list = list
        .sort((a, b) => b.waktuCatat.getTime() - a.waktuCatat.getTime() || b.id - a.id)
        .slice(0, args.take ?? 300);
      return list.map((l) => {
        const abs = state.absensiList.find((a) => a.id === l.absensiId)!;
        const s = state.siswaById.get(abs.siswaId)!;
        return {
          ...l,
          absensi: {
            status: abs.status,
            lokasiValid: abs.lokasiValid,
            jarakMeter: abs.jarakMeter,
            siswa: {
              id: s.id,
              pengguna: { nama: s.nama },
              kelas: { id: s.kelasId, namaKelas: s.namaKelas },
            },
          },
        };
      });
    },
  };
  p.$queryRaw = queryRawFn;
  p.$executeRaw = executeRawFn;
  p.$transaction = async <T>(fn: (tx: unknown) => Promise<T>) => {
    state.metrics.txCalls += 1;
    const txClient = {
      absensi: absensiModel,
      $queryRaw: queryRawFn,
      $executeRaw: executeRawFn,
    };
    return fn(txClient);
  };

  function filterLokasi(where: { absensi: { tanggal: Date; siswa?: { kelasId?: number; id?: number } } }) {
    const dk = dateKey(where.absensi.tanggal);
    return state.lokasiList.filter((l) => {
      if (!l.absensiId) return false;
      const abs = state.absensiList.find((a) => a.id === l.absensiId);
      if (!abs || dateKey(abs.tanggal) !== dk) return false;
      const s = state.siswaById.get(abs.siswaId);
      if (!s) return false;
      if (where.absensi.siswa?.kelasId && s.kelasId !== where.absensi.siswa.kelasId) return false;
      if (where.absensi.siswa?.id && s.id !== where.absensi.siswa.id) return false;
      return true;
    });
  }

  t.after(async () => {
    Object.assign(p, originals);
    await new Promise<void>((resolve) => server.close(() => resolve()));
  });

  async function api(
    method: string,
    path: string,
    options: { token?: string; body?: unknown } = {}
  ) {
    const headers: Record<string, string> = {};
    if (options.body !== undefined) headers['Content-Type'] = 'application/json';
    if (options.token) headers['Authorization'] = `Bearer ${options.token}`;
    const res = await fetch(`${baseUrl}${path}`, {
      method,
      headers,
      body: options.body !== undefined ? JSON.stringify(options.body) : undefined,
    });
    const json = (await res.json()) as {
      success: boolean;
      data?: Record<string, unknown>;
      error?: { code: string; message: string };
    };
    return { status: res.status, json };
  }

  function tokenForSiswa(id: number, did: string | null = `android-dev-${id}`) {
    return signAccessToken({
      sub: id,
      role: Role.SISWA,
      username: `siswa_${id}`,
      tv: 0,
      ...(did !== null ? { did } : {}),
    });
  }

  // Jumat, 27 Nov 2026 06:20:00 WIB = 2026-11-26T23:20:00.000Z
  const FRI_0620_WIB = new Date('2026-11-26T23:20:00.000Z');
  // Jumat, 27 Nov 2026 06:45:00 WIB = 2026-11-26T23:45:00.000Z
  const FRI_0645_WIB = new Date('2026-11-26T23:45:00.000Z');
  // Jumat, 27 Nov 2026 07:00:05 WIB = 2026-11-27T00:00:05.000Z
  const FRI_070005_WIB = new Date('2026-11-27T00:00:05.000Z');
  // Sabtu, 28 Nov 2026 06:20:00 WIB = 2026-11-27T23:20:00.000Z
  const SAT_0620_WIB = new Date('2026-11-27T23:20:00.000Z');

  await t.test('1. Happy path HADIR (06:20 WIB) & TELAT (06:45 WIB) + patuh BR-05', async (st) => {
    seedDefaultUsers();
    st.mock.timers.enable({ apis: ['Date'], now: FRI_0620_WIB });

    const r1 = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 14.5,
        isMocked: false,
        kunciPermintaan: 'kunci-hadir-001',
      },
    });
    assert.equal(r1.status, 201);
    assert.equal(r1.json.success, true);
    assert.equal(r1.json.data?.status, 'HADIR');
    assert.equal(r1.json.data?.metode, 'GPS');
    assert.equal(r1.json.data?.lokasiValid, true);
    assert.equal(r1.json.data?.jamAbsen, '06:20:00');
    assert.equal(r1.json.data?.tanggal, '2026-11-27');
    assert.equal(r1.json.data?.idempotentReplay, false);
    // BR-05: tidak boleh membocorkan jarakMeter maupun koordinat sekolah
    assert.equal('jarakMeter' in (r1.json.data ?? {}), false);
    assert.equal('latSekolah' in (r1.json.data ?? {}), false);
    assert.equal('radiusMeter' in (r1.json.data ?? {}), false);

    // Siswa 2 absen 06:45 WIB -> TELAT
    st.mock.timers.setTime(FRI_0645_WIB.getTime());
    const r2 = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(2),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 22,
        isMocked: false,
        kunciPermintaan: 'kunci-telat-002',
      },
    });
    assert.equal(r2.status, 201);
    assert.equal(r2.json.data?.status, 'TELAT');
    assert.equal(r2.json.data?.jamAbsen, '06:45:00');

    // Pastikan LokasiGPS & jarakMeter tersimpan di database
    assert.equal(state.lokasiList.length, 2);
    assert.ok((state.absensiList[0].jarakMeter ?? 999) < 70);
  });

  await t.test('2. Idempotensi saat retry sinyal lemah (sebelum & sesudah batasAlpa) & pencegahan kunci ganda', async (st) => {
    seedDefaultUsers();
    st.mock.timers.enable({ apis: ['Date'], now: FRI_0620_WIB });

    const first = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 12,
        isMocked: false,
        kunciPermintaan: 'retry-key-abc123',
      },
    });
    assert.equal(first.status, 201);
    assert.equal(first.json.data?.idempotentReplay, false);

    // Retry segera dengan kunci sama -> 200 idempotentReplay: true
    const replay1 = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 12,
        isMocked: false,
        kunciPermintaan: 'retry-key-abc123',
      },
    });
    assert.equal(replay1.status, 200);
    assert.equal(replay1.json.data?.idempotentReplay, true);
    assert.equal(replay1.json.data?.status, 'HADIR');
    assert.equal(state.lokasiList.length, 1);

    // Retry SETELAH lewat pukul 07:00:00 WIB -> harus tetap mengembalikan replay sukses, bukan OUTSIDE_ATTENDANCE_WINDOW!
    st.mock.timers.setTime(FRI_070005_WIB.getTime());
    const replayAfterCutoff = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 12,
        isMocked: false,
        kunciPermintaan: 'retry-key-abc123',
      },
    });
    assert.equal(replayAfterCutoff.status, 200);
    assert.equal(replayAfterCutoff.json.data?.idempotentReplay, true);
    assert.equal(replayAfterCutoff.json.data?.status, 'HADIR');

    // Siswa 1 mencoba lagi dengan kunci BARU -> 409 ATTENDANCE_ALREADY_SET
    st.mock.timers.setTime(FRI_0645_WIB.getTime());
    const dupNewKey = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 12,
        isMocked: false,
        kunciPermintaan: 'new-key-should-409',
      },
    });
    assert.equal(dupNewKey.status, 409);
    assert.equal(dupNewKey.json.error?.code, 'ATTENDANCE_ALREADY_SET');

    // Siswa 2 mencoba memakai kunci milik Siswa 1 -> 409 IDEMPOTENCY_CONFLICT
    const stolenKey = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(2),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 12,
        isMocked: false,
        kunciPermintaan: 'retry-key-abc123',
      },
    });
    assert.equal(stolenKey.status, 409);
    assert.equal(stolenKey.json.error?.code, 'IDEMPOTENCY_CONFLICT');

    // Kunci kemarin dipakai ulang hari ini -> 409 IDEMPOTENCY_CONFLICT
    state.absensiList.push({
      id: 999,
      siswaId: 2,
      kelasId: 2,
      tanggal: new Date(Date.UTC(2026, 10, 26)),
      jamAbsen: new Date('2026-11-25T23:20:00.000Z'),
      status: StatusAbsensi.HADIR,
      sumberStatus: SumberStatus.ABSEN_SISWA,
      metode: MetodeAbsensi.GPS,
      lokasiValid: true,
      jarakMeter: 10,
      alasanPengganti: null,
      kunciPermintaan: 'yesterday-key-999',
      laporanKendalaId: null,
      createdAt: new Date('2026-11-25T23:20:00.000Z'),
      updatedAt: new Date('2026-11-25T23:20:00.000Z'),
    });
    const staleKey = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(2),
      body: {
        latitude: OUTSIDE_LAT,
        longitude: OUTSIDE_LNG,
        akurasi: 12,
        isMocked: false,
        kunciPermintaan: 'yesterday-key-999',
      },
    });
    assert.equal(staleKey.status, 409);
    assert.equal(staleKey.json.error?.code, 'IDEMPOTENCY_CONFLICT');
  });

  await t.test('3. Keamanan, Device Binding, Validasi GPS, & Fast-Path (0 transaksi saat gagal)', async (st) => {
    seedDefaultUsers();
    st.mock.timers.enable({ apis: ['Date'], now: FRI_0620_WIB });

    // Tanpa token -> 401
    const noAuth = await api('POST', '/api/absensi/gps', { body: {} });
    assert.equal(noAuth.status, 401);

    // Role WALI_KELAS -> 403
    const waliToken = signAccessToken({ sub: 901, role: Role.WALI_KELAS, username: 'wali_7a', tv: 0 });
    const wrongRole = await api('POST', '/api/absensi/gps', {
      token: waliToken,
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 10,
        isMocked: false,
        kunciPermintaan: 'role-check-001',
      },
    });
    assert.equal(wrongRole.status, 403);
    assert.equal(wrongRole.json.error?.code, 'FORBIDDEN');

    // Login dari Web (tanpa did di token, meski kirim deviceId di body) -> 403 DEVICE_REQUIRED
    const webToken = tokenForSiswa(1, null);
    const webAttempt = await api('POST', '/api/absensi/gps', {
      token: webToken,
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 10,
        isMocked: false,
        kunciPermintaan: 'web-attempt-001',
        deviceId: 'android-dev-1',
      },
    });
    assert.equal(webAttempt.status, 403);
    assert.equal(webAttempt.json.error?.code, 'DEVICE_REQUIRED');

    // Device mismatch -> 403 DEVICE_MISMATCH
    const wrongDeviceToken = tokenForSiswa(1, 'hp-teman-999');
    const mismatchAttempt = await api('POST', '/api/absensi/gps', {
      token: wrongDeviceToken,
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 10,
        isMocked: false,
        kunciPermintaan: 'mismatch-001',
      },
    });
    assert.equal(mismatchAttempt.status, 403);
    assert.equal(mismatchAttempt.json.error?.code, 'DEVICE_MISMATCH');

    // mustChangePassword = true -> 403 PASSWORD_CHANGE_REQUIRED
    state.users.get(3)!.mustChangePassword = true;
    invalidateAuthCache(3);
    const mustChangeAttempt = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(3),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 10,
        isMocked: false,
        kunciPermintaan: 'must-change-003',
      },
    });
    assert.equal(mustChangeAttempt.status, 403);
    assert.equal(mustChangeAttempt.json.error?.code, 'PASSWORD_CHANGE_REQUIRED');

    // Fake GPS -> 400 MOCK_LOCATION_DETECTED
    const mockAttempt = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 5,
        isMocked: true,
        kunciPermintaan: 'mock-gps-001',
      },
    });
    assert.equal(mockAttempt.status, 400);
    assert.equal(mockAttempt.json.error?.code, 'MOCK_LOCATION_DETECTED');

    // akurasi: 0 -> 400 POOR_GPS_ACCURACY (pesan Bahasa Indonesia)
    const zeroAcc = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 0,
        isMocked: false,
        kunciPermintaan: 'zero-acc-001',
      },
    });
    assert.equal(zeroAcc.status, 400);
    assert.equal(zeroAcc.json.error?.code, 'POOR_GPS_ACCURACY');

    // Akurasi buruk (85m > 50m) -> 400 POOR_GPS_ACCURACY
    const poorAcc = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 85,
        isMocked: false,
        kunciPermintaan: 'poor-acc-001',
      },
    });
    assert.equal(poorAcc.status, 400);
    assert.equal(poorAcc.json.error?.code, 'POOR_GPS_ACCURACY');

    // Di luar radius -> 400 OUTSIDE_SCHOOL_AREA tanpa bocorkan angka (BR-05)
    const outsideAttempt = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: OUTSIDE_LAT,
        longitude: OUTSIDE_LNG,
        akurasi: 15,
        isMocked: false,
        kunciPermintaan: 'outside-001',
      },
    });
    assert.equal(outsideAttempt.status, 400);
    assert.equal(outsideAttempt.json.error?.code, 'OUTSIDE_SCHOOL_AREA');
    assert.equal(/\d/.test(outsideAttempt.json.error?.message ?? ''), false);

    // Null Island (0, 0) -> 400 INVALID_GPS_COORDINATES
    const nullIsland = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: 0,
        longitude: 0,
        akurasi: 10,
        isMocked: false,
        kunciPermintaan: 'null-island-001',
      },
    });
    assert.equal(nullIsland.status, 400);
    assert.equal(nullIsland.json.error?.code, 'INVALID_GPS_COORDINATES');

    // Payload Zod tidak valid -> 400 VALIDATION_ERROR
    const invalidZod = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: 'bukan-angka',
        longitude: INSIDE_LNG,
        akurasi: 10,
        kunciPermintaan: 'abc',
      },
    });
    assert.equal(invalidZod.status, 400);
    assert.equal(invalidZod.json.error?.code, 'VALIDATION_ERROR');

    // Semua penolakan di atas TIDAK boleh membuka transaksi database sama sekali!
    assert.equal(state.metrics.txCalls, 0);
  });

  await t.test('4. Hari libur, akhir pekan, batas jam dinamis, & antrean proses aktif', async (st) => {
    seedDefaultUsers();

    // Akhir pekan (Sabtu) -> 400 NON_EFFECTIVE_DAY
    st.mock.timers.enable({ apis: ['Date'], now: SAT_0620_WIB });
    const weekendAttempt = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 10,
        isMocked: false,
        kunciPermintaan: 'weekend-001',
      },
    });
    assert.equal(weekendAttempt.status, 400);
    assert.equal(weekendAttempt.json.error?.code, 'NON_EFFECTIVE_DAY');

    // Hari kerja tapi masuk Hari Libur -> 400 NON_EFFECTIVE_DAY
    st.mock.timers.setTime(FRI_0620_WIB.getTime());
    state.hariLiburList.push({
      tanggal: new Date(Date.UTC(2026, 10, 27)),
      keterangan: 'Hari Guru Nasional (Libur)',
    });
    invalidateHariLiburCache();
    const holidayAttempt = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 10,
        isMocked: false,
        kunciPermintaan: 'holiday-001',
      },
    });
    assert.equal(holidayAttempt.status, 400);
    assert.equal(holidayAttempt.json.error?.code, 'NON_EFFECTIVE_DAY');
    assert.match(holidayAttempt.json.error?.message ?? '', /Hari Guru/);

    // Hapus libur, atur batasAlpa dinamis 07:15:00 dan uji pukul 07:16:00 WIB
    state.hariLiburList = [];
    state.config.batasAlpa = '07:15:00';
    invalidateHariLiburCache();
    invalidateSchoolConfigCache();
    st.mock.timers.setTime(new Date('2026-11-27T00:16:00.000Z').getTime());
    const pastCustomCutoff = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 10,
        isMocked: false,
        kunciPermintaan: 'cutoff-custom-001',
      },
    });
    assert.equal(pastCustomCutoff.status, 400);
    assert.equal(pastCustomCutoff.json.error?.code, 'OUTSIDE_ATTENDANCE_WINDOW');
    assert.match(pastCustomCutoff.json.error?.message ?? '', /07:15:00/);

    // Uji konflik proses aktif (PengajuanFoto PENDING & LaporanKendala BARU)
    st.mock.timers.setTime(FRI_0620_WIB.getTime());
    state.absensiList.push({
      id: state.nextAbsensiId++,
      siswaId: 1,
      kelasId: 1,
      tanggal: new Date(Date.UTC(2026, 10, 27)),
      jamAbsen: null,
      status: StatusAbsensi.BELUM_ABSEN,
      sumberStatus: null,
      metode: null,
      lokasiValid: null,
      jarakMeter: null,
      alasanPengganti: null,
      kunciPermintaan: null,
      laporanKendalaId: null,
      createdAt: FRI_0620_WIB,
      updatedAt: FRI_0620_WIB,
    });
    state.pengajuanFotoList.push({
      id: 1,
      absensiId: 1,
      status: StatusPengajuan.PENDING,
      alasan: 'GPS bermasalah',
      waktuPengajuan: FRI_0620_WIB,
      waktuKeputusan: null,
      catatanKeputusan: null,
      pemeriksaNama: null,
    });
    const activePhotoErr = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 10,
        isMocked: false,
        kunciPermintaan: 'active-photo-001',
      },
    });
    assert.equal(activePhotoErr.status, 409);
    assert.equal(activePhotoErr.json.error?.code, 'ACTIVE_PHOTO_PENDING');

    state.pengajuanFotoList = [];
    state.kendalaList.push({
      id: 1,
      siswaId: 1,
      tanggal: new Date(Date.UTC(2026, 10, 27)),
      status: StatusKendala.BARU,
      jenisKendala: JenisKendala.HP_RUSAK,
      waktuLapor: FRI_0620_WIB,
    });
    const activeKendalaErr = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 10,
        isMocked: false,
        kunciPermintaan: 'active-kendala-001',
      },
    });
    assert.equal(activeKendalaErr.status, 409);
    assert.equal(activeKendalaErr.json.error?.code, 'ACTIVE_ISSUE_REPORT');
  });

  await t.test('5. Endpoint /api/absensi/hari-ini & /api/lokasi-gps (RBAC, validasi query, retensi)', async (st) => {
    seedDefaultUsers();
    st.mock.timers.enable({ apis: ['Date'], now: FRI_0620_WIB });

    const hariIniOk = await api('GET', '/api/absensi/hari-ini', { token: tokenForSiswa(1) });
    assert.equal(hariIniOk.status, 200);
    assert.equal(hariIniOk.json.data?.bisaAbsenGps, true);
    assert.equal(hariIniOk.json.data?.ambangAkurasiGps, 50);
    assert.equal('latSekolah' in (hariIniOk.json.data ?? {}), false);
    assert.equal('radiusMeter' in (hariIniOk.json.data ?? {}), false);

    // Siswa 1 absen, lalu Operator melihat /api/lokasi-gps
    const abs = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 11,
        isMocked: false,
        kunciPermintaan: 'lokasi-test-001',
      },
    });
    assert.equal(abs.status, 201);

    // Siswa dilarang akses /api/lokasi-gps -> 403
    const siswaDenied = await api('GET', '/api/lokasi-gps', { token: tokenForSiswa(1) });
    assert.equal(siswaDenied.status, 403);

    // Wali kelas 7A (kelasId=1) tidak boleh query kelasId=2 -> 403 FORBIDDEN_CLASS_SCOPE
    const waliToken = signAccessToken({ sub: 901, role: Role.WALI_KELAS, username: 'wali_7a', tv: 0 });
    const waliCrossClass = await api('GET', '/api/lokasi-gps?kelasId=2', { token: waliToken });
    assert.equal(waliCrossClass.status, 403);
    assert.equal(waliCrossClass.json.error?.code, 'FORBIDDEN_CLASS_SCOPE');

    // Parameter query tidak valid harus dijawab 400 INVALID_QUERY
    const opToken = signAccessToken({ sub: 900, role: Role.OPERATOR, username: 'operator1', tv: 0 });
    for (const badQuery of ['?kelasId=-5', '?kelasId=abc', '?limit=0', '?siswaId=1.5']) {
      const badRes = await api('GET', `/api/lokasi-gps${badQuery}`, { token: opToken });
      assert.equal(badRes.status, 400, `Expected 400 for ${badQuery}`);
      assert.equal(badRes.json.error?.code, 'INVALID_QUERY');
    }

    // Operator melihat data hari ini -> 200 dengan totalCount, truncated, items
    const opToday = await api('GET', '/api/lokasi-gps?tanggal=2026-11-27&limit=10', { token: opToken });
    assert.equal(opToday.status, 200);
    assert.equal(opToday.json.data?.totalCount, 1);
    assert.equal(opToday.json.data?.truncated, false);
    assert.equal((opToday.json.data?.items as unknown[]).length, 1);

    // Tanggal kedaluwarsa (> 1 bulan retensi) -> expiredByRetention: true
    const opExpired = await api('GET', '/api/lokasi-gps?tanggal=2026-09-01', { token: opToken });
    assert.equal(opExpired.status, 200);
    assert.equal(opExpired.json.data?.expiredByRetention, true);
    assert.equal((opExpired.json.data?.items as unknown[]).length, 0);

    // Lewat batasAlpa -> /hari-ini melaporkan bisaAbsenGps: false
    st.mock.timers.setTime(FRI_070005_WIB.getTime());
    const hariIniLate = await api('GET', '/api/absensi/hari-ini', { token: tokenForSiswa(2) });
    assert.equal(hariIniLate.status, 200);
    assert.equal(hariIniLate.json.data?.bisaAbsenGps, false);
    assert.match(String(hariIniLate.json.data?.alasanTidakBisaAbsenGps ?? ''), /07:00:00/);
  });

  await t.test('6. Uji beban serentak 100 siswa absen GPS bersamaan (0 error, cache singleflight efektif)', async (st) => {
    const N = 100;
    seedDefaultUsers(N);
    st.mock.timers.enable({ apis: ['Date'], now: FRI_0620_WIB });

    const responses = await Promise.all(
      Array.from({ length: N }, (_, idx) => {
        const id = idx + 1;
        return api('POST', '/api/absensi/gps', {
          token: tokenForSiswa(id),
          body: {
            latitude: INSIDE_LAT,
            longitude: INSIDE_LNG,
            akurasi: 15,
            isMocked: false,
            kunciPermintaan: `burst-key-${String(id).padStart(3, '0')}`,
          },
        });
      })
    );

    const failed = responses.filter((r) => r.status !== 201 || !r.json.success);
    assert.equal(failed.length, 0, `Unexpected failures: ${JSON.stringify(failed.slice(0, 3))}`);
    assert.equal(state.absensiList.length, N);
    assert.equal(state.lokasiList.length, N);
    // Singleflight cache memastikan konfigurasi & hari libur hanya dibaca 1x dari DB meski 100 request masuk bersamaan!
    assert.equal(state.metrics.configDbCalls, 1);
    assert.equal(state.metrics.liburDbCalls, 1);
    // 100 auth middleware calls hanya menghasilkan tepat 100 DB lookup (1x per pengguna, tanpa query role lain)
    assert.equal(state.metrics.authDbCalls, N);
  });

  await t.test('7. Uji audit lanjutan: wajib isMocked, paginasi kursor GPS, staf tanpa auth cache, logout mencabut JWT, & /health 503', async (st) => {
    seedDefaultUsers(4);
    st.mock.timers.enable({ apis: ['Date'], now: FRI_0620_WIB });

    // a) isMocked wajib dikirim (tidak lagi default false)
    const missingMock = await api('POST', '/api/absensi/gps', {
      token: tokenForSiswa(1),
      body: {
        latitude: INSIDE_LAT,
        longitude: INSIDE_LNG,
        akurasi: 12,
        kunciPermintaan: 'missing-ismocked-001',
      },
    });
    assert.equal(missingMock.status, 400);

    // b) Catat 3 absensi GPS dan uji paginasi kursor limit=2
    for (const sid of [1, 2, 3]) {
      const okRes = await api('POST', '/api/absensi/gps', {
        token: tokenForSiswa(sid),
        body: {
          latitude: INSIDE_LAT,
          longitude: INSIDE_LNG,
          akurasi: 12,
          isMocked: false,
          kunciPermintaan: `cursor-gps-${sid}-001`,
        },
      });
      assert.equal(okRes.status, 201);
    }

    const opToken = signAccessToken({ sub: 900, role: Role.OPERATOR, username: 'operator1', tv: 0 });
    const authCallsBeforeOp = state.metrics.authDbCalls;
    const page1 = await api('GET', '/api/lokasi-gps?tanggal=2026-11-27&limit=2', { token: opToken });
    assert.equal(page1.status, 200);
    assert.equal((page1.json.data?.items as unknown[]).length, 2);
    const cursorId = page1.json.data?.nextCursorId as number;
    assert.ok(Number.isInteger(cursorId) && cursorId > 0);

    const page2 = await api('GET', `/api/lokasi-gps?tanggal=2026-11-27&limit=2&cursorId=${cursorId}`, {
      token: opToken,
    });
    assert.equal(page2.status, 200);
    const p1Ids = new Set((page1.json.data?.items as Array<{ id: number }>).map((x) => x.id));
    const p2Items = page2.json.data?.items as Array<{ id: number }>;
    assert.equal(p2Items.length, 1);
    assert.equal(p1Ids.has(p2Items[0].id), false);
    assert.equal(page2.json.data?.nextCursorId, null);
    // Role staf (OPERATOR) tidak di-cache -> 2 request membaca DB 2x
    assert.equal(state.metrics.authDbCalls - authCallsBeforeOp, 2);

    // c) Logout mencabut JWT lama meskipun sebelumnya sempat hits cache SISWA
    const s1Token = tokenForSiswa(1);
    const beforeLogout = await api('GET', '/api/absensi/hari-ini', { token: s1Token });
    assert.equal(beforeLogout.status, 200);

    const logoutRes = await api('POST', '/api/auth/logout', { token: s1Token });
    assert.equal(logoutRes.status, 200);

    const afterLogout = await api('GET', '/api/absensi/hari-ini', { token: s1Token });
    assert.equal(afterLogout.status, 401);

    // d) /api/health mengembalikan HTTP 503 bila query DB gagal
    const okHealth = await api('GET', '/api/health');
    assert.equal(okHealth.status, 200);
    assert.equal(okHealth.json.data?.dbConnected, true);

    const origQueryRaw = p.$queryRaw;
    p.$queryRaw = async () => {
      throw new Error('DB down simulated');
    };
    try {
      const failHealth = await api('GET', '/api/health');
      assert.equal(failHealth.status, 503);
      assert.equal(failHealth.json.success, false);
      assert.equal(failHealth.json.error?.code, 'DB_UNAVAILABLE');
      assert.equal(failHealth.json.data?.dbConnected, false);
    } finally {
      p.$queryRaw = origQueryRaw;
    }
  });
});
