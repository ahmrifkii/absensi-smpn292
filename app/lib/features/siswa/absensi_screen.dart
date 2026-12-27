import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/liquid_theme_switcher.dart';
import '../../core/widgets/smpn_logo_crest.dart';
import '../../core/widgets/smpn_widgets.dart';

class AbsensiScreen extends ConsumerStatefulWidget {
  final VoidCallback? onOpenGpsTab;
  final VoidCallback? onOpenRiwayatTab;

  const AbsensiScreen({
    super.key,
    this.onOpenGpsTab,
    this.onOpenRiwayatTab,
  });

  @override
  ConsumerState<AbsensiScreen> createState() => _AbsensiScreenState();
}

class _AbsensiScreenState extends ConsumerState<AbsensiScreen> {
  Map<String, dynamic>? _today;
  bool _loading = true;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      final data = await ApiClient.instance.get('/absensi/hari-ini') as Map<String, dynamic>;
      if (mounted) {
        setState(() => _today = data);
      }
    } catch (e) {
      if (mounted) setState(() => _errorMsg = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openKendalaOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (ctx) {
        final p = ctx.palette;
        return LiquidGlassBox(
          blur: kOverlayBlur,
          borderRadius: AppRadius.lg,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Bantuan & Pengajuan Lain',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w400,
                      color: p.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pilih tindakan sesuai kondisi Anda hari ini.',
                    style: TextStyle(fontSize: 13, color: p.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  PrimaryActionButton(
                    label: 'Laporkan kendala perangkat / GPS',
                    icon: Icons.report_problem_outlined,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      context.push('/siswa/kendala');
                    },
                  ),
                  const SizedBox(height: 10),
                  SecondaryActionButton(
                    label: 'Ajukan surat Sakit / Izin',
                    icon: Icons.event_note_outlined,
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      final changed = await context.push<bool>('/siswa/izin');
                      if (changed == true) await _loadStatus();
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = ref.watch(authProvider).user;

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: p.primary));
    }

    final status = _today?['status']?.toString() ?? 'BELUM_ABSEN';
    final jamAbsen = formatJamMenit(_today?['jamAbsen']?.toString());
    final tanggalStr = _today?['tanggal']?.toString();
    final hariEfektif = _today?['hariEfektif'] == true;
    final ketNonEfektif = _today?['keteranganHariNonEfektif']?.toString();
    final fotoAktif = _today?['pengajuanFotoAktif'] as Map<String, dynamic>?;
    final fotoPending = fotoAktif?['status'] == 'PENDING';
    final isFinal =
        status == 'HADIR' || status == 'TELAT' || status == 'SAKIT' || status == 'IZIN';

    String heroStatusKey = status;
    String heroPillLabel = AppTheme.statusLabel(status).toUpperCase();
    String heroHeadline = 'Mulai hari dengan hadir.';

    if (fotoPending) {
      heroStatusKey = 'PENDING';
      heroPillLabel = 'MENUNGGU';
      heroHeadline = 'Pengajuan foto sedang diperiksa.';
    } else if (status == 'HADIR') {
      heroHeadline = 'Kehadiran tercatat ($jamAbsen WIB).';
    } else if (status == 'TELAT') {
      heroHeadline = 'Tercatat terlambat ($jamAbsen WIB).';
    } else if (status == 'SAKIT' || status == 'IZIN') {
      heroHeadline = 'Status hari ini: ${AppTheme.statusLabel(status)}.';
    } else if (status == 'ALPA') {
      heroHeadline = 'Batas waktu absensi hari ini berakhir.';
    } else if (!hariEfektif) {
      heroHeadline = 'Hari non-efektif ($ketNonEfektif).';
    }

    final heroStyle = AppTheme.statusStyle(context, heroStatusKey);
    final now = DateTime.now();
    final firstName = namaDepan(user?.nama ?? 'Siswa');
    final initials = inisialNama(user?.nama ?? 'Siswa');

    return RefreshIndicator(
      color: p.primary,
      onRefresh: _loadStatus,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        children: [
          // Header: Logo Medallion SMPN 292 (kiri) + Theme Switcher & Avatar (kanan)
          Row(
            children: [
              const LogoCrestBadge.mobileHeader(),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SMP Negeri 292',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: p.onSurface,
                      ),
                    ),
                    Text(
                      'Jakarta Barat',
                      style: TextStyle(fontSize: 12, color: p.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const LiquidThemeSwitcher(),
              const SizedBox(width: 8),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: p.secondaryContainer,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: p.isDark
                        ? AppBrandColors.crestGold.withValues(alpha: 0.45)
                        : AppBrandColors.crestNavy.withValues(alpha: 0.25),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Text(
            '${greetingByHour(now.hour)}, $firstName',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 26,
              fontWeight: FontWeight.w400,
              height: 32 / 26,
              letterSpacing: -0.25,
              color: p.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            formatTanggalLengkapStr(tanggalStr),
            style: TextStyle(fontSize: 13, color: p.onSurfaceVariant),
          ),
          const SizedBox(height: 12),

          // Hero Card Status Royal Sapphire Liquid Glass
          LiquidGlassBox(
            borderRadius: AppRadius.lg,
            padding: const EdgeInsets.all(16),
            borderColor: heroStyle.border,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    StatusPill.fromStatus(
                      heroStatusKey,
                      labelOverride: heroPillLabel,
                      showDot: true,
                    ),
                    Text(
                      'Kelas ${user?.siswaNamaKelas ?? '-'}',
                      style: AppTheme.monoStyle(
                        context,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: p.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  heroHeadline,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    color: p.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    height: 28 / 20,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Text(
            'Absensi hari ini',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: p.onSurface,
            ),
          ),
          const SizedBox(height: 10),

          SmpnCard(
            radius: AppRadius.lg,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.secondaryContainer,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: p.isDark
                          ? AppBrandColors.crestGold.withValues(alpha: 0.4)
                          : p.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Icon(
                    Icons.location_on_outlined,
                    color: p.isDark ? AppBrandColors.crestGold : p.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gunakan lokasi sekolah',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: p.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Foto tidak diperlukan untuk absen GPS.',
                        style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          PrimaryActionButton(
            label: 'Absen dengan GPS',
            icon: Icons.my_location_rounded,
            onPressed: (!hariEfektif || isFinal || fotoPending)
                ? null
                : () {
                    if (widget.onOpenGpsTab != null) {
                      widget.onOpenGpsTab!();
                    } else {
                      context.push('/siswa/gps');
                    }
                  },
          ),
          const SizedBox(height: 10),
          SecondaryActionButton(
            label: 'Ajukan dengan foto',
            icon: Icons.photo_camera_outlined,
            onPressed: (!hariEfektif || isFinal || fotoPending)
                ? null
                : () async {
                    final changed = await context.push<bool>('/siswa/foto');
                    if (changed == true) await _loadStatus();
                  },
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Alternatif foto perlu persetujuan admin/guru.',
              style: TextStyle(fontSize: 12, color: p.onSurfaceVariant),
            ),
          ),

          if (_errorMsg != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.errorContainer,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(
                _errorMsg!,
                style: TextStyle(color: p.onErrorContainer, fontSize: 13),
              ),
            ),
          ],

          const SizedBox(height: 16),
          SmpnCard(
            radius: AppRadius.lg,
            padding: const EdgeInsets.all(16),
            onTap: _openKendalaOptions,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ada kendala lain?',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: p.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Laporkan kendala atau hubungi wali kelas',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: p.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: p.primary, size: 22),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
