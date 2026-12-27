import 'package:absensi_smpn292/core/auth/auth_provider.dart';
import 'package:absensi_smpn292/core/routing/app_router.dart';
import 'package:absensi_smpn292/core/services/location_service.dart';
import 'package:absensi_smpn292/models/user_model.dart';
import 'package:flutter_test/flutter_test.dart';

AuthState session(String role, {bool mustChange = false}) => AuthState(
      isInitializing: false,
      user: UserProfile.fromJson({
        'id': 1,
        'nama': 'Uji',
        'username': 'uji',
        'role': role,
        'mustChangePassword': mustChange,
      }),
    );

DeviceLocationResult sample({
  double lat = -6,
  double lon = 106,
  double accuracy = 10,
  int age = 0,
}) =>
    DeviceLocationResult(
      latitude: lat,
      longitude: lon,
      akurasi: accuracy,
      isMocked: false,
      capturedAt: DateTime.now().subtract(Duration(seconds: age)),
    );

void main() {
  test('Sesi yang belum siap tetap di splash', () {
    expect(redirectForSession(const AuthState(), '/admin'), '/splash');
  });

  test('Pengunjung tanpa sesi kembali ke login', () {
    const guest = AuthState(isInitializing: false);
    expect(redirectForSession(guest, '/siswa/foto'), '/login');
    expect(redirectForSession(guest, '/login'), isNull);
  });

  test('Ganti kata sandi mendahului akses setiap peran', () {
    for (final role in ['SISWA', 'WALI_KELAS', 'OPERATOR', 'ADMIN',
      'KEPALA_SEKOLAH', 'WAKIL_KEPALA_SEKOLAH']) {
      final auth = session(role, mustChange: true);
      expect(redirectForSession(auth, homeRouteForRole(role)), '/ganti-password');
      expect(redirectForSession(auth, '/ganti-password'), isNull);
    }
  });

  test('Rute siswa dan batas segmen rute', () {
    final auth = session('SISWA');
    expect(redirectForSession(auth, '/siswa/gps'), isNull);
    expect(redirectForSession(auth, '/siswa'), isNull);
    expect(redirectForSession(auth, '/siswa-lain'), '/siswa');
    expect(redirectForSession(auth, '/operator'), '/siswa');
  });

  test('Pemetaan beranda dan peran tak dikenal', () {
    expect(homeRouteForRole('WALI_KELAS'), '/wali');
    expect(homeRouteForRole('ADMIN'), '/admin');
    for (final role in ['OPERATOR', 'KEPALA_SEKOLAH', 'WAKIL_KEPALA_SEKOLAH']) {
      expect(homeRouteForRole(role), '/operator');
    }
    final unknown = session('UNKNOWN');
    expect(redirectForSession(unknown, '/admin'), '/login');
    expect(redirectForSession(unknown, '/login'), isNull);
  });

  test('Koordinat harus valid', () {
    expect(sample().hasValidReading, isTrue);
    expect(sample(lat: 0, lon: 0).hasValidReading, isFalse);
    expect(sample(lat: 91).hasValidReading, isFalse);
    expect(sample(lon: -181).hasValidReading, isFalse);
    expect(sample(lat: double.nan).hasValidReading, isFalse);
  });

  test('Akurasi harus positif dan berhingga', () {
    for (final value in [0.0, -1.0, double.infinity, double.nan]) {
      expect(sample(accuracy: value).hasValidReading, isFalse);
    }
  });

  test('Usia sampel GPS diperiksa dua arah', () {
    expect(sample().isFreshAt(), isTrue);
    expect(sample(age: 46).isFreshAt(), isFalse);
    expect(sample(age: -60).isFreshAt(), isFalse);
  });
}
