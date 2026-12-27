import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_snackbar.dart';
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
          title: Text('Tindak lanjut • ${item['namaSiswa']}'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Jenis: ${item['jenisKendala']}'),
                Text('Keterangan: ${item['keterangan']}'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  // ignore: deprecated_member_use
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
                    // ignore: deprecated_member_use
                    value: statusPengganti,
                    decoration: const InputDecoration(labelText: 'Status pengganti'),
                    items: const [
                      DropdownMenuItem(value: 'HADIR', child: Text('Hadir')),
                      DropdownMenuItem(value: 'TELAT', child: Text('Telat')),
                      DropdownMenuItem(value: 'SAKIT', child: Text('Sakit')),
                      DropdownMenuItem(value: 'IZIN', child: Text('Izin')),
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
                    showAppSnackBar(context, e.toString(), isError: true);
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
    final p = context.palette;

    return Column(
      children: [
        const FigmaPageHeader(
          title: 'Laporan kendala kelas',
          subtitle: 'Tindak lanjut & pencatatan pengganti',
          showBrandLogo: true,
        ),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: p.primary))
              : _error != null
                  ? Center(child: Text(_error!, style: TextStyle(color: p.error)))
                  : _items.isEmpty
                      ? Center(
                          child: Text(
                            'Belum ada laporan kendala kelas.',
                            style: TextStyle(color: p.onSurfaceVariant),
                          ),
                        )
                      : RefreshIndicator(
                          color: p.primary,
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
                                  radius: AppRadius.md,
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
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 15,
                                                color: p.onSurface,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${formatTanggalSingkat(item['tanggal']?.toString())} • ${item['keterangan']}',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: p.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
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
