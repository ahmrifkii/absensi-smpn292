import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';

class SiswaProfilScreen extends ConsumerWidget {
  final VoidCallback? onOpenGps;
  final VoidCallback? onOpenRiwayat;

  const SiswaProfilScreen({
    super.key,
    this.onOpenGps,
    this.onOpenRiwayat,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;

    return Column(
      children: [
        const FigmaPageHeader(
          title: 'Profil & Layanan',
          subtitle: 'SMP Negeri 292 Jakarta Barat',
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.forestDark,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: AppTheme.sageSoft,
                      child: Text(
                        inisialNama(user?.nama ?? 'S'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.emeraldPrimary,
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
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Kelas ${user?.siswaNamaKelas ?? '-'} • NIS ${user?.nis ?? '-'}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 12.5,
                            ),
                          ),
                          Text(
                            'ID Login: ${user?.username ?? '-'}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Layanan Siswa',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _menuTile(
                title: 'Pengajuan Sakit / Izin',
                subtitle: 'Unggah surat dokter, surat orang tua, atau pemberitahuan (maks 07:30 WIB).',
                onTap: () => context.push('/siswa/izin'),
              ),
              const SizedBox(height: 10),
              _menuTile(
                title: 'Laporkan Kendala Absensi',
                subtitle: 'HP rusak, tidak ada kuota, atau kendala darurat ke wali kelas.',
                onTap: () => context.push('/siswa/kendala'),
              ),
              const SizedBox(height: 10),
              _menuTile(
                title: 'Peta Pengalaman (Panduan Demo)',
                subtitle: 'Ringkasan seluruh skenario absensi harian & verifikasi.',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => _PetaPengalamanScreen(
                        onOpenGps: onOpenGps,
                        onOpenRiwayat: onOpenRiwayat,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
              SecondaryActionButton(
                label: 'Keluar dari akun',
                textColor: AppTheme.roseText,
                onPressed: () => ref.read(authProvider.notifier).logout(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _menuTile({
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return SmpnCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted, height: 1.4),
          ),
          const SizedBox(height: 8),
          const Text(
            'Buka menu →',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.emeraldPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Layar UX Strategy • Peta pengalaman.png
class _PetaPengalamanScreen extends StatelessWidget {
  final VoidCallback? onOpenGps;
  final VoidCallback? onOpenRiwayat;

  const _PetaPengalamanScreen({this.onOpenGps, this.onOpenRiwayat});

  @override
  Widget build(BuildContext context) {
    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: AppTheme.pageBg,
        body: SafeArea(
          child: Column(
            children: [
              FigmaPageHeader(
                title: 'Peta pengalaman',
                subtitle: 'Panduan demo',
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: [
                    const Text(
                      'Absensi harian',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _scenarioCard(
                      title: 'GPS tersedia',
                      subtitle: 'Cek lokasi • kirim • hadir',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenGps?.call();
                      },
                    ),
                    const SizedBox(height: 12),
                    _scenarioCard(
                      title: 'GPS bermasalah',
                      subtitle: 'Coba ulang atau ajukan foto.',
                      onTap: () {
                        Navigator.of(context).pop();
                        context.push('/siswa/foto');
                      },
                    ),
                    const SizedBox(height: 12),
                    _scenarioCard(
                      title: 'Foto disetujui',
                      subtitle: 'Jam masuk mengikuti waktu pengajuan.',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenRiwayat?.call();
                      },
                    ),
                    const SizedBox(height: 12),
                    _scenarioCard(
                      title: 'Foto ditolak',
                      subtitle: 'Alasan muncul pada detail pengajuan.',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenRiwayat?.call();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scenarioCard({
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return SmpnCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 13, color: AppTheme.textMuted)),
          const SizedBox(height: 10),
          const Text(
            'Buka skenario →',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.emeraldPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
