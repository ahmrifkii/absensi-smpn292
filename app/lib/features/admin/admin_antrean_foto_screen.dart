import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/smpn_widgets.dart';
import '../auth/change_password_screen.dart';
import '../wali_kelas/verifikasi_foto_screen.dart';

class AdminAntreanFotoScreen extends ConsumerWidget {
  const AdminAntreanFotoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final kelasLabel = user?.adminKelasNama.isNotEmpty == true
        ? user!.adminKelasNama.join(', ')
        : 'Belum ada penugasan kelas';
    final width = MediaQuery.sizeOf(context).width;

    if (width >= 900) {
      return DesktopSidebarShell(
        roleHeader: 'Ruang admin verifikator',
        userName: user?.nama ?? 'Admin Verifikasi',
        menuLabels: const ['Antrean foto'],
        menuIcons: const [Icons.pending_actions_rounded],
        activeIndex: 0,
        onSelect: (_) {},
        onChangePassword: () => showChangePasswordDialog(context),
        onLogout: () => ref.read(authProvider.notifier).logout(),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: VerifikasiFotoScreen(
                headerTitle: 'Pengajuan foto',
                headerSubtitle: 'Penugasan Kelas: $kelasLabel',
                showBottomLogout: false,
                showHeaderThemeSwitcher: false,
                showHeaderLogo: false,
              ),
            ),
          ),
        ),
      );
    }

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: VerifikasiFotoScreen(
            headerTitle: 'Pengajuan foto',
            headerSubtitle: 'Admin • $kelasLabel',
            showBottomLogout: true,
          ),
        ),
      ),
    );
  }
}
