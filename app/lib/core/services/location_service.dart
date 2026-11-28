import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class DeviceLocationResult {
  final double latitude;
  final double longitude;
  final double akurasi;
  final bool isMocked;

  const DeviceLocationResult({
    required this.latitude,
    required this.longitude,
    required this.akurasi,
    required this.isMocked,
  });
}

class LocationFailure implements Exception {
  final String message;
  LocationFailure(this.message);

  @override
  String toString() => message;
}

class LocationService {
  /// Meminta izin lokasi hanya saat siswa menjalankan absensi GPS (sesuai NFR kegunaan).
  static Future<DeviceLocationResult> captureCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw LocationFailure('Layanan GPS tidak aktif. Aktifkan GPS lalu coba lagi.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw LocationFailure('Izin akses lokasi ditolak.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw LocationFailure(
        'Izin lokasi ditolak permanen. Ubah di pengaturan aplikasi atau gunakan alternatif foto.',
      );
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );

    // Pada mobile Android, periksa bendera mock location untuk mencegah Fake GPS.
    final isMocked = !kIsWeb && position.isMocked;

    return DeviceLocationResult(
      latitude: position.latitude,
      longitude: position.longitude,
      akurasi: position.accuracy,
      isMocked: isMocked,
    );
  }
}
