import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';

class MonitoringSekolahScreen extends StatefulWidget {
  const MonitoringSekolahScreen({super.key});

  @override
  State<MonitoringSekolahScreen> createState() => _MonitoringSekolahScreenState();
}

class _MonitoringSekolahScreenState extends State<MonitoringSekolahScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.instance.get('/dashboard/sekolah') as Map<String, dynamic>;
      if (mounted) setState(() => _data = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: p.primary));
    }
    if (_error != null) {
      return Center(child: Text(_error!, style: TextStyle(color: p.error)));
    }

    final rekapTotal = (_data?['rekapTotal'] as Map<String, dynamic>?) ?? {};
    final antreanTotal = (_data?['antreanTotal'] as Map<String, dynamic>?) ?? {};
    final perKelas = (_data?['perKelas'] as List<dynamic>?) ?? [];

    return RefreshIndicator(
      color: p.primary,
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Monitoring sekolah',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 24,
                                fontWeight: FontWeight.w400,
                                color: p.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${formatTanggalLengkapStr(_data?['tanggal']?.toString())} • Total ${_data?['totalSiswa'] ?? 0} siswa terdaftar',
                              style: TextStyle(fontSize: 13.5, color: p.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      IconButton.outlined(
                        tooltip: 'Muat ulang',
                        onPressed: _load,
                        icon: Icon(Icons.refresh_rounded, color: p.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SmpnCard(
                    radius: AppRadius.lg,
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ringkasan kehadiran hari ini',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: p.onSurface,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: ['HADIR', 'TELAT', 'SAKIT', 'IZIN', 'BELUM_ABSEN', 'ALPA'].map((k) {
                            return StatusPill.fromStatus(
                              k,
                              labelOverride: '${AppTheme.statusLabel(k)}: ${rekapTotal[k] ?? 0}',
                              showDot: true,
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: p.warningContainer,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: p.warning.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.pending_actions_rounded, size: 18, color: p.onWarningContainer),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Antrean belum diputuskan (tidak dihitung hadir): '
                                  'Foto ${antreanTotal['fotoPending'] ?? 0} • '
                                  'Sakit/Izin ${antreanTotal['pengajuanPending'] ?? 0} • '
                                  'Kendala ${antreanTotal['kendalaBaru'] ?? 0}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: p.onWarningContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Rekap per kelas',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: p.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            sliver: SliverList.builder(
              itemCount: perKelas.length,
              itemBuilder: (context, index) {
                final k = perKelas[index] as Map<String, dynamic>;
                final r = (k['rekap'] as Map<String, dynamic>?) ?? {};
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SmpnCard(
                    radius: AppRadius.md,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Kelas ${k['namaKelas']} • ${k['waliKelas']}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: p.onSurface,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                children: [
                                  Text('Hadir: ${r['HADIR'] ?? 0}', style: AppTheme.monoStyle(context, color: p.success)),
                                  Text('Telat: ${r['TELAT'] ?? 0}', style: AppTheme.monoStyle(context, color: p.warning)),
                                  Text('Sakit: ${r['SAKIT'] ?? 0}', style: AppTheme.monoStyle(context, color: p.tertiary)),
                                  Text('Izin: ${r['IZIN'] ?? 0}', style: AppTheme.monoStyle(context, color: p.tertiary)),
                                  Text('Belum: ${r['BELUM_ABSEN'] ?? 0}', style: AppTheme.monoStyle(context)),
                                  Text('Alpa: ${r['ALPA'] ?? 0}', style: AppTheme.monoStyle(context, color: p.error)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        StatusPill.brand('${k['jumlahSiswa']} siswa'),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
