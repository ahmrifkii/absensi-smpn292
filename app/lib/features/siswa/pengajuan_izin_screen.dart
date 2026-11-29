import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';

class PengajuanIzinScreen extends StatefulWidget {
  const PengajuanIzinScreen({super.key});

  @override
  State<PengajuanIzinScreen> createState() => _PengajuanIzinScreenState();
}

class _PengajuanIzinScreenState extends State<PengajuanIzinScreen> {
  String _jenis = 'SAKIT';
  String _jenisBukti = 'SURAT_ORTU_WALI';
  final _alasanCtrl = TextEditingController();
  String? _fileName;
  Uint8List? _fileBytes;
  bool _submitting = false;
  String? _feedback;
  bool _isError = false;

  Future<void> _pickAttachment() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      withData: true,
    );
    if (result != null && result.files.isNotEmpty) {
      final file = result.files.first;
      if (file.bytes != null) {
        setState(() {
          _fileName = file.name;
          _fileBytes = file.bytes;
        });
      }
    }
  }

  Future<void> _submit() async {
    if (_alasanCtrl.text.trim().length < 5) {
      setState(() {
        _feedback = 'Alasan wajib diisi minimal 5 karakter.';
        _isError = true;
      });
      return;
    }
    if (_fileBytes == null || _fileName == null) {
      setState(() {
        _feedback = 'Lampiran surat wajib diunggah.';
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
      final isPdf = _fileName!.toLowerCase().endsWith('.pdf');
      final path = await ApiClient.instance.uploadToSignedStorage(
        jenis: 'LAMPIRAN_IZIN',
        fileName: _fileName!,
        bytes: _fileBytes!,
        contentType: isPdf ? 'application/pdf' : 'image/jpeg',
      );

      await ApiClient.instance.post('/pengajuan', data: {
        'jenis': _jenis,
        'alasan': _alasanCtrl.text.trim(),
        'lampiran': [
          {
            'jenisBukti': _jenisBukti,
            'namaFile': _fileName!,
            'path': path,
          }
        ],
      });

      _alasanCtrl.clear();
      if (mounted) {
        setState(() {
          _fileName = null;
          _fileBytes = null;
          _feedback = 'Pengajuan $_jenis dikirim (status MENUNGGU). Wali kelas akan memverifikasi.';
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
    _alasanCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: AppTheme.pageBg,
        body: SafeArea(
          child: Column(
            children: [
              FigmaPageHeader(
                title: 'Pengajuan Sakit / Izin',
                subtitle: 'Batas maksimal 07:30 WIB',
                onBack: () => context.pop(!_isError && _feedback != null),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'SAKIT', label: Text('Sakit')),
                        ButtonSegment(value: 'IZIN', label: Text('Izin')),
                      ],
                      selected: {_jenis},
                      onSelectionChanged: (v) {
                        setState(() {
                          _jenis = v.first;
                          _jenisBukti =
                              _jenis == 'SAKIT' ? 'SURAT_ORTU_WALI' : 'PEMBERITAHUAN_TERTULIS';
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _jenisBukti,
                      decoration: const InputDecoration(labelText: 'Jenis bukti lampiran'),
                      items: const [
                        DropdownMenuItem(value: 'SURAT_ORTU_WALI', child: Text('Surat Orang Tua/Wali')),
                        DropdownMenuItem(value: 'SURAT_DOKTER', child: Text('Surat Dokter')),
                        DropdownMenuItem(
                          value: 'PEMBERITAHUAN_TERTULIS',
                          child: Text('Pemberitahuan Tertulis'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _jenisBukti = v);
                      },
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _alasanCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Alasan ketidakhadiran',
                        hintText: 'Tuliskan alasan lengkap sesuai surat lampiran...',
                      ),
                    ),
                    const SizedBox(height: 16),
                    SecondaryActionButton(
                      label: _fileName ?? 'Unggah Foto Surat / PDF',
                      onPressed: _pickAttachment,
                    ),
                    if (_feedback != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _isError ? AppTheme.roseSoft : AppTheme.sageSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _feedback!,
                          style: TextStyle(
                            color: _isError ? AppTheme.roseText : AppTheme.emeraldPrimary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    PrimaryActionButton(
                      label: 'Kirim pengajuan',
                      loading: _submitting,
                      onPressed: _submit,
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
