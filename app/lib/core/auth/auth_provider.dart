import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/user_model.dart';
import '../network/api_client.dart';
import '../preview/preview_mode.dart';
import '../services/native_fcm_service.dart';
import '../services/web_notification_bridge.dart';

class AuthState {
  final bool isInitializing;
  final UserProfile? user;
  final String? bootstrapError;

  const AuthState({
    this.isInitializing = true,
    this.user,
    this.bootstrapError,
  });

  AuthState copyWith({
    bool? isInitializing,
    UserProfile? user,
    bool clearUser = false,
    String? bootstrapError,
    bool clearBootstrapError = false,
  }) {
    return AuthState(
      isInitializing: isInitializing ?? this.isInitializing,
      user: clearUser ? null : (user ?? this.user),
      bootstrapError: clearBootstrapError ? null : (bootstrapError ?? this.bootstrapError),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(const AuthState()) {
    ApiClient.instance.onSessionExpired = _handleSessionExpired;
    bootstrap();
  }

  void _handleSessionExpired() {
    if (state.user != null || state.bootstrapError != null) {
      state = const AuthState(isInitializing: false, user: null);
    }
  }

  Future<void> bootstrap() async {
    if (kPreviewMode) {
      state = const AuthState(isInitializing: false, user: null);
      return;
    }
    state = const AuthState(isInitializing: true, user: null);
    try {
      final token = await ApiClient.instance.getToken();
      if (token == null || token.isEmpty) {
        state = const AuthState(isInitializing: false, user: null);
        return;
      }
      final data = await ApiClient.instance.get('/auth/me') as Map<String, dynamic>;
      state = AuthState(isInitializing: false, user: UserProfile.fromJson(data));
    } catch (e) {
      // Hanya hapus token bila server menyatakan sesi tidak sah (401).
      // Pada gangguan jaringan/5xx, tahan di layar splash agar tidak menyisakan
      // sesi laten yang bisa terbuka sendiri oleh pengguna berikutnya di komputer bersama.
      if (e is ApiException && e.statusCode == 401) {
        await ApiClient.instance.clearToken();
        state = const AuthState(isInitializing: false, user: null);
        return;
      }
      state = AuthState(
        isInitializing: false,
        user: null,
        bootstrapError: e is ApiException
            ? e.message
            : 'Tidak dapat memverifikasi sesi ke server. Periksa koneksi Anda.',
      );
    }
  }

  Future<void> changePassword(String passwordLama, String passwordBaru) async {
    final data = await ApiClient.instance.post('/auth/change-password', data: {
      'passwordLama': passwordLama,
      'passwordBaru': passwordBaru,
    }) as Map<String, dynamic>;
    await ApiClient.instance.saveToken(data['accessToken'] as String);
    // Hanya muat ulang AuthState bila sedang di alur wajib ganti sandi pertama,
    // agar perubahan sukarela dari profil/sidebar tidak me-reset tab aktif di GoRouter.
    if (state.user?.mustChangePassword == true) {
      final me = await ApiClient.instance.get('/auth/me') as Map<String, dynamic>;
      state = AuthState(isInitializing: false, user: UserProfile.fromJson(me));
    }
  }

  Future<void> login(String username, String password) async {
    String? deviceId;
    if (!kIsWeb) {
      deviceId = await ApiClient.instance.getOrCreateDeviceId();
    }

    final data = await ApiClient.instance.post('/auth/login', data: {
      'username': username.trim(),
      'password': password,
      if (deviceId != null) 'deviceId': deviceId,
    }) as Map<String, dynamic>;

    final token = data['accessToken'] as String;
    await ApiClient.instance.saveToken(token);
    final profile = UserProfile.fromJson(data['user'] as Map<String, dynamic>);
    state = AuthState(isInitializing: false, user: profile);
  }

  Future<void> logout() async {
    if (kPreviewMode) {
      state = const AuthState(isInitializing: false, user: null);
      return;
    }
    try {
      await unregisterNativeFcmToken();
    } catch (_) {}
    try {
      final endpoint = await unsubscribeWebPushLocally();
      if (endpoint != null && endpoint.isNotEmpty) {
        await ApiClient.instance.post(
          '/notifikasi/web-push-unsubscribe',
          data: {'endpoint': endpoint},
        );
      }
    } catch (_) {}
    try {
      await ApiClient.instance.post('/auth/logout');
    } catch (_) {}
    await ApiClient.instance.clearToken();
    state = const AuthState(isInitializing: false, user: null);
  }

  /// Khusus mode pratinjau (`PREVIEW_MODE=true`) untuk berpindah peran dengan cepat.
  void switchPreviewRole(String? role) {
    if (!kPreviewMode) return;
    if (role == null) {
      state = const AuthState(isInitializing: false, user: null);
    } else {
      state = AuthState(
        isInitializing: false,
        user: UserProfile.fromJson(previewUserForRole(role)),
      );
    }
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
