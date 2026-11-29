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
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.emeraldPrimary));
    }
    if (_error != null) {
      return Center(child: Text(_error!, style: const TextStyle(color: AppTheme.roseText)));
    }

    final rekapTotal = (_data?['rekapTotal'] as Map<String, dynamic>?) ?? {};
    final antreanTotal = (_data?['antreanTotal'] as Map<String, dynamic>?) ?? {};
    final perKelas = (_data?['perKelas'] as List<dynamic>?) ?? [];

    return RefreshIndicator(
      color: AppTheme.emeraldPrimary,
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(28, 28, 28, 12),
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
                            const Text(
                              'Monitoring sekolah',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${formatTanggalLengkapStr(_data?['tanggal']?.toString())} • Total ${_data?['totalSiswa'] ?? 0} siswa terdaftar',
                              style: const TextStyle(fontSize: 14, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Muat ulang',
                        onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded, color: AppTheme.emeraldPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SmpnCard(
                    radius: 20,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ringkasan kehadiran hari ini',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: ['HADIR', 'TELAT', 'SAKIT', 'IZIN', 'BELUM_ABSEN', 'ALPA'].map((k) {
                            return StatusPill(
                              label: '${AppTheme.statusLabel(k)}: ${rekapTotal[k] ?? 0}',
                              bg: k == 'BELUM_ABSEN' ? AppTheme.forestDark : AppTheme.statusBgColor(k),
                              fg: AppTheme.statusColor(k),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.amberSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Antrean belum diputuskan (tidak dihitung hadir): '
                            'Foto ${antreanTotal['fotoPending'] ?? 0} • '
                            'Sakit/Izin ${antreanTotal['pengajuanPending'] ?? 0} • '
                            'Kendala ${antreanTotal['kendalaBaru'] ?? 0}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.amberText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Rekap per kelas',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
            sliver: SliverList.builder(
              itemCount: perKelas.length,
              itemBuilder: (context, index) {
                final k = perKelas[index] as Map<String, dynamic>;
                final r = (k['rekap'] as Map<String, dynamic>?) ?? {};
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.rowHighlight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Kelas ${k['namaKelas']} • ${k['waliKelas']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Hadir: ${r['HADIR'] ?? 0} | Telat: ${r['TELAT'] ?? 0} | '
                                'Sakit: ${r['SAKIT'] ?? 0} | Izin: ${r['IZIN'] ?? 0} | '
                                'Belum absen: ${r['BELUM_ABSEN'] ?? 0} | Alpa: ${r['ALPA'] ?? 0}',
                                style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                        StatusPill(
                          label: '${k['jumlahSiswa']} siswa',
                          bg: AppTheme.sageSoft,
                          fg: AppTheme.emeraldPrimary,
                        ),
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
