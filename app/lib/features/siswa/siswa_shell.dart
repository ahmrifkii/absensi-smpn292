import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
      const SiswaProfilScreen(),
    ];

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(child: pages[_index]),
        bottomNavigationBar: FigmaBottomNav(
          currentIndex: _index,
          labels: const ['Beranda', 'Absensi', 'Riwayat', 'Profil'],
          icons: const [
            Icons.home_rounded,
            Icons.location_on_rounded,
            Icons.history_rounded,
            Icons.person_rounded,
          ],
          onTap: (v) => setState(() => _index = v),
        ),
      ),
    );
  }
}
