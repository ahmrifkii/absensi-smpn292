import 'dart:async';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/network/api_client.dart';
import '../../core/security/security_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/smpn_widgets.dart';

class DashboardKelasScreen extends ConsumerStatefulWidget {
  const DashboardKelasScreen({super.key});

  @override
  ConsumerState<DashboardKelasScreen> createState() => _DashboardKelasScreenState();
}

class _DashboardKelasScreenState extends ConsumerState<DashboardKelasScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _inFlight = false;
  String? _error;
  Timer? _pollingTimer;
  static final _rng = Random();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load(silent: true);
      _startPolling();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _pollingTimer?.cancel();
      _pollingTimer = null;
    }
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    final intervalSec = 30 + _rng.nextInt(6);
    _pollingTimer = Timer.periodic(
      Duration(seconds: intervalSec),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (_inFlight) return;
    _inFlight = true;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await ApiClient.instance.get('/dashboard/kelas') as Map<String, dynamic>;
      if (mounted) setState(() => _data = res);
    } catch (e) {
      if (mounted && !silent) setState(() => _error = e.toString());
    } finally {
      _inFlight = false;
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Future<void> _exportExcelDialog() async {
    final today = DateTime.now();
    final startCtrl = TextEditingController(
      text: '${today.year}-${today.month.toString().padLeft(2, '0')}-01',
    );
    final endCtrl = TextEditingController(
      text:
          '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}',
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ekspor Excel (Maks 31 Hari)'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: startCtrl,
                decoration: const InputDecoration(labelText: 'Tanggal mulai (YYYY-MM-DD)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: endCtrl,
                decoration: const InputDecoration(labelText: 'Tanggal akhir (YYYY-MM-DD)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              final start = startCtrl.text.trim();
              final end = endCtrl.text.trim();
              final rangeErr = SecurityUtils.validateExportDateRange(start, end, maxDays: 31);
              if (rangeErr != null) {
                if (mounted) {
                  showAppSnackBar(context, rangeErr, isError: true);
                }
                return;
              }
              try {
                final bytes = await ApiClient.instance.getBytes(
                  '/absensi/ekspor',
                  query: {
                    'tanggalMulai': start,
                    'tanggalAkhir': end,
                  },
                );
                final fileName = SecurityUtils.sanitizeFileName(
                  'rekap_absensi_${start}_sd_$end.xlsx',
                  fallback: 'rekap_absensi.xlsx',
                );
                final savedPath = await FilePicker.platform.saveFile(
                  dialogTitle: 'Simpan Rekap Excel',
                  fileName: fileName,
                  type: FileType.custom,
                  allowedExtensions: ['xlsx'],
                  bytes: bytes,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  final msg = !kIsWeb && savedPath == null
                      ? 'Penyimpanan file dibatalkan.'
                      : 'File Excel berhasil disimpan (${(bytes.length / 1024).toStringAsFixed(1)} KB).';
                  showAppSnackBar(context, msg);
                }
              } catch (e) {
                if (mounted) {
                  showAppSnackBar(context, e.toString(), isError: true);
                }
              }
            },
            child: const Text('Unduh'),
          ),
        ],
      ),
    );
    startCtrl.dispose();
    endCtrl.dispose();
  }

  Widget _buildKpiCard(BuildContext context, String statusKey, String label, int count) {
    final style = AppTheme.statusStyle(context, statusKey);
    return SmpnCard(
      radius: AppRadius.md,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: style.bg.withValues(alpha: context.palette.isDark ? 0.55 : 0.78),
      borderColor: style.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: style.fg,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$count',
            style: AppTheme.monoStyle(
              context,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: style.fg,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSiswaRow(BuildContext context, Map<String, dynamic> s) {
    final p = context.palette;
    final st = s['status'].toString();
    final stStyle = AppTheme.statusStyle(context, st);
    final rawInd = s['indikator'];
    final ind = rawInd is Map ? Map<String, dynamic>.from(rawInd) : const <String, dynamic>{};
    final flags = <String>[];
    if (ind['fotoPendingId'] != null) flags.add('Foto menunggu');
    if (ind['pengajuanPendingId'] != null) {
      flags.add('${ind['pengajuanPendingJenis']} menunggu');
    }
    if (ind['kendalaBaruId'] != null) flags.add('Kendala baru');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SmpnCard(
        radius: AppRadius.md,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: stStyle.bg,
                shape: BoxShape.circle,
                border: Border.all(color: stStyle.border),
              ),
              alignment: Alignment.center,
              child: Text(
                inisialNama(s['nama'].toString()),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: stStyle.fg,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s['nama']}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14.5,
                      color: p.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Jam: ${formatJamMenit(s['jamAbsen']?.toString())} • ${s['metode'] ?? 'Belum ada'}',
                    style: AppTheme.monoStyle(context, fontSize: 11.5),
                  ),
                  if (flags.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Antrean: ${flags.join(', ')}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: p.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusPill.fromStatus(st),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = ref.watch(authProvider).user;
    final rekap = (_data?['rekap'] as Map<String, dynamic>?) ?? {};
    final antrean = (_data?['antrean'] as Map<String, dynamic>?) ?? {};
    final siswa = (_data?['daftarSiswa'] as List<dynamic>?) ?? [];
    final hariEfektif = _data?['hariEfektif'] == true;
    final ketNonEfektif = _data?['keteranganHariNonEfektif']?.toString();

    return Column(
      children: [
        FigmaPageHeader(
          title: 'Dasbor kelas ${user?.waliKelasNamaKelas ?? ''}',
          subtitle: formatTanggalLengkapStr(_data?['tanggal']?.toString()),
          showBrandLogo: true,
          trailing: IconButton(
            tooltip: 'Keluar',
            icon: Icon(Icons.logout_rounded, color: p.error, size: 20),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: p.primary))
              : _error != null
                  ? Center(child: Text(_error!, style: TextStyle(color: p.error)))
                  : RefreshIndicator(
                      color: p.primary,
                      onRefresh: _load,
                      child: CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                            sliver: SliverList.list(
                              children: [
                                // Grid 3x2 KPI status kehadiran
                                GridView.count(
                                  crossAxisCount: 3,
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                  childAspectRatio: 1.55,
                                  children: [
                                    _buildKpiCard(context, 'HADIR', 'Hadir', (rekap['HADIR'] as num?)?.toInt() ?? 0),
                                    _buildKpiCard(context, 'TELAT', 'Telat', (rekap['TELAT'] as num?)?.toInt() ?? 0),
                                    _buildKpiCard(context, 'ALPA', 'Alpa', (rekap['ALPA'] as num?)?.toInt() ?? 0),
                                    _buildKpiCard(context, 'SAKIT', 'Sakit', (rekap['SAKIT'] as num?)?.toInt() ?? 0),
                                    _buildKpiCard(context, 'IZIN', 'Izin', (rekap['IZIN'] as num?)?.toInt() ?? 0),
                                    _buildKpiCard(
                                      context,
                                      'BELUM_ABSEN',
                                      'Belum',
                                      (rekap['BELUM_ABSEN'] as num?)?.toInt() ?? 0,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                  decoration: BoxDecoration(
                                    color: p.warningContainer,
                                    borderRadius: BorderRadius.circular(AppRadius.md),
                                    border: Border.all(color: p.warning.withValues(alpha: 0.35)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.pending_actions_rounded, size: 18, color: p.onWarningContainer),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Antrean Menunggu: '
                                          'Foto ${antrean['fotoPending'] ?? 0} • '
                                          'Sakit/Izin ${antrean['pengajuanPending'] ?? 0} • '
                                          'Kendala ${antrean['kendalaBaru'] ?? 0}',
                                          style: TextStyle(
                                            color: p.onWarningContainer,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SecondaryActionButton(
                                  label: 'Ekspor Excel (Maks 31 Hari)',
                                  icon: Icons.download_rounded,
                                  height: 46,
                                  onPressed: _exportExcelDialog,
                                ),
                                const SizedBox(height: 14),
                                if (!hariEfektif)
                                  SmpnCard(
                                    child: Text(
                                      'Hari non-efektif ($ketNonEfektif): tidak ada catatan harian.',
                                      style: TextStyle(color: p.onSurfaceVariant),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (hariEfektif)
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                              sliver: SliverList.builder(
                                itemCount: siswa.length,
                                itemBuilder: (_, idx) =>
                                    _buildSiswaRow(context, siswa[idx] as Map<String, dynamic>),
                              ),
                            )
                          else
                            const SliverToBoxAdapter(child: SizedBox(height: 24)),
                        ],
                      ),
                    ),
        ),
      ],
    );
  }
}
