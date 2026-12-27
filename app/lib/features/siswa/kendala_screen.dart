import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';

class KendalaScreen extends StatefulWidget {
  const KendalaScreen({super.key});

  @override
  State<KendalaScreen> createState() => _KendalaScreenState();
}

class _KendalaScreenState extends State<KendalaScreen> {
  String _jenis = 'HP_RUSAK';
  final _ketCtrl = TextEditingController();
  bool _submitting = false;
  String? _feedback;
  bool _isError = false;

  Future<void> _submit() async {
    if (_ketCtrl.text.trim().length < 5) {
      setState(() {
        _feedback = 'Keterangan kendala wajib diisi minimal 5 karakter.';
        _isError = true;
      });
      return;
    }

    setState(() {
      _submitting = true;
      _feedback = null;
      _isError = false;
    });

    try {
      await ApiClient.instance.post('/kendala', data: {
        'jenisKendala': _jenis,
        'keterangan': _ketCtrl.text.trim(),
      });
      _ketCtrl.clear();
      if (mounted) {
        setState(() {
          _feedback = 'Laporan kendala terkirim ke wali kelas untuk ditindaklanjuti.';
          _isError = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _feedback = e.toString();
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _ketCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              FigmaPageHeader(
                title: 'Laporkan kendala',
                subtitle: 'Diteruskan ke wali kelas',
                onBack: () => context.pop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    SmpnCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<String>(
                            // ignore: deprecated_member_use
                            value: _jenis,
                            decoration: const InputDecoration(labelText: 'Jenis kendala'),
                            items: const [
                              DropdownMenuItem(
                                value: 'HP_RUSAK',
                                child: Text('HP Rusak / Bermasalah'),
                              ),
                              DropdownMenuItem(
                                value: 'TIDAK_ADA_KUOTA',
                                child: Text('Tidak Ada Kuota / Sinyal'),
                              ),
                              DropdownMenuItem(
                                value: 'TIDAK_PUNYA_HP',
                                child: Text('Tidak Punya HP'),
                              ),
                              DropdownMenuItem(
                                value: 'LAINNYA',
                                child: Text('Kendala Urgent Lainnya'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _jenis = v);
                            },
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _ketCtrl,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Keterangan lengkap kendala',
                              hintText: 'Jelaskan kendala yang dialami saat mencoba absen...',
                            ),
                          ),
                          if (_feedback != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _isError ? p.errorContainer : p.successContainer,
                                borderRadius: BorderRadius.circular(AppRadius.md),
                              ),
                              child: Text(
                                _feedback!,
                                style: TextStyle(
                                  color: _isError ? p.onErrorContainer : p.onSuccessContainer,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          PrimaryActionButton(
                            label: 'Kirim laporan kendala',
                            icon: Icons.send_rounded,
                            loading: _submitting,
                            onPressed: _submit,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
