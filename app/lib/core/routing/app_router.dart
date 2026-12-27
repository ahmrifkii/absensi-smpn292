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
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/smpn_logo_crest.dart';
import '../widgets/smpn_widgets.dart';

int waliTabIndexFromQuery(String? tab) {
  switch (tab?.trim().toLowerCase()) {
    case 'dasbor':
    case 'dashboard':
      return 1;
    case 'izin':
    case 'sakit':
      return 2;
    case 'kendala':
      return 3;
    case 'gps':
    case 'lokasi':
      return 4;
    case 'antrean':
    case 'foto':
    default:
      return 0;
  }
}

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

String? redirectForSession(AuthState auth, String location) {
  if (auth.isInitializing) {
    return location == '/splash' ? null : '/splash';
  }

  // Tahan di /splash bila token lokal ada namun verifikasi server gagal (non-401).
  if (auth.bootstrapError != null && auth.user == null) {
    return location == '/splash' ? null : '/splash';
  }

  final user = auth.user;
  if (user == null) {
    return location == '/login' ? null : '/login';
  }

  if (user.mustChangePassword) {
    return location == '/ganti-password' ? null : '/ganti-password';
  }

  final targetHome = homeRouteForRole(user.role);
  if (location == targetHome) return null;
  if (location == '/login' || location == '/splash' || location == '/ganti-password') {
    return targetHome;
  }

  if (targetHome == '/login' || !location.startsWith('$targetHome/')) {
    return targetHome;
  }

  return null;
}

class _SplashSessionScreen extends ConsumerWidget {
  const _SplashSessionScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final p = context.palette;

    if (auth.bootstrapError == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LogoCrestBadge.loginHero(),
              const SizedBox(height: 20),
              CircularProgressIndicator(color: p.primary),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: LiquidGlassBox(
              borderRadius: AppRadius.xl,
              blur: 24,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LogoCrestBadge.mobileHeader(),
                  const SizedBox(height: 16),
                  Text(
                    'Koneksi ke server terputus',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 20,
                      fontWeight: FontWeight.w400,
                      color: p.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    auth.bootstrapError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13.5,
                      color: p.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  PrimaryActionButton(
                    label: 'Coba sambung ulang',
                    icon: Icons.refresh_rounded,
                    onPressed: () => ref.read(authProvider.notifier).bootstrap(),
                  ),
                  const SizedBox(height: 10),
                  SecondaryActionButton(
                    label: 'Keluar dari sesi',
                    icon: Icons.logout_rounded,
                    isDestructive: true,
                    onPressed: () => ref.read(authProvider.notifier).logout(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      final location = state.matchedLocation;
      return redirectForSession(auth, location);
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, __) => const _SplashSessionScreen(),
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
        builder: (_, state) => WaliShell(
          initialTab: waliTabIndexFromQuery(state.uri.queryParameters['tab']),
        ),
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
