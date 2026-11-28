import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';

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
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 25),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  static final ApiClient instance = ApiClient._internal();
  static const _tokenKey = 'smpn292_access_token';
  static const _deviceIdKey = 'smpn292_device_id';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  late final Dio _dio;

  Future<String?> getToken() => _storage.read(key: _tokenKey);

  Future<void> saveToken(String token) => _storage.write(key: _tokenKey, value: token);

  Future<void> clearToken() => _storage.delete(key: _tokenKey);

  Future<String> getOrCreateDeviceId() async {
    final existing = await _storage.read(key: _deviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final generated = const Uuid().v4();
    await _storage.write(key: _deviceIdKey, value: generated);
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
    final data = e.response?.data;
    if (data is Map<String, dynamic> && data['error'] is Map<String, dynamic>) {
      final err = data['error'] as Map<String, dynamic>;
      return ApiException(
        err['message']?.toString() ?? 'Terjadi kesalahan jaringan.',
        code: err['code']?.toString() ?? 'API_ERROR',
        statusCode: e.response?.statusCode,
      );
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return ApiException(
        'Koneksi ke server gagal. Periksa jaringan Anda dan coba lagi.',
        code: 'NETWORK_ERROR',
      );
    }
    return ApiException(
      e.message ?? 'Terjadi kesalahan tidak terduga.',
      code: 'UNKNOWN_ERROR',
      statusCode: e.response?.statusCode,
    );
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      final res = await _dio.get(path, queryParameters: query);
      return _unwrapResponse(res);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<dynamic> post(String path, {dynamic data}) async {
    try {
      final res = await _dio.post(path, data: data);
      return _unwrapResponse(res);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<dynamic> put(String path, {dynamic data}) async {
    try {
      final res = await _dio.put(path, data: data);
      return _unwrapResponse(res);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<dynamic> patch(String path, {dynamic data}) async {
    try {
      final res = await _dio.patch(path, data: data);
      return _unwrapResponse(res);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<dynamic> delete(String path) async {
    try {
      final res = await _dio.delete(path);
      return _unwrapResponse(res);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<Uint8List> getBytes(String path, {Map<String, dynamic>? query}) async {
    try {
      final res = await _dio.get<List<int>>(
        path,
        queryParameters: query,
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(res.data ?? const []);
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
    final signed = await post('/storage/signed-upload', data: {
      'jenis': jenis,
      'fileName': fileName,
    }) as Map<String, dynamic>;

    final signedUrl = signed['signedUrl'] as String;
    final path = signed['path'] as String;

    final rawDio = Dio();
    await rawDio.put(
      signedUrl,
      data: bytes,
      options: Options(headers: {'Content-Type': contentType}),
    );

    return path;
  }
}
