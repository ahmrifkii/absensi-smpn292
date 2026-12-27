import 'dart:typed_data';
import 'package:absensi_smpn292/core/auth/auth_provider.dart';
import 'package:absensi_smpn292/core/config/app_config.dart';
import 'package:absensi_smpn292/core/preview/preview_mode.dart';
import 'package:absensi_smpn292/core/routing/app_router.dart';
import 'package:absensi_smpn292/core/security/security_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Konfigurasi default terhubung ke backend produksi HTTPS & PREVIEW_MODE mati', () {
    expect(AppConfig.apiBaseUrl, 'https://backend-amber-five-31.vercel.app/api');
    expect(kPreviewMode, isFalse);
  });

  test('isSafeExternalUrl menolak skema berbahaya dan userInfo', () {
    expect(
      SecurityUtils.isSafeExternalUrl('https://backend-amber-five-31.vercel.app/api/health'),
      isTrue,
    );
    expect(
      SecurityUtils.isSafeExternalUrl(
        'https://dubozrlgnnibxewtsibv.supabase.co/storage/v1/object/sign/foto/a.jpg',
        allowedHosts: const {'supabase.co'},
      ),
      isTrue,
    );
    expect(SecurityUtils.isSafeExternalUrl('http://example.com/file.apk'), isFalse);
    expect(SecurityUtils.isSafeExternalUrl('javascript:alert(1)'), isFalse);
    expect(SecurityUtils.isSafeExternalUrl('intent://evil.app/#Intent;end'), isFalse);
    expect(SecurityUtils.isSafeExternalUrl('file:///etc/passwd'), isFalse);
    expect(SecurityUtils.isSafeExternalUrl('https://user:pass@example.com/a'), isFalse);
    expect(SecurityUtils.isSafeExternalUrl('not a url'), isFalse);
  });

  test('isSafeApiBaseUrl menolak HTTP remote dan 10.0.2.2 di mode rilis', () {
    expect(
      SecurityUtils.isSafeApiBaseUrl(
        'https://backend-amber-five-31.vercel.app/api',
        isReleaseMode: true,
      ),
      isTrue,
    );
    expect(
      SecurityUtils.isSafeApiBaseUrl('http://localhost:8092/api', isReleaseMode: true),
      isTrue,
    );
    expect(
      SecurityUtils.isSafeApiBaseUrl('http://127.0.0.1:8092/api', isReleaseMode: true),
      isTrue,
    );
    expect(
      SecurityUtils.isSafeApiBaseUrl('http://10.0.2.2:3000/api', isReleaseMode: true),
      isFalse,
    );
    expect(
      SecurityUtils.isSafeApiBaseUrl('http://evil.example.com/api', isReleaseMode: true),
      isFalse,
    );
    expect(
      SecurityUtils.isSafeApiBaseUrl('http://10.0.2.2:3000/api', isReleaseMode: false),
      isTrue,
    );
  });

  test('isPlaceholderDownloadUrl menolak URL template USERNAME', () {
    expect(
      SecurityUtils.isPlaceholderDownloadUrl(
        'https://github.com/USERNAME/absensi-smpn292/releases/latest/download/absensi-smpn292.apk',
      ),
      isTrue,
    );
    expect(
      SecurityUtils.isPlaceholderDownloadUrl(
        'https://github.com/smpn292/absensi/releases/download/v1.0.0/app.apk',
      ),
      isFalse,
    );
  });

  test('validatePasswordStrength memeriksa panjang, huruf+angka, dan beda dari sandi lama', () {
    expect(SecurityUtils.validatePasswordStrength(''), isNotNull);
    expect(SecurityUtils.validatePasswordStrength('abc1234'), isNotNull);
    expect(SecurityUtils.validatePasswordStrength('abcdefgh'), isNotNull);
    expect(SecurityUtils.validatePasswordStrength('12345678'), isNotNull);
    expect(
      SecurityUtils.validatePasswordStrength('Smpn292OK', oldPassword: 'Smpn292OK'),
      isNotNull,
    );
    expect(
      SecurityUtils.validatePasswordStrength('Smpn292OK', oldPassword: 'OldPass99'),
      isNull,
    );
  });

  test('sanitizeFileName menghapus path traversal dan karakter berbahaya', () {
    expect(SecurityUtils.sanitizeFileName('../../evil/shell.php'), 'shell.php');
    expect(SecurityUtils.sanitizeFileName(r'C:\Users\x\surat sakit (1).pdf'), 'surat_sakit_1_.pdf');
    expect(SecurityUtils.sanitizeFileName('..//..', fallback: 'aman.pdf'), 'aman.pdf');
  });

  test('validateUploadedFile memverifikasi magic bytes dan batas ukuran', () {
    final validJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
    final validPng = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00]);
    final validPdf = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34]);
    final spoofedHtml = Uint8List.fromList('<html><script>alert(1)</script></html>'.codeUnits);

    final jpgRes = SecurityUtils.validateUploadedFile(
      fileName: '../foto.jpg',
      bytes: validJpeg,
      allowedExtensions: const {'jpg', 'jpeg', 'png'},
    );
    expect(jpgRes.contentType, 'image/jpeg');
    expect(jpgRes.safeFileName, 'foto.jpg');

    final pngRes = SecurityUtils.validateUploadedFile(
      fileName: 'scan.jpg',
      bytes: validPng,
      allowedExtensions: const {'jpg', 'jpeg', 'png'},
    );
    expect(pngRes.contentType, 'image/png');
    expect(pngRes.safeFileName, 'scan.jpg.png');

    final pdfRes = SecurityUtils.validateUploadedFile(
      fileName: 'surat_dokter.pdf',
      bytes: validPdf,
      allowedExtensions: const {'jpg', 'jpeg', 'png', 'pdf'},
    );
    expect(pdfRes.contentType, 'application/pdf');

    expect(
      () => SecurityUtils.validateUploadedFile(
        fileName: 'palsu.pdf',
        bytes: spoofedHtml,
        allowedExtensions: const {'pdf'},
      ),
      throwsA(isA<FormatException>()),
    );

    expect(
      () => SecurityUtils.validateUploadedFile(
        fileName: 'besar.jpg',
        bytes: Uint8List(5 * 1024 * 1024 + 1),
        allowedExtensions: const {'jpg'},
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('validateExportDateRange dan isValidIsoDate menolak tanggal rollover & >31 hari', () {
    expect(SecurityUtils.isValidIsoDate('2026-12-26'), isTrue);
    expect(SecurityUtils.isValidIsoDate('2026-02-31'), isFalse);
    expect(SecurityUtils.isValidIsoDate('../2026-01-01'), isFalse);
    expect(SecurityUtils.validateExportDateRange('2026-12-01', '2026-12-31'), isNull);
    expect(SecurityUtils.validateExportDateRange('2026-11-01', '2026-12-31'), isNotNull);
    expect(SecurityUtils.validateExportDateRange('2026-12-10', '2026-12-01'), isNotNull);
  });

  test('validateGeofenceConfig memeriksa rentang koordinat, radius, akurasi, dan jam WIB', () {
    expect(
      SecurityUtils.validateGeofenceConfig(
        lat: '-6.1595',
        lng: '106.7967',
        radius: '70',
        akurasi: '50',
        batasHadir: '06:30:00',
        batasAlpa: '07:00:00',
        batasPengajuan: '07:30:00',
      ),
      isNull,
    );
    expect(
      SecurityUtils.validateGeofenceConfig(
        lat: '95',
        lng: '106.7967',
        radius: '70',
        akurasi: '50',
        batasHadir: '06:30:00',
        batasAlpa: '07:00:00',
        batasPengajuan: '07:30:00',
      ),
      isNotNull,
    );
    expect(
      SecurityUtils.validateGeofenceConfig(
        lat: '-6.1595',
        lng: '106.7967',
        radius: '70',
        akurasi: '50',
        batasHadir: '07:30:00',
        batasAlpa: '07:00:00',
        batasPengajuan: '07:30:00',
      ),
      isNotNull,
    );
  });

  test('redirectForSession menahan sesi di /splash saat terjadi bootstrapError', () {
    const auth = AuthState(
      isInitializing: false,
      user: null,
      bootstrapError: 'Koneksi ke server gagal.',
    );
    expect(redirectForSession(auth, '/login'), '/splash');
    expect(redirectForSession(auth, '/operator'), '/splash');
    expect(redirectForSession(auth, '/splash'), isNull);
  });

  test('sanitizeUserFacingError menyembunyikan detail internal', () {
    expect(
      SecurityUtils.sanitizeUserFacingError(const FormatException('Format tidak sesuai.')),
      'Format tidak sesuai.',
    );
    expect(
      SecurityUtils.sanitizeUserFacingError(StateError('https://internal.secret/db')),
      'Terjadi kesalahan. Silakan coba lagi.',
    );
  });
}
