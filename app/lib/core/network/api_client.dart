import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import '../preview/preview_mode.dart';
import '../security/security_utils.dart';

class ApiException implements Exception {
  final String code;
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.code = 'API_ERROR', this.statusCode});

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._internal() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 22),
        sendTimeout: const Duration(seconds: 22),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (!SecurityUtils.isSafeApiBaseUrl(
            AppConfig.apiBaseUrl,
            isReleaseMode: kReleaseMode,
          )) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.badResponse,
                error: 'INSECURE_API_URL',
                message: 'Konfigurasi alamat server tidak aman (wajib HTTPS).',
              ),
            );
            return;
          }
          final token = await getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final isLoginCall = error.requestOptions.path.endsWith('/auth/login');
          if (error.response?.statusCode == 401 && !isLoginCall) {
            await clearToken();
            onSessionExpired?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  static final ApiClient instance = ApiClient._internal();
  static const _tokenKey = 'smpn292_access_token';
  static const _deviceIdKey = 'smpn292_device_id';
  static final _rng = Random();

  /// Dipasang oleh AuthNotifier; dipanggil saat server menjawab 401 pada sesi yang sedang berjalan.
  void Function()? onSessionExpired;

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  late final Dio _dio;

  // Cache memori agar tidak mendekripsi FlutterSecureStorage berulang kali tiap request.
  String? _cachedToken;
  String? _cachedDeviceId;

  Future<String?> getToken() async {
    if (_cachedToken != null) return _cachedToken;
    try {
      _cachedToken = await _storage.read(key: _tokenKey);
      return _cachedToken;
    } catch (_) {
      try {
        await _storage.delete(key: _tokenKey);
      } catch (_) {}
      _cachedToken = null;
      return null;
    }
  }

  Future<void> saveToken(String token) async {
    _cachedToken = token;
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<void> clearToken() async {
    _cachedToken = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
  }

  Future<String> getOrCreateDeviceId() async {
    if (_cachedDeviceId != null && _cachedDeviceId!.isNotEmpty) {
      return _cachedDeviceId!;
    }
    try {
      final existing = await _storage.read(key: _deviceIdKey);
      if (existing != null && existing.isNotEmpty) {
        _cachedDeviceId = existing;
        return existing;
      }
    } catch (_) {
      try {
        await _storage.delete(key: _deviceIdKey);
      } catch (_) {}
    }
    final generated = const Uuid().v4();
    await _storage.write(key: _deviceIdKey, value: generated);
    _cachedDeviceId = generated;
    return generated;
  }

  dynamic _unwrapResponse(Response response) {
    final body = response.data;
    if (body is Map<String, dynamic>) {
      if (body['success'] == true) {
        return body['data'];
      }
      final err = body['error'] as Map<String, dynamic>?;
      throw ApiException(
        err?['message']?.toString() ?? 'Permintaan gagal diproses.',
        code: err?['code']?.toString() ?? 'API_ERROR',
        statusCode: response.statusCode,
      );
    }
    return body;
  }

  ApiException _mapDioError(DioException e) {
    if (e.error == 'INSECURE_API_URL') {
      return ApiException(
        'Konfigurasi alamat server tidak aman (wajib HTTPS).',
        code: 'INSECURE_API_URL',
      );
    }
    final data = e.response?.data;
    if (data is Map<String, dynamic> && data['error'] is Map<String, dynamic>) {
      final err = data['error'] as Map<String, dynamic>;
      return ApiException(
        err['message']?.toString() ?? 'Terjadi kesalahan pada server.',
        code: err['code']?.toString() ?? 'API_ERROR',
        statusCode: e.response?.statusCode,
      );
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.connectionError) {
      return ApiException(
        'Koneksi ke server gagal. Periksa jaringan Anda dan coba lagi.',
        code: 'NETWORK_ERROR',
      );
    }
    if (kDebugMode) {
      debugPrint('[ApiClient] DioException (${e.response?.statusCode}): ${e.message}');
    }
    return ApiException(
      'Terjadi kesalahan tidak terduga. Silakan coba lagi.',
      code: 'UNKNOWN_ERROR',
      statusCode: e.response?.statusCode,
    );
  }

  bool _isTransientError(DioException e) {
    final status = e.response?.statusCode;
    if (status != null) {
      return status == 502 || status == 503 || status == 504;
    }
    return e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError;
  }

  Future<T> _withTransientRetry<T>(Future<T> Function() fn) async {
    const delaysMs = [400, 900];
    for (var attempt = 0; ; attempt++) {
      try {
        return await fn();
      } on DioException catch (e) {
        if (attempt >= delaysMs.length || !_isTransientError(e)) {
          rethrow;
        }
        final jitter = _rng.nextInt(250);
        await Future<void>.delayed(Duration(milliseconds: delaysMs[attempt] + jitter));
      }
    }
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    if (kPreviewMode) {
      return handlePreviewRequest('GET', path, query: query);
    }
    try {
      return await _withTransientRetry(() async {
        final res = await _dio.get(path, queryParameters: query);
        return _unwrapResponse(res);
      });
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<dynamic> post(String path, {dynamic data}) async {
    if (kPreviewMode) {
      return handlePreviewRequest('POST', path, data: data);
    }
    try {
      if (path == '/absensi/gps') {
        return await _withTransientRetry(() async {
          final res = await _dio.post(path, data: data);
          return _unwrapResponse(res);
        });
      }
      final res = await _dio.post(path, data: data);
      return _unwrapResponse(res);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<dynamic> put(String path, {dynamic data}) async {
    if (kPreviewMode) {
      return handlePreviewRequest('PUT', path, data: data);
    }
    try {
      final res = await _dio.put(path, data: data);
      return _unwrapResponse(res);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<dynamic> patch(String path, {dynamic data}) async {
    if (kPreviewMode) {
      return handlePreviewRequest('PATCH', path, data: data);
    }
    try {
      final res = await _dio.patch(path, data: data);
      return _unwrapResponse(res);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<dynamic> delete(String path) async {
    if (kPreviewMode) {
      return handlePreviewRequest('DELETE', path);
    }
    try {
      final res = await _dio.delete(path);
      return _unwrapResponse(res);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<Uint8List> getBytes(String path, {Map<String, dynamic>? query}) async {
    if (kPreviewMode) {
      return handlePreviewBytes();
    }
    try {
      return await _withTransientRetry(() async {
        final res = await _dio.get<List<int>>(
          path,
          queryParameters: query,
          options: Options(responseType: ResponseType.bytes),
        );
        return Uint8List.fromList(res.data ?? const []);
      });
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<String> uploadToSignedStorage({
    required String jenis,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    if (kPreviewMode) {
      return 'preview/$fileName';
    }
    final safeName = SecurityUtils.sanitizeFileName(fileName, fallback: 'lampiran');
    final signed = await post('/storage/signed-upload', data: {
      'jenis': jenis,
      'fileName': safeName,
    }) as Map<String, dynamic>;

    final signedUrl = signed['signedUrl']?.toString() ?? '';
    final path = signed['path']?.toString() ?? '';

    if (!SecurityUtils.isSafeExternalUrl(signedUrl)) {
      throw ApiException(
        'Alamat unggah dari server tidak valid atau tidak aman.',
        code: 'UNSAFE_UPLOAD_URL',
      );
    }
    if (path.isEmpty) {
      throw ApiException(
        'Path penyimpanan tidak dikembalikan oleh server.',
        code: 'INVALID_UPLOAD_PATH',
      );
    }

    final maxBytes = (signed['maxBytes'] as num?)?.toInt();
    if (maxBytes != null && bytes.length > maxBytes) {
      final mb = (maxBytes / (1024 * 1024)).toStringAsFixed(0);
      throw ApiException(
        'Ukuran berkas terlalu besar (maksimal $mb MB). Perkecil atau pilih berkas lain.',
        code: 'FILE_TOO_LARGE',
      );
    }

    final rawDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 25),
      ),
    );
    try {
      await rawDio.put(
        signedUrl,
        data: bytes,
        options: Options(headers: {'Content-Type': contentType}),
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }

    return path;
  }
}
