import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';

class KendalaKelasScreen extends StatefulWidget {
  const KendalaKelasScreen({super.key});

  @override
  State<KendalaKelasScreen> createState() => _KendalaKelasScreenState();
}

class _KendalaKelasScreenState extends State<KendalaKelasScreen> {
  List<dynamic> _items = [];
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
      final res = await ApiClient.instance.get('/kendala') as List<dynamic>;
      if (mounted) setState(() => _items = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openFollowUp(Map<String, dynamic> item) async {
    final id = (item['id'] as num).toInt();
    String aksi = 'CATAT_PENGGANTI';
    String statusPengganti = 'HADIR';
    final alasanCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text('Tindak Lanjut • ${item['namaSiswa']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Jenis: ${item['jenisKendala']}'),
              Text('Keterangan: ${item['keterangan']}'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: aksi,
                decoration: const InputDecoration(labelText: 'Tindakan'),
                items: const [
                  DropdownMenuItem(
                    value: 'CATAT_PENGGANTI',
                    child: Text('Catat Absensi Pengganti'),
                  ),
                  DropdownMenuItem(value: 'TOLAK', child: Text('Tolak Laporan')),
                ],
                onChanged: (v) {
                  if (v != null) setDialog(() => aksi = v);
                },
              ),
              if (aksi == 'CATAT_PENGGANTI') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: statusPengganti,
                  decoration: const InputDecoration(labelText: 'Status Pengganti'),
                  items: const [
                    DropdownMenuItem(value: 'HADIR', child: Text('HADIR')),
                    DropdownMenuItem(value: 'TELAT', child: Text('TELAT')),
                    DropdownMenuItem(value: 'SAKIT', child: Text('SAKIT')),
                    DropdownMenuItem(value: 'IZIN', child: Text('IZIN')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialog(() => statusPengganti = v);
                  },
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: alasanCtrl,
                decoration: const InputDecoration(
                  labelText: 'Alasan resmi (wajib untuk audit trail)',
                ),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.patch('/kendala/$id/tindaklanjut', data: {
                    'aksi': aksi,
                    if (aksi == 'CATAT_PENGGANTI') 'statusPengganti': statusPengganti,
                    'alasan': alasanCtrl.text.trim(),
                  });
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  await _load();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    alasanCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const FigmaPageHeader(
          title: 'Laporan kendala kelas',
          subtitle: 'Tindak lanjut & pencatatan pengganti',
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: AppTheme.emeraldPrimary))
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: AppTheme.roseText)))
                  : _items.isEmpty
                      ? const Center(
                          child: Text(
                            'Belum ada laporan kendala kelas.',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                        )
                      : RefreshIndicator(
                          color: AppTheme.emeraldPrimary,
                          onRefresh: _load,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                            itemCount: _items.length,
                            itemBuilder: (_, idx) {
                              final item = _items[idx] as Map<String, dynamic>;
                              final st = item['status'].toString();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: SmpnCard(
                                  padding: const EdgeInsets.all(16),
                                  onTap: st == 'BARU' ? () => _openFollowUp(item) : null,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${item['namaSiswa']} • ${item['jenisKendala']}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                                color: AppTheme.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${formatTanggalSingkat(item['tanggal']?.toString())} • ${item['keterangan']}',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: AppTheme.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      StatusPill.fromStatus(st),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
        ),
      ],
    );
  }
}
