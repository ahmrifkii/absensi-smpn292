import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';
import 'absensi_screen.dart';
import 'gps_validasi_screen.dart';
import 'riwayat_screen.dart';
import 'siswa_profil_screen.dart';

class SiswaShell extends ConsumerStatefulWidget {
  const SiswaShell({super.key});

  @override
  ConsumerState<SiswaShell> createState() => _SiswaShellState();
}

class _SiswaShellState extends ConsumerState<SiswaShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      AbsensiScreen(
        onOpenGpsTab: () => setState(() => _index = 1),
        onOpenRiwayatTab: () => setState(() => _index = 2),
      ),
      GpsValidasiScreen(
        onGoHome: () => setState(() => _index = 0),
        onGoRiwayat: () => setState(() => _index = 2),
      ),
      RiwayatScreen(
        onGoHome: () => setState(() => _index = 0),
      ),
      SiswaProfilScreen(
        onOpenGps: () => setState(() => _index = 1),
        onOpenRiwayat: () => setState(() => _index = 2),
      ),
    ];

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: AppTheme.pageBg,
        body: SafeArea(child: pages[_index]),
        bottomNavigationBar: FigmaBottomNav(
          currentIndex: _index,
          labels: const ['Beranda', 'Absensi', 'Riwayat', 'Profil'],
          onTap: (v) => setState(() => _index = v),
        ),
      ),
    );
  }
}
