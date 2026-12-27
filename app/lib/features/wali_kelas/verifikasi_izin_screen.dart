import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/network/api_client.dart';
import '../../core/security/security_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_snackbar.dart';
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

  String _labelJenisBukti(String? raw) {
    switch (raw) {
      case 'SURAT_DOKTER':
        return 'Surat Dokter';
      case 'SURAT_RAWAT_INAP':
        return 'Surat Rawat Inap';
      case 'SURAT_ORTU_WALI':
        return 'Surat Orang Tua/Wali';
      case 'PEMBERITAHUAN_TERTULIS':
        return 'Pemberitahuan Tertulis';
      default:
        return raw ?? '-';
    }
  }

  String? _formatPeriode(Map<String, dynamic> data) {
    final mulai = data['tanggalMulai']?.toString();
    final selesai = data['tanggalSelesai']?.toString();
    if (mulai == null || mulai.isEmpty || selesai == null || selesai.isEmpty) {
      return null;
    }
    if (mulai == selesai) {
      return formatTanggalSingkat(mulai);
    }
    return '${formatTanggalSingkat(mulai)} – ${formatTanggalSingkat(selesai)}';
  }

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
    final p = context.palette;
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
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Tanggal pengajuan: ${formatTanggalSingkat(detail['tanggal']?.toString())}'),
                  if (_formatPeriode(detail) != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Periode aktif surat: ${_formatPeriode(detail)}',
                      style: TextStyle(fontWeight: FontWeight.w600, color: p.primary),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text('Alasan: ${detail['alasan']}'),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Text('Status: '),
                      StatusPill.fromStatus(detail['status'].toString()),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...lampiran.map((l) {
                    final file = l as Map<String, dynamic>;
                    final url = file['signedUrl']?.toString() ?? '';
                    final isSafe = SecurityUtils.isSafeExternalUrl(url);
                    return TextButton.icon(
                      onPressed: isSafe
                          ? () async {
                              final uri = Uri.tryParse(url);
                              if (uri != null && await canLaunchUrl(uri)) {
                                await launchUrl(uri, mode: LaunchMode.externalApplication);
                              } else if (mounted) {
                                showAppSnackBar(
                                  context,
                                  'Tautan lampiran tidak dapat dibuka.',
                                  isError: true,
                                );
                              }
                            }
                          : null,
                      icon: const Icon(Icons.attachment_rounded),
                      label: Text('Buka ${_labelJenisBukti(file['jenisBukti']?.toString())} (${file['namaFile']})'),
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
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Tutup')),
            if (isPending) ...[
              TextButton(
                onPressed: () async {
                  await _decide(ctx, id, 'REJECTED', catatanCtrl.text);
                },
                style: TextButton.styleFrom(foregroundColor: p.error),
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
        showAppSnackBar(context, e.toString(), isError: true);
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
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Column(
      children: [
        const FigmaPageHeader(
          title: 'Pengajuan Sakit / Izin',
          subtitle: 'Verifikasi surat siswa',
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
                            'Belum ada pengajuan sakit/izin.',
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
                                  onTap: () => _openDetail((item['id'] as num).toInt()),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${item['jenis']} • ${item['namaSiswa']}',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 15,
                                                color: p.onSurface,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _formatPeriode(item) != null
                                                  ? 'Periode: ${_formatPeriode(item)} • ${item['alasan']}'
                                                  : '${formatTanggalSingkat(item['tanggal']?.toString())} • ${item['alasan']}',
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
