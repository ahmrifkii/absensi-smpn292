import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/smpn_widgets.dart';
import '../auth/change_password_screen.dart';

class SiswaProfilScreen extends ConsumerWidget {
  const SiswaProfilScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final user = ref.watch(authProvider).user;

    return Column(
      children: [
        const FigmaPageHeader(
          title: 'Profil & Layanan',
          subtitle: 'SMP Negeri 292 Jakarta Barat',
          showBrandLogo: true,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              LiquidGlassBox(
                borderRadius: AppRadius.lg,
                padding: const EdgeInsets.all(20),
                borderColor: p.primary.withValues(alpha: p.isDark ? 0.35 : 0.22),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: p.secondaryContainer,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: p.isDark
                              ? AppBrandColors.crestGold.withValues(alpha: 0.5)
                              : AppBrandColors.crestNavy.withValues(alpha: 0.22),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        inisialNama(user?.nama ?? 'S'),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: p.onSecondaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.nama ?? '-',
                            style: TextStyle(
                              color: p.onSurface,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Kelas ${user?.siswaNamaKelas ?? '-'}',
                            style: TextStyle(
                              color: p.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'ID Login: ${user?.username ?? '-'}',
                            style: AppTheme.monoStyle(context, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Layanan Siswa',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: p.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              _menuTile(
                context,
                icon: Icons.event_note_outlined,
                title: 'Pengajuan Sakit / Izin',
                subtitle: 'Unggah surat dokter, surat rawat inap, surat orang tua, atau pemberitahuan (maks 07:30 WIB).',
                onTap: () => context.push('/siswa/izin'),
              ),
              const SizedBox(height: 10),
              _menuTile(
                context,
                icon: Icons.report_problem_outlined,
                title: 'Laporkan Kendala Absensi',
                subtitle: 'HP rusak, tidak ada kuota, atau kendala darurat ke wali kelas.',
                onTap: () => context.push('/siswa/kendala'),
              ),
              const SizedBox(height: 10),
              _menuTile(
                context,
                icon: Icons.lock_reset_rounded,
                title: 'Ubah Kata Sandi',
                subtitle: 'Ganti kata sandi akun Anda kapan saja agar tetap aman dan mudah diingat.',
                onTap: () => showChangePasswordDialog(context),
              ),
              const SizedBox(height: 22),
              SecondaryActionButton(
                label: 'Keluar dari akun',
                icon: Icons.logout_rounded,
                isDestructive: true,
                onPressed: () => ref.read(authProvider.notifier).logout(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _menuTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final p = context.palette;
    return SmpnCard(
      radius: AppRadius.lg,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, size: 20, color: p.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant, height: 1.4),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      'Buka menu',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: p.primary,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(Icons.chevron_right_rounded, size: 16, color: p.primary),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
