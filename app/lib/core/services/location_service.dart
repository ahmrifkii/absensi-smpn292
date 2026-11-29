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
  static const _maxFixAgeSeconds = 45;

  static bool _isFresh(Position pos) {
    final ageSec = DateTime.now().difference(pos.timestamp).inSeconds.abs();
    return ageSec <= _maxFixAgeSeconds;
  }

  static bool _isValidSample(Position pos) {
    return pos.latitude.isFinite &&
        pos.longitude.isFinite &&
        !(pos.latitude == 0 && pos.longitude == 0);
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
        return _toResult(pos);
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
      return _toResult(pos);
    } on LocationFailure {
      rethrow;
    } on TimeoutException {
      throw LocationFailure(
        'Sinyal GPS terlalu lama merespons. Pindah ke area terbuka lalu coba lagi.',
        type: LocationFailureType.timeout,
      );
    } catch (e) {
      throw LocationFailure(
        'Gagal membaca lokasi GPS: $e',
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
        if (!_isFresh(pos) || !_isValidSample(pos)) return;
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
      if (best != null) {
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
          if (_isValidSample(fallback)) {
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
        if (lastKnown != null &&
            !lastKnown.isMocked &&
            _isFresh(lastKnown) &&
            _isValidSample(lastKnown)) {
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
