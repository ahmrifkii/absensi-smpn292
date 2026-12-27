import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

enum LocationFailureType {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  timeout,
  mockDetected,
  unknown,
}

class DeviceLocationResult {
  final double latitude;
  final double longitude;
  final double akurasi;
  final bool isMocked;
  final DateTime capturedAt;

  const DeviceLocationResult({
    required this.latitude,
    required this.longitude,
    required this.akurasi,
    required this.isMocked,
    required this.capturedAt,
  });

  bool get hasValidReading =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude.abs() <= 90 &&
      longitude.abs() <= 180 &&
      !(latitude == 0 && longitude == 0) &&
      akurasi.isFinite &&
      akurasi > 0;

  bool isFreshAt([Duration maxAge = const Duration(seconds: 45)]) {
    return DateTime.now().difference(capturedAt).abs() <= maxAge;
  }
}

class LocationFailure implements Exception {
  final String message;
  final LocationFailureType type;

  LocationFailure(this.message, {this.type = LocationFailureType.unknown});

  @override
  String toString() => message;
}

class LocationService {
  static bool _isUsable(
    Position pos, {
    Duration maxAge = const Duration(seconds: 45),
  }) {
    final sample = _toResult(pos);
    return !sample.isMocked && sample.hasValidReading && sample.isFreshAt(maxAge);
  }

  static DeviceLocationResult _toResult(Position pos) {
    return DeviceLocationResult(
      latitude: pos.latitude,
      longitude: pos.longitude,
      akurasi: pos.accuracy,
      isMocked: !kIsWeb && pos.isMocked,
      capturedAt: pos.timestamp,
    );
  }

  static Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();

  /// Mengambil koordinat GPS terbaik (multi-sample stream dengan penghentian cepat saat
  /// akurasi sudah baik) agar absensi GPS di lapangan lebih akurat dan jarang gagal.
  static Future<DeviceLocationResult> captureCurrentLocation({
    double desiredAccuracyMeters = 35,
    Duration maxWait = const Duration(seconds: 12),
  }) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw LocationFailure(
        'Layanan GPS tidak aktif. Aktifkan lokasi/GPS pada perangkat lalu coba lagi.',
        type: LocationFailureType.serviceDisabled,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw LocationFailure(
        'Izin akses lokasi ditolak.',
        type: LocationFailureType.permissionDenied,
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw LocationFailure(
        'Izin lokasi ditolak permanen. Buka Pengaturan Izin untuk mengaktifkan lokasi atau gunakan alternatif foto.',
        type: LocationFailureType.permissionDeniedForever,
      );
    }

    try {
      if (kIsWeb) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        );
        final webResult = _toResult(pos);
        if (!webResult.hasValidReading || !webResult.isFreshAt()) {
          throw LocationFailure(
            'Data lokasi browser tidak valid atau kedaluwarsa. Coba lagi.',
            type: LocationFailureType.unknown,
          );
        }
        return webResult;
      }

      final pos = await _captureBestMobileFix(
        desiredAccuracyMeters: desiredAccuracyMeters,
        maxWait: maxWait,
      );
      if (pos.isMocked) {
        throw LocationFailure(
          'Lokasi tiruan (Fake GPS) terdeteksi. Nonaktifkan aplikasi lokasi palsu terlebih dahulu.',
          type: LocationFailureType.mockDetected,
        );
      }
      if (!_isUsable(pos)) {
        throw LocationFailure('Data GPS kedaluwarsa atau tidak valid. Perbarui lokasi.');
      }
      return _toResult(pos);
    } on LocationFailure {
      rethrow;
    } on TimeoutException {
      throw LocationFailure(
        'Sinyal GPS terlalu lama merespons. Pindah ke area terbuka lalu coba lagi.',
        type: LocationFailureType.timeout,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[LocationService] Error: $e');
      }
      throw LocationFailure(
        'Gagal membaca lokasi GPS. Pastikan izin dan layanan lokasi aktif.',
        type: LocationFailureType.unknown,
      );
    }
  }

  static Future<Position> _captureBestMobileFix({
    required double desiredAccuracyMeters,
    required Duration maxWait,
  }) async {
    final settings = defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 0,
            forceLocationManager: false,
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 0,
          );

    final completer = Completer<Position>();
    Position? best;
    StreamSubscription<Position>? sub;
    Timer? timer;

    Future<void> cleanup() async {
      timer?.cancel();
      await sub?.cancel();
    }

    sub = Geolocator.getPositionStream(locationSettings: settings).listen(
      (pos) async {
        if (completer.isCompleted) return;
        if (pos.isMocked) {
          await cleanup();
          if (!completer.isCompleted) {
            completer.completeError(
              LocationFailure(
                'Lokasi tiruan (Fake GPS) terdeteksi. Nonaktifkan aplikasi lokasi palsu terlebih dahulu.',
                type: LocationFailureType.mockDetected,
              ),
            );
          }
          return;
        }
        if (!_isUsable(pos)) return;
        if (best == null || (pos.accuracy > 0 && pos.accuracy < best!.accuracy)) {
          best = pos;
        }
        if (pos.accuracy > 0 && pos.accuracy <= desiredAccuracyMeters) {
          await cleanup();
          if (!completer.isCompleted) {
            completer.complete(pos);
          }
        }
      },
      onError: (_) {
        // Biarkan timer atau fallback getCurrentPosition menangani error stream sementara.
      },
    );

    timer = Timer(maxWait, () async {
      await cleanup();
      if (completer.isCompleted) return;
      if (best != null && _isUsable(best!)) {
        completer.complete(best!);
        return;
      }
      try {
        final fallback = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
        if (!completer.isCompleted) {
          if (fallback.isMocked) {
            completer.completeError(LocationFailure(
              'Lokasi tiruan terdeteksi. Nonaktifkan aplikasi lokasi palsu.',
              type: LocationFailureType.mockDetected,
            ));
          } else if (_isUsable(fallback)) {
            completer.complete(fallback);
          } else {
            completer.completeError(
              LocationFailure(
                'Koordinat GPS belum valid. Pindah ke area terbuka lalu coba lagi.',
                type: LocationFailureType.unknown,
              ),
            );
          }
        }
      } on TimeoutException catch (e) {
        Position? lastKnown;
        try {
          lastKnown = await Geolocator.getLastKnownPosition();
        } catch (_) {
          lastKnown = null;
        }
        // Perketat fallback cache lokasi: hanya terima jika sangat segar (<= 10 detik) dan tidak mocked.
        if (lastKnown != null &&
            _isUsable(lastKnown, maxAge: const Duration(seconds: 10))) {
          if (!completer.isCompleted) completer.complete(lastKnown);
        } else if (!completer.isCompleted) {
          completer.completeError(e);
        }
      } catch (e) {
        if (!completer.isCompleted) completer.completeError(e);
      }
    });

    return completer.future.timeout(
      maxWait + const Duration(seconds: 10),
      onTimeout: () async {
        await cleanup();
        throw TimeoutException('Waktu tunggu GPS habis.');
      },
    );
  }
}
