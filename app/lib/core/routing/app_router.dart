import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/admin/admin_antrean_foto_screen.dart';
import '../../features/auth/change_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/operator_pejabat/operator_shell.dart';
import '../../features/siswa/gps_validasi_screen.dart';
import '../../features/siswa/kendala_screen.dart';
import '../../features/siswa/pengajuan_foto_screen.dart';
import '../../features/siswa/pengajuan_izin_screen.dart';
import '../../features/siswa/siswa_shell.dart';
import '../../features/wali_kelas/wali_shell.dart';
import '../auth/auth_provider.dart';

String homeRouteForRole(String role) {
  switch (role) {
    case 'SISWA':
      return '/siswa';
    case 'WALI_KELAS':
      return '/wali';
    case 'ADMIN':
      return '/admin';
    case 'OPERATOR':
    case 'KEPALA_SEKOLAH':
    case 'WAKIL_KEPALA_SEKOLAH':
      return '/operator';
    default:
      return '/login';
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      final location = state.matchedLocation;

      if (auth.isInitializing) {
        return location == '/splash' ? null : '/splash';
      }

      final user = auth.user;
      if (user == null) {
        return location == '/login' ? null : '/login';
      }

      // AUDIT FIX: akun dengan kata sandi sementara wajib menggantinya lebih dulu.
      if (user.mustChangePassword) {
        return location == '/ganti-password' ? null : '/ganti-password';
      }

      final targetHome = homeRouteForRole(user.role);
      if (location == '/login' || location == '/splash' || location == '/ganti-password') {
        return targetHome;
      }

      if (!location.startsWith(targetHome)) {
        return targetHome;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, __) => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/ganti-password',
        builder: (_, __) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/siswa',
        builder: (_, __) => const SiswaShell(),
        routes: [
          GoRoute(
            path: 'foto',
            builder: (_, __) => const PengajuanFotoScreen(),
          ),
          GoRoute(
            path: 'gps',
            builder: (_, __) => const GpsValidasiScreen(wrapInMobileFrame: true),
          ),
          GoRoute(
            path: 'izin',
            builder: (_, __) => const PengajuanIzinScreen(),
          ),
          GoRoute(
            path: 'kendala',
            builder: (_, __) => const KendalaScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/wali',
        builder: (_, __) => const WaliShell(),
      ),
      GoRoute(
        path: '/admin',
        builder: (_, __) => const AdminAntreanFotoScreen(),
      ),
      GoRoute(
        path: '/operator',
        builder: (_, __) => const OperatorShell(),
      ),
    ],
  );
});
