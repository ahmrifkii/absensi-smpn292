import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';
import '../operator_pejabat/lokasi_gps_screen.dart';
import 'dashboard_kelas_screen.dart';
import 'kendala_kelas_screen.dart';
import 'verifikasi_foto_screen.dart';
import 'verifikasi_izin_screen.dart';

class WaliShell extends ConsumerStatefulWidget {
  const WaliShell({super.key});

  @override
  ConsumerState<WaliShell> createState() => _WaliShellState();
}

class _WaliShellState extends ConsumerState<WaliShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final kelasName = user?.waliKelasNamaKelas ?? '-';

    final pages = [
      VerifikasiFotoScreen(
        headerTitle: 'Pengajuan foto',
        headerSubtitle: 'Kelas $kelasName • Wali kelas',
        showBottomLogout: true,
      ),
      const DashboardKelasScreen(),
      const VerifikasiIzinScreen(),
      const KendalaKelasScreen(),
      const LokasiGpsScreen(isWaliKelasScope: true),
    ];

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: AppTheme.pageBg,
        body: SafeArea(child: pages[_index]),
        bottomNavigationBar: FigmaBottomNav(
          currentIndex: _index,
          labels: const ['Antrean', 'Dasbor', 'Izin', 'Kendala', 'GPS'],
          onTap: (v) => setState(() => _index = v),
        ),
      ),
    );
  }
}
