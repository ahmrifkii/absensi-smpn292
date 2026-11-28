import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';

class VerifikasiIzinScreen extends StatefulWidget {
  const VerifikasiIzinScreen({super.key});

  @override
  State<VerifikasiIzinScreen> createState() => _VerifikasiIzinScreenState();
}

class _VerifikasiIzinScreenState extends State<VerifikasiIzinScreen> {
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
      final res = await ApiClient.instance.get('/pengajuan') as List<dynamic>;
      if (mounted) setState(() => _items = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openDetail(int id) async {
    try {
      final detail = await ApiClient.instance.get('/pengajuan/$id') as Map<String, dynamic>;
      if (!mounted) return;
      final catatanCtrl = TextEditingController();
      final lampiran = (detail['lampiran'] as List<dynamic>? ?? []);
      final isPending = detail['status'] == 'PENDING';

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${detail['jenis']} • ${detail['namaSiswa']}'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Tanggal: ${formatTanggalSingkat(detail['tanggal']?.toString())}'),
                const SizedBox(height: 6),
                Text('Alasan: ${detail['alasan']}'),
                const SizedBox(height: 6),
                Text('Status: ${AppTheme.statusLabel(detail['status'].toString())}'),
                const SizedBox(height: 8),
                ...lampiran.map((l) {
                  final file = l as Map<String, dynamic>;
                  final url = file['signedUrl']?.toString() ?? '';
                  return TextButton.icon(
                    onPressed: url.isNotEmpty
                        ? () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)
                        : null,
                    icon: const Icon(Icons.attachment),
                    label: Text('Buka ${file['jenisBukti']} (${file['namaFile']})'),
                  );
                }),
                if (isPending) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: catatanCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan keputusan (wajib jika ditolak)',
                    ),
                    maxLines: 2,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Tutup')),
            if (isPending) ...[
              TextButton(
                onPressed: () async {
                  await _decide(ctx, id, 'REJECTED', catatanCtrl.text);
                },
                style: TextButton.styleFrom(foregroundColor: AppTheme.roseText),
                child: const Text('Tolak'),
              ),
              FilledButton(
                onPressed: () async {
                  await _decide(ctx, id, 'APPROVED', catatanCtrl.text);
                },
                child: const Text('Setujui'),
              ),
            ],
          ],
        ),
      );
      catatanCtrl.dispose();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _decide(
    BuildContext ctx,
    int id,
    String keputusan,
    String catatan,
  ) async {
    try {
      await ApiClient.instance.patch('/pengajuan/$id/keputusan', data: {
        'keputusan': keputusan,
        'catatanKeputusan': catatan.trim(),
      });
      if (ctx.mounted) Navigator.of(ctx).pop();
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const FigmaPageHeader(
          title: 'Pengajuan Sakit / Izin',
          subtitle: 'Verifikasi surat siswa',
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: AppTheme.emeraldPrimary))
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: AppTheme.roseText)))
                  : _items.isEmpty
                      ? const Center(
                          child: Text(
                            'Belum ada pengajuan sakit/izin.',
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
                                  onTap: () => _openDetail((item['id'] as num).toInt()),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${item['jenis']} • ${item['namaSiswa']}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                                color: AppTheme.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${formatTanggalSingkat(item['tanggal']?.toString())} • ${item['alasan']}',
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
