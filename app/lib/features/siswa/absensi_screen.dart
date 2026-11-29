import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Bantuan & Pengajuan Lain',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Pilih tindakan sesuai kondisi Anda hari ini.',
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 16),
              PrimaryActionButton(
                label: 'Laporkan kendala perangkat / GPS',
                onPressed: () {
                  Navigator.of(ctx).pop();
                  context.push('/siswa/kendala');
                },
              ),
              const SizedBox(height: 10),
              SecondaryActionButton(
                label: 'Ajukan surat Sakit / Izin',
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
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;

    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.emeraldPrimary));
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

    String heroPillLabel = AppTheme.statusLabel(status).toUpperCase();
    Color heroPillBg = AppTheme.forestSidebarActive;
    Color heroPillFg = Colors.white;
    String heroHeadline = 'Mulai hari dengan hadir.';

    if (fotoPending) {
      heroPillLabel = 'MENUNGGU';
      heroPillBg = AppTheme.amberSoft;
      heroPillFg = AppTheme.amberText;
      heroHeadline = 'Pengajuan foto sedang diperiksa.';
    } else if (status == 'HADIR') {
      heroPillBg = AppTheme.sageSoft;
      heroPillFg = AppTheme.emeraldPrimary;
      heroHeadline = 'Kehadiran tercatat ($jamAbsen WIB).';
    } else if (status == 'TELAT') {
      heroPillBg = AppTheme.amberSoft;
      heroPillFg = AppTheme.amberText;
      heroHeadline = 'Tercatat terlambat ($jamAbsen WIB).';
    } else if (status == 'SAKIT' || status == 'IZIN') {
      heroPillBg = AppTheme.infoBlueSoft;
      heroPillFg = AppTheme.infoBlueText;
      heroHeadline = 'Status hari ini: ${AppTheme.statusLabel(status)}.';
    } else if (status == 'ALPA') {
      heroPillBg = AppTheme.roseSoft;
      heroPillFg = AppTheme.roseText;
      heroHeadline = 'Batas waktu absensi hari ini berakhir.';
    } else if (!hariEfektif) {
      heroHeadline = 'Hari non-efektif ($ketNonEfektif).';
    }

    final now = DateTime.now();
    final firstName = namaDepan(user?.nama ?? 'Siswa');
    final initials = inisialNama(user?.nama ?? 'Siswa');

    return RefreshIndicator(
      color: AppTheme.emeraldPrimary,
      onRefresh: _loadStatus,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: [
          // Header Sekolah + Avatar sesuai Murid • 02 Beranda.png
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.emeraldPrimary,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const Text(
                  '292',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SMP Negeri 292',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      'Jakarta Barat',
                      style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ),
              CircleAvatar(
                radius: 20,
                backgroundColor: AppTheme.sageSoft,
                child: Text(
                  initials,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.emeraldPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          Text(
            '${greetingByHour(now.hour)}, $firstName',
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formatTanggalLengkapStr(tanggalStr),
            style: const TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 18),

          // Hero Card Deep Forest sesuai Murid • 02 Beranda.png
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.forestDark,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusPill(
                  label: heroPillLabel,
                  bg: heroPillBg,
                  fg: heroPillFg,
                ),
                const SizedBox(height: 14),
                Text(
                  heroHeadline,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Kelas ${user?.siswaNamaKelas ?? '-'} • NIS ${user?.nis ?? '-'}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          const Text(
            'Absensi hari ini',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),

          SmpnCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  color: AppTheme.emeraldPrimary,
                  size: 26,
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gunakan lokasi sekolah',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Foto tidak diperlukan untuk absen GPS.',
                        style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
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
            onPressed: (!hariEfektif || isFinal || fotoPending)
                ? null
                : () async {
                    final changed = await context.push<bool>('/siswa/foto');
                    if (changed == true) await _loadStatus();
                  },
          ),
          const SizedBox(height: 10),
          const Center(
            child: Text(
              'Alternatif foto perlu persetujuan admin/guru.',
              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ),

          if (_errorMsg != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.roseSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _errorMsg!,
                style: const TextStyle(color: AppTheme.roseText, fontSize: 13),
              ),
            ),
          ],

          const SizedBox(height: 18),
          SmpnCard(
            color: AppTheme.oliveSoft,
            borderColor: const Color(0xFFD6E2CD),
            padding: const EdgeInsets.all(16),
            onTap: _openKendalaOptions,
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ada kendala lain?',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Laporkan kendala atau hubungi wali kelas →',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.emeraldPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
