import 'dart:async';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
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
    // 30 detik + jitter acak 0..5 detik agar puluhan wali kelas tidak memukul API bersamaan.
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
        title: const Text('Ekspor Excel Kelas (Maks 31 Hari)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: startCtrl,
              decoration: const InputDecoration(labelText: 'Tanggal Mulai (YYYY-MM-DD)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: endCtrl,
              decoration: const InputDecoration(labelText: 'Tanggal Akhir (YYYY-MM-DD)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              try {
                final bytes = await ApiClient.instance.getBytes(
                  '/absensi/ekspor',
                  query: {
                    'tanggalMulai': startCtrl.text.trim(),
                    'tanggalAkhir': endCtrl.text.trim(),
                  },
                );
                final fileName =
                    'rekap_absensi_${startCtrl.text.trim()}_sd_${endCtrl.text.trim()}.xlsx';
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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(msg)),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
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

  Widget _buildSiswaRow(Map<String, dynamic> s) {
    final st = s['status'].toString();
    final ind = (s['indikator'] as Map<String, dynamic>?) ?? {};
    final flags = <String>[];
    if (ind['fotoPendingId'] != null) flags.add('Foto menunggu');
    if (ind['pengajuanPendingId'] != null) {
      flags.add('${ind['pengajuanPendingJenis']} menunggu');
    }
    if (ind['kendalaBaruId'] != null) flags.add('Kendala baru');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SmpnCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s['nama']} (${s['nis']})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Jam: ${formatJamMenit(s['jamAbsen']?.toString())} • ${s['metode'] ?? 'Belum ada'}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  if (flags.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Antrean: ${flags.join(', ')}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.amberText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            StatusPill(
              label: AppTheme.statusLabel(st),
              bg: st == 'BELUM_ABSEN' ? AppTheme.mutedSurface : AppTheme.statusBgColor(st),
              fg: st == 'BELUM_ABSEN' ? AppTheme.textMuted : AppTheme.statusColor(st),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          trailing: IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout_rounded, color: AppTheme.emeraldPrimary),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: AppTheme.emeraldPrimary))
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: AppTheme.roseText)))
                  : RefreshIndicator(
                      color: AppTheme.emeraldPrimary,
                      onRefresh: _load,
                      child: CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                            sliver: SliverList.list(
                              children: [
                                SecondaryActionButton(
                                  label: 'Ekspor Excel (Maks 31 Hari)',
                                  height: 46,
                                  onPressed: _exportExcelDialog,
                                ),
                                const SizedBox(height: 14),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    'HADIR',
                                    'TELAT',
                                    'SAKIT',
                                    'IZIN',
                                    'BELUM_ABSEN',
                                    'ALPA',
                                  ].map((key) {
                                    return StatusPill(
                                      label: '${AppTheme.statusLabel(key)}: ${rekap[key] ?? 0}',
                                      bg: key == 'BELUM_ABSEN'
                                          ? AppTheme.forestDark
                                          : AppTheme.statusBgColor(key),
                                      fg: AppTheme.statusColor(key),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppTheme.amberSoft,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    'Antrean Menunggu (belum dihitung hadir): '
                                    'Foto ${antrean['fotoPending'] ?? 0} • '
                                    'Sakit/Izin ${antrean['pengajuanPending'] ?? 0} • '
                                    'Kendala ${antrean['kendalaBaru'] ?? 0}',
                                    style: const TextStyle(
                                      color: AppTheme.amberText,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                if (!hariEfektif)
                                  SmpnCard(
                                    child: Text(
                                      'Hari non-efektif ($ketNonEfektif): tidak ada catatan harian.',
                                      style: const TextStyle(color: AppTheme.textMuted),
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
                                    _buildSiswaRow(siswa[idx] as Map<String, dynamic>),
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
