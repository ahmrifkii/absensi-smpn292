const EARTH_RADIUS_METERS = 6_371_000;

function toRadians(degrees: number): number {
  return (degrees * Math.PI) / 180;
}

/**
 * Menghitung jarak permukaan bumi (meter) menggunakan rumus Haversine.
 */
export function haversineMeters(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number
): number {
  const dLat = toRadians(lat2 - lat1);
  const dLng = toRadians(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRadians(lat1)) *
      Math.cos(toRadians(lat2)) *
      Math.sin(dLng / 2) *
      Math.sin(dLng / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return EARTH_RADIUS_METERS * c;
}

export interface GpsValidationResult {
  valid: boolean;
  jarakMeter: number;
  reasonCode:
    | 'OK'
    | 'INVALID_GPS_COORDINATES'
    | 'MOCK_LOCATION_DETECTED'
    | 'POOR_GPS_ACCURACY'
    | 'OUTSIDE_SCHOOL_AREA';
  userMessage: string;
}

/**
 * BR-04 & BR-05:
 * Validasi radius 70m, akurasi GPS, dan anti-fake-GPS dilakukan di server.
 * Pesan untuk siswa TIDAK BOLEH membocorkan nilai jarak ataupun angka radius.
 */
export function validateGpsSubmission(params: {
  lat: number;
  lng: number;
  akurasi: number;
  isMocked: boolean;
  schoolLat: number;
  schoolLng: number;
  radiusMeter: number;
  ambangAkurasiGps: number;
}): GpsValidationResult {
  if (
    !Number.isFinite(params.lat) ||
    !Number.isFinite(params.lng) ||
    !Number.isFinite(params.akurasi) ||
    (params.lat === 0 && params.lng === 0) ||
    params.lat < -90 ||
    params.lat > 90 ||
    params.lng < -180 ||
    params.lng > 180
  ) {
    return {
      valid: false,
      jarakMeter: 0,
      reasonCode: 'INVALID_GPS_COORDINATES',
      userMessage:
        'Koordinat GPS tidak valid. Pastikan sinyal GPS aktif di area terbuka lalu coba lagi.',
    };
  }

  const jarakMeter = Number(
    haversineMeters(params.lat, params.lng, params.schoolLat, params.schoolLng).toFixed(2)
  );

  if (params.isMocked) {
    return {
      valid: false,
      jarakMeter,
      reasonCode: 'MOCK_LOCATION_DETECTED',
      userMessage:
        'Lokasi tiruan (Fake GPS) terdeteksi. Nonaktifkan aplikasi lokasi palsu atau ajukan absensi foto/laporan kendala.',
    };
  }

  if (params.akurasi <= 0 || params.akurasi > params.ambangAkurasiGps) {
    return {
      valid: false,
      jarakMeter,
      reasonCode: 'POOR_GPS_ACCURACY',
      userMessage:
        'Akurasi sinyal GPS belum memadai. Coba di area lebih terbuka atau gunakan alternatif absensi foto.',
    };
  }

  if (jarakMeter > params.radiusMeter) {
    return {
      valid: false,
      jarakMeter,
      reasonCode: 'OUTSIDE_SCHOOL_AREA',
      userMessage:
        'Lokasi perangkat belum memenuhi ketentuan area sekolah. Coba GPS lagi atau gunakan alternatif absensi foto jika Anda berada di sekolah.',
    };
  }

  return {
    valid: true,
    jarakMeter,
    reasonCode: 'OK',
    userMessage: 'Lokasi memenuhi ketentuan.',
  };
}
