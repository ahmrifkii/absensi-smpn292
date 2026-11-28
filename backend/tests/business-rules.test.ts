import test from 'node:test';
import assert from 'node:assert/strict';
import { StatusAbsensi } from '@prisma/client';
import {
  classifyArrivalStatus,
  getWibParts,
  isAtOrBeforeWibTime,
  shouldAssignAlpaOnReject,
  validateExportRangeDays,
} from '../src/utils/time';
import { haversineMeters, validateGpsSubmission } from '../src/utils/geo';
import { AppError } from '../src/utils/errors';

test('BR-02 & BR-03: Klasifikasi jam kedatangan mengikuti WIB (UTC+7)', () => {
  // 06:29:59 WIB = 23:29:59 UTC hari sebelumnya
  assert.equal(classifyArrivalStatus(new Date('2026-11-26T23:29:59.000Z')), 'HADIR');
  // 06:30:00 WIB tepat -> HADIR
  assert.equal(classifyArrivalStatus(new Date('2026-11-26T23:30:00.000Z')), 'HADIR');
  // 06:30:01 WIB -> TELAT
  assert.equal(classifyArrivalStatus(new Date('2026-11-26T23:30:01.000Z')), 'TELAT');
  // 07:00:00 WIB tepat -> TELAT
  assert.equal(classifyArrivalStatus(new Date('2026-11-27T00:00:00.000Z')), 'TELAT');
  // 07:00:01 WIB -> LEWAT_BATAS
  assert.equal(classifyArrivalStatus(new Date('2026-11-27T00:00:01.000Z')), 'LEWAT_BATAS');
});

test('AT-09 & AT-10: Pengajuan foto memakai waktuPengajuan server, bukan waktu persetujuan', () => {
  const submit0629 = new Date('2026-11-26T23:29:00.000Z'); // 06:29 WIB
  const submit0645 = new Date('2026-11-26T23:45:00.000Z'); // 06:45 WIB
  const submit0700 = new Date('2026-11-27T00:00:00.000Z'); // 07:00 WIB
  const submit0701 = new Date('2026-11-27T00:01:00.000Z'); // 07:01 WIB

  assert.equal(classifyArrivalStatus(submit0629), 'HADIR');
  assert.equal(getWibParts(submit0629).timeStr, '06:29:00');
  assert.equal(classifyArrivalStatus(submit0645), 'TELAT');
  assert.equal(isAtOrBeforeWibTime(submit0700, '07:00:00'), true);
  assert.equal(isAtOrBeforeWibTime(submit0701, '07:00:00'), false);
});

test('BR-04 & BR-05: Geofence 70m, deteksi fake GPS, dan tidak membocorkan jarak/radius ke siswa', () => {
  const schoolLat = -6.1539;
  const schoolLng = 106.7318;

  // Titik di dalam radius (~15m)
  const inside = validateGpsSubmission({
    lat: -6.1540,
    lng: 106.73185,
    akurasi: 18,
    isMocked: false,
    schoolLat,
    schoolLng,
    radiusMeter: 70,
    ambangAkurasiGps: 50,
  });
  assert.equal(inside.valid, true);
  assert.ok(inside.jarakMeter <= 70);

  // Titik di luar radius (> 100m)
  const outside = validateGpsSubmission({
    lat: -6.1552,
    lng: 106.7328,
    akurasi: 20,
    isMocked: false,
    schoolLat,
    schoolLng,
    radiusMeter: 70,
    ambangAkurasiGps: 50,
  });
  assert.equal(outside.valid, false);
  assert.equal(outside.reasonCode, 'OUTSIDE_SCHOOL_AREA');
  assert.equal(outside.userMessage.includes('70'), false);
  assert.equal(/\d+/.test(outside.userMessage), false);

  // Akurasi GPS buruk
  const poorAcc = validateGpsSubmission({
    lat: schoolLat,
    lng: schoolLng,
    akurasi: 95,
    isMocked: false,
    schoolLat,
    schoolLng,
    radiusMeter: 70,
    ambangAkurasiGps: 50,
  });
  assert.equal(poorAcc.valid, false);
  assert.equal(poorAcc.reasonCode, 'POOR_GPS_ACCURACY');

  // Mock location
  const mocked = validateGpsSubmission({
    lat: schoolLat,
    lng: schoolLng,
    akurasi: 5,
    isMocked: true,
    schoolLat,
    schoolLng,
    radiusMeter: 70,
    ambangAkurasiGps: 50,
  });
  assert.equal(mocked.valid, false);
  assert.equal(mocked.reasonCode, 'MOCK_LOCATION_DETECTED');
  assert.equal(haversineMeters(schoolLat, schoolLng, schoolLat, schoolLng), 0);
});

test('BR-12: Ekspor Excel hanya menerima rentang maksimal 31 hari inklusif', () => {
  const validOneDay = validateExportRangeDays('2026-11-01', '2026-11-01');
  assert.equal(validOneDay.totalDays, 1);

  const valid31Days = validateExportRangeDays('2026-11-01', '2026-12-01');
  assert.equal(valid31Days.totalDays, 31);

  assert.throws(
    () => validateExportRangeDays('2026-11-01', '2026-12-02'),
    (err: unknown) => err instanceof AppError && err.code === 'EXPORT_RANGE_EXCEEDED'
  );

  assert.throws(
    () => validateExportRangeDays('2026-11-10', '2026-11-01'),
    (err: unknown) => err instanceof AppError && err.code === 'INVALID_DATE_RANGE'
  );
});

test('BR-16: Penetapan ALPA saat penolakan tidak menimpa status final atau proses aktif lain', () => {
  const before0700 = new Date('2026-11-26T23:55:00.000Z'); // 06:55 WIB
  const after0700 = new Date('2026-11-27T00:05:00.000Z'); // 07:05 WIB

  assert.equal(
    shouldAssignAlpaOnReject({
      currentStatus: StatusAbsensi.BELUM_ABSEN,
      now: before0700,
      batasAlpa: '07:00:00',
      hasOtherActiveProcess: false,
    }),
    false
  );

  assert.equal(
    shouldAssignAlpaOnReject({
      currentStatus: StatusAbsensi.BELUM_ABSEN,
      now: after0700,
      batasAlpa: '07:00:00',
      hasOtherActiveProcess: false,
    }),
    true
  );

  assert.equal(
    shouldAssignAlpaOnReject({
      currentStatus: StatusAbsensi.BELUM_ABSEN,
      now: after0700,
      batasAlpa: '07:00:00',
      hasOtherActiveProcess: true,
    }),
    false
  );

  assert.equal(
    shouldAssignAlpaOnReject({
      currentStatus: StatusAbsensi.HADIR,
      now: after0700,
      batasAlpa: '07:00:00',
      hasOtherActiveProcess: false,
    }),
    false
  );
});
