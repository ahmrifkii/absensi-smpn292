import 'package:flutter/foundation.dart';

/// Kumpulan utilitas validasi dan sanitasi keamanan sisi client
/// untuk Portal Absensi SMP Negeri 292 Jakarta Barat.
class SecurityUtils {
  SecurityUtils._();

  static const int defaultMaxUploadBytes = 5 * 1024 * 1024; // 5 MB

  static final RegExp _isoDateRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final RegExp _timeHmsRegex = RegExp(r'^([01]\d|2[0-3]):([0-5]\d):([0-5]\d)$');
  static final RegExp _hasLetterRegex = RegExp(r'[A-Za-z]');
  static final RegExp _hasDigitRegex = RegExp(r'[0-9]');
  static final RegExp _unsafeFileNameChars = RegExp(r'[^a-zA-Z0-9._-]');

  /// Memvalidasi URL eksternal/tautan unduhan/signedUrl.
  /// Wajib skema `https://` (kecuali `allowLocalhost == true` untuk pengujian lokal),
  /// memiliki host valid, tanpa `userInfo`, dan opsional memenuhi `allowedHosts`.
  static bool isSafeExternalUrl(
    String rawUrl, {
    bool allowLocalhost = false,
    Set<String>? allowedHosts,
  }) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return false;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return false;
    }

    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();

    if (scheme == 'https') {
      // Skema aman diterima.
    } else if (scheme == 'http' && allowLocalhost && (host == 'localhost' || host == '127.0.0.1')) {
      // Hanya diizinkan eksplisit untuk loopback lokal.
    } else {
      return false;
    }

    if (allowedHosts != null && allowedHosts.isNotEmpty) {
      final normalized = allowedHosts.map((h) => h.toLowerCase()).toSet();
      final matches = normalized.any((allowed) => host == allowed || host.endsWith('.$allowed'));
      if (!matches) return false;
    }

    return true;
  }

  /// Memvalidasi `API_BASE_URL`.
  /// Pada build rilis (`isReleaseMode == true`), menolak HTTP plaintext remote dan `10.0.2.2`,
  /// hanya mengizinkan `https://` atau loopback lokal (`http://localhost` / `http://127.0.0.1`).
  static bool isSafeApiBaseUrl(String rawUrl, {required bool isReleaseMode}) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return false;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return false;
    }

    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();

    if (scheme == 'https') {
      return true;
    }

    if (scheme == 'http') {
      final isLoopback = host == 'localhost' || host == '127.0.0.1';
      if (isReleaseMode) {
        return isLoopback;
      }
      return isLoopback || host == '10.0.2.2';
    }

    return false;
  }

  /// Mendeteksi URL template/placeholder (seperti `github.com/USERNAME/...`).
  static bool isPlaceholderDownloadUrl(String url) {
    final upper = url.trim().toUpperCase();
    return upper.contains('/USERNAME/') ||
        upper.contains('EXAMPLE.COM') ||
        upper.contains('<BACKEND-ANDA>');
  }

  /// Memvalidasi kekuatan kata sandi (minimal 8 karakter, maks 128, huruf + angka,
  /// dan berbeda dari kata sandi lama bila disediakan).
  static String? validatePasswordStrength(String password, {String? oldPassword}) {
    if (password.isEmpty) {
      return 'Kata sandi baru wajib diisi.';
    }
    if (password.length < 8) {
      return 'Kata sandi baru minimal 8 karakter.';
    }
    if (password.length > 128) {
      return 'Kata sandi maksimal 128 karakter.';
    }
    if (!_hasLetterRegex.hasMatch(password) || !_hasDigitRegex.hasMatch(password)) {
      return 'Kata sandi harus memuat minimal satu huruf dan satu angka.';
    }
    if (oldPassword != null && oldPassword.isNotEmpty && password == oldPassword) {
      return 'Kata sandi baru tidak boleh sama dengan kata sandi lama.';
    }
    return null;
  }

  /// Membersihkan nama berkas dari path traversal (`/`, `\`, `..`) dan karakter berbahaya.
  static String sanitizeFileName(String rawName, {String fallback = 'berkas'}) {
    // Ambil basename saja (pisahkan slash Unix & Windows).
    final normalized = rawName.replaceAll('\\', '/');
    var base = normalized.split('/').last.trim();
    base = base.replaceAll('..', '_');
    base = base.replaceAll(_unsafeFileNameChars, '_');
    base = base.replaceAll(RegExp(r'_+'), '_');
    base = base.replaceAll(RegExp(r'^[._]+|[._]+$'), '');

    if (base.isEmpty) return fallback;
    if (base.length <= 100) return base;

    final dotIndex = base.lastIndexOf('.');
    if (dotIndex > 0 && dotIndex < base.length - 1) {
      final ext = base.substring(dotIndex);
      if (ext.length <= 10) {
        final stem = base.substring(0, 100 - ext.length);
        return '$stem$ext';
      }
    }
    return base.substring(0, 100);
  }

  /// Mendeteksi tipe MIME asli berdasarkan magic bytes isi berkas.
  static ({String ext, String contentType})? _detectFileSignature(Uint8List bytes) {
    // JPEG: FF D8 FF
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return (ext: 'jpg', contentType: 'image/jpeg');
    }
    // PNG: 89 50 4E 47 0D 0A 1A 0A
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return (ext: 'png', contentType: 'image/png');
    }
    // PDF: %PDF- (25 50 44 46 2D)
    if (bytes.length >= 5 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2D) {
      return (ext: 'pdf', contentType: 'application/pdf');
    }
    return null;
  }

  /// Memvalidasi ukuran berkas, ekstensi yang diizinkan, dan magic bytes asli.
  /// Melempar [FormatException] berbahasa Indonesia jika tidak valid.
  static ({String safeFileName, String contentType}) validateUploadedFile({
    required String fileName,
    required Uint8List bytes,
    required Set<String> allowedExtensions,
    int maxBytes = defaultMaxUploadBytes,
  }) {
    if (bytes.isEmpty) {
      throw const FormatException('Berkas kosong atau gagal dibaca.');
    }
    if (bytes.length > maxBytes) {
      final mb = (maxBytes / (1024 * 1024)).toStringAsFixed(0);
      throw FormatException('Ukuran berkas terlalu besar (maksimal $mb MB).');
    }

    final detected = _detectFileSignature(bytes);
    if (detected == null) {
      throw const FormatException(
        'Format berkas tidak dikenali atau rusak. Gunakan berkas JPG, PNG, atau PDF asli.',
      );
    }

    final allowed = allowedExtensions.map((e) => e.toLowerCase()).toSet();
    final isAllowed = allowed.contains(detected.ext) ||
        (detected.ext == 'jpg' && allowed.contains('jpeg'));
    if (!isAllowed) {
      throw FormatException(
        'Jenis berkas .${detected.ext} tidak diizinkan untuk formulir ini.',
      );
    }

    final sanitized = sanitizeFileName(fileName, fallback: 'lampiran.${detected.ext}');
    final lowerSanitized = sanitized.toLowerCase();
    final hasMatchingExt =
        lowerSanitized.endsWith('.${detected.ext}') ||
        (detected.ext == 'jpg' && lowerSanitized.endsWith('.jpeg'));
    final finalName = hasMatchingExt ? sanitized : '$sanitized.${detected.ext}';

    return (safeFileName: finalName, contentType: detected.contentType);
  }

  /// Memvalidasi tanggal kalender nyata berformat `YYYY-MM-DD` (mencegah rollover seperti `2026-02-31`).
  static bool isValidIsoDate(String value) {
    final trimmed = value.trim();
    if (!_isoDateRegex.hasMatch(trimmed)) return false;
    final parts = trimmed.split('-');
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return false;
    if (y < 2000 || y > 2100 || m < 1 || m > 12 || d < 1 || d > 31) return false;
    final dt = DateTime.utc(y, m, d);
    return dt.year == y && dt.month == m && dt.day == d;
  }

  /// Memvalidasi rentang tanggal ekspor Excel (format valid, start <= end, selisih <= maxDays).
  static String? validateExportDateRange(
    String start,
    String end, {
    int maxDays = 31,
  }) {
    final s = start.trim();
    final e = end.trim();
    if (!isValidIsoDate(s)) {
      return 'Tanggal mulai tidak valid. Gunakan format YYYY-MM-DD.';
    }
    if (!isValidIsoDate(e)) {
      return 'Tanggal akhir tidak valid. Gunakan format YYYY-MM-DD.';
    }
    final startDt = DateTime.parse('${s}T00:00:00Z');
    final endDt = DateTime.parse('${e}T00:00:00Z');
    if (endDt.isBefore(startDt)) {
      return 'Tanggal akhir tidak boleh lebih awal dari tanggal mulai.';
    }
    final daysInclusive = endDt.difference(startDt).inDays + 1;
    if (daysInclusive > maxDays) {
      return 'Rentang ekspor maksimal $maxDays hari.';
    }
    return null;
  }

  static int? _parseTimeToSeconds(String value) {
    final match = _timeHmsRegex.firstMatch(value.trim());
    if (match == null) return null;
    final h = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    final s = int.parse(match.group(3)!);
    return h * 3600 + m * 60 + s;
  }

  /// Memvalidasi seluruh parameter konfigurasi geofence dan jam absensi sekolah.
  static String? validateGeofenceConfig({
    required String lat,
    required String lng,
    required String radius,
    required String akurasi,
    required String batasHadir,
    required String batasAlpa,
    required String batasPengajuan,
  }) {
    final latVal = double.tryParse(lat.trim());
    final lngVal = double.tryParse(lng.trim());
    if (latVal == null || !latVal.isFinite || latVal < -90 || latVal > 90) {
      return 'Latitude harus berupa angka valid antara -90 sampai 90.';
    }
    if (lngVal == null || !lngVal.isFinite || lngVal < -180 || lngVal > 180) {
      return 'Longitude harus berupa angka valid antara -180 sampai 180.';
    }
    if (latVal == 0 && lngVal == 0) {
      return 'Koordinat sekolah tidak boleh bernilai (0, 0).';
    }

    final radVal = int.tryParse(radius.trim());
    if (radVal == null || radVal < 10 || radVal > 500) {
      return 'Radius geofence harus berupa bilangan bulat antara 10 sampai 500 meter.';
    }

    final accVal = double.tryParse(akurasi.trim());
    if (accVal == null || !accVal.isFinite || accVal < 5 || accVal > 200) {
      return 'Ambang akurasi GPS harus berupa angka antara 5 sampai 200 meter.';
    }

    final hadirSec = _parseTimeToSeconds(batasHadir);
    final alpaSec = _parseTimeToSeconds(batasAlpa);
    final pengajuanSec = _parseTimeToSeconds(batasPengajuan);

    if (hadirSec == null) {
      return 'Format batas jam hadir harus HH:MM:SS (contoh: 06:30:00).';
    }
    if (alpaSec == null) {
      return 'Format batas jam alpa harus HH:MM:SS (contoh: 07:00:00).';
    }
    if (pengajuanSec == null) {
      return 'Format batas jam pengajuan harus HH:MM:SS (contoh: 07:30:00).';
    }
    if (hadirSec >= alpaSec) {
      return 'Batas jam hadir harus lebih awal daripada batas jam alpa.';
    }

    return null;
  }

  /// Menyaring pesan error teknis mentah agar tidak membocorkan detail internal/URL di mode rilis.
  static String sanitizeUserFacingError(
    Object error, {
    String fallback = 'Terjadi kesalahan. Silakan coba lagi.',
  }) {
    if (error is FormatException) {
      return error.message;
    }
    if (kDebugMode) {
      debugPrint('[SecurityUtils] Error detail: $error');
    }
    return fallback;
  }
}
