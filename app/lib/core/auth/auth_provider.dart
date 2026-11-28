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
    bootstrap();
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
    } catch (_) {
      await ApiClient.instance.clearToken();
      state = const AuthState(isInitializing: false, user: null);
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
