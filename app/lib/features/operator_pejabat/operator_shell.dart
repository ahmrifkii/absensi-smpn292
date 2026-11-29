import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/smpn_widgets.dart';
import 'lokasi_gps_screen.dart';
import 'master_data_screen.dart';
import 'monitoring_sekolah_screen.dart';

class OperatorShell extends ConsumerStatefulWidget {
  const OperatorShell({super.key});

  @override
  ConsumerState<OperatorShell> createState() => _OperatorShellState();
}

class _OperatorShellState extends ConsumerState<OperatorShell> {
  int _index = 0;

  String _headerTitleForRole(String? role) {
    switch (role) {
      case 'KEPALA_SEKOLAH':
        return 'Ruang kepala sekolah';
      case 'WAKIL_KEPALA_SEKOLAH':
        return 'Ruang wakil kepala sekolah';
      default:
        return 'Ruang operator';
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final isOperator = user?.role == 'OPERATOR';

    final items = <({String label, Widget page})>[
      (label: 'Data lokasi GPS', page: const LokasiGpsScreen(isWaliKelasScope: false)),
      (label: 'Monitoring sekolah', page: const MonitoringSekolahScreen()),
      if (isOperator) (label: 'Master data', page: const MasterDataScreen()),
    ];

    final activeIndex = _index >= items.length ? 0 : _index;

    return DesktopSidebarShell(
      roleHeader: _headerTitleForRole(user?.role),
      userName: user?.nama ?? 'Operator SMPN 292',
      menuLabels: items.map((e) => e.label).toList(),
      activeIndex: activeIndex,
      onSelect: (v) => setState(() => _index = v),
      onLogout: () => ref.read(authProvider.notifier).logout(),
      body: items[activeIndex].page,
    );
  }
}
