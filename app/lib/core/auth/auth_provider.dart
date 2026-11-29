import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/user_model.dart';
import '../network/api_client.dart';

class AuthState {
  final bool isInitializing;
  final UserProfile? user;

  const AuthState({this.isInitializing = true, this.user});

  AuthState copyWith({bool? isInitializing, UserProfile? user, bool clearUser = false}) {
    return AuthState(
      isInitializing: isInitializing ?? this.isInitializing,
      user: clearUser ? null : (user ?? this.user),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(const AuthState()) {
    ApiClient.instance.onSessionExpired = _handleSessionExpired;
    bootstrap();
  }

  void _handleSessionExpired() {
    if (state.user != null) {
      state = const AuthState(isInitializing: false, user: null);
    }
  }

  Future<void> bootstrap() async {
    try {
      final token = await ApiClient.instance.getToken();
      if (token == null || token.isEmpty) {
        state = const AuthState(isInitializing: false, user: null);
        return;
      }
      final data = await ApiClient.instance.get('/auth/me') as Map<String, dynamic>;
      state = AuthState(isInitializing: false, user: UserProfile.fromJson(data));
    } catch (e) {
      // AUDIT FIX: hanya hapus token bila server menyatakan sesi tidak sah (401). Pada sinyal lemah
      // saat aplikasi dibuka, token dipertahankan agar murid tidak kehilangan sesi tanpa alasan.
      if (e is ApiException && e.statusCode == 401) {
        await ApiClient.instance.clearToken();
      }
      state = const AuthState(isInitializing: false, user: null);
    }
  }

  Future<void> changePassword(String passwordLama, String passwordBaru) async {
    final data = await ApiClient.instance.post('/auth/change-password', data: {
      'passwordLama': passwordLama,
      'passwordBaru': passwordBaru,
    }) as Map<String, dynamic>;
    await ApiClient.instance.saveToken(data['accessToken'] as String);
    final me = await ApiClient.instance.get('/auth/me') as Map<String, dynamic>;
    state = AuthState(isInitializing: false, user: UserProfile.fromJson(me));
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
    try {
      await ApiClient.instance.post('/auth/logout');
    } catch (_) {}
    await ApiClient.instance.clearToken();
    state = const AuthState(isInitializing: false, user: null);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
