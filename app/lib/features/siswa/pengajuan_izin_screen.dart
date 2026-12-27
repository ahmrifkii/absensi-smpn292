import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/security/security_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';

class PengajuanIzinScreen extends StatefulWidget {
  const PengajuanIzinScreen({super.key});

  @override
  State<PengajuanIzinScreen> createState() => _PengajuanIzinScreenState();
}

class _PengajuanIzinScreenState extends State<PengajuanIzinScreen> {
  static const List<(String value, String label)> _sakitOptions = [
    ('SURAT_DOKTER', 'Surat Dokter'),
    ('SURAT_RAWAT_INAP', 'Surat Rawat Inap'),
  ];

  static const List<(String value, String label)> _izinOptions = [
    ('SURAT_ORTU_WALI', 'Surat Orang Tua/Wali'),
    ('PEMBERITAHUAN_TERTULIS', 'Pemberitahuan Tertulis'),
  ];

  String _jenis = 'SAKIT';
  String _jenisBukti = 'SURAT_DOKTER';
  late DateTimeRange _periode;
  final _alasanCtrl = TextEditingController();
  String? _fileName;
  String _contentType = 'application/pdf';
  Uint8List? _fileBytes;
  bool _submitting = false;
  String? _feedback;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _periode = DateTimeRange(start: today, end: today);
  }

  List<(String value, String label)> get _currentOptions =>
      _jenis == 'SAKIT' ? _sakitOptions : _izinOptions;

  String get _currentBuktiLabel {
    for (final (value, label) in _currentOptions) {
      if (value == _jenisBukti) return label;
    }
    return _currentOptions.first.$2;
  }

  bool get _needsPeriod =>
      _jenis == 'SAKIT' || (_jenis == 'IZIN' && _jenisBukti == 'SURAT_ORTU_WALI');

  String _toIsoDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _formatRangeLabel(DateTimeRange r) {
    final startStr = formatTanggalSingkat(_toIsoDate(r.start));
    final endStr = formatTanggalSingkat(_toIsoDate(r.end));
    final days = r.end.difference(r.start).inDays + 1;
    if (days == 1) {
      return '$startStr (1 hari)';
    }
    return '$startStr – $endStr ($days hari)';
  }

  Future<void> _pickPeriode() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today.subtract(const Duration(days: 3)),
      lastDate: today.add(const Duration(days: 30)),
      initialDateRange: _periode,
      helpText: 'Pilih periode rentang aktif surat',
      saveText: 'Pilih',
      cancelText: 'Batal',
    );
    if (picked == null || !mounted) return;
    final days = picked.end.difference(picked.start).inDays + 1;
    if (days > 30) {
      setState(() {
        _feedback = 'Rentang periode surat maksimal 30 hari.';
        _isError = true;
      });
      return;
    }
    setState(() {
      _periode = picked;
      _feedback = null;
      _isError = false;
    });
  }

  Future<void> _pickAttachment() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      withData: true,
    );
    if (!mounted || result == null || result.files.isEmpty) return;
    final file = result.files.first;
    if (file.size > SecurityUtils.defaultMaxUploadBytes) {
      setState(() {
        _feedback = 'Ukuran berkas terlalu besar (maksimal 5 MB).';
        _isError = true;
      });
      return;
    }
    if (file.bytes == null) return;
    try {
      final validated = SecurityUtils.validateUploadedFile(
        fileName: file.name,
        bytes: file.bytes!,
        allowedExtensions: const {'jpg', 'jpeg', 'png', 'pdf'},
      );
      setState(() {
        _fileName = validated.safeFileName;
        _contentType = validated.contentType;
        _fileBytes = file.bytes;
        _feedback = null;
        _isError = false;
      });
    } on FormatException catch (e) {
      setState(() {
        _feedback = e.message;
        _isError = true;
      });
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
      final path = await ApiClient.instance.uploadToSignedStorage(
        jenis: 'LAMPIRAN_IZIN',
        fileName: _fileName!,
        bytes: _fileBytes!,
        contentType: _contentType,
      );

      final payload = <String, dynamic>{
        'jenis': _jenis,
        'alasan': _alasanCtrl.text.trim(),
        if (_needsPeriod) 'tanggalMulai': _toIsoDate(_periode.start),
        if (_needsPeriod) 'tanggalSelesai': _toIsoDate(_periode.end),
        'lampiran': [
          {
            'jenisBukti': _jenisBukti,
            'namaFile': _fileName!,
            'path': path,
          }
        ],
      };

      await ApiClient.instance.post('/pengajuan', data: payload);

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
    final p = context.palette;

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                    SmpnCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                _jenisBukti = _jenis == 'SAKIT'
                                    ? 'SURAT_DOKTER'
                                    : 'SURAT_ORTU_WALI';
                                _feedback = null;
                                _isError = false;
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          // Dropdown selalu membuka ke arah bawah menutupi kolom sementara
                          LayoutBuilder(
                            builder: (ctx, constraints) => PopupMenuButton<String>(
                              key: ValueKey('bukti-menu-$_jenis-$_jenisBukti'),
                              position: PopupMenuPosition.under,
                              offset: const Offset(0, 4),
                              constraints: BoxConstraints.tightFor(width: constraints.maxWidth),
                              color: p.surfaceContainerHigh,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppRadius.md),
                                side: BorderSide(color: p.outlineVariant),
                              ),
                              onSelected: (v) => setState(() {
                                _jenisBukti = v;
                                _feedback = null;
                                _isError = false;
                              }),
                              itemBuilder: (_) => _currentOptions.map((opt) {
                                final isSelected = opt.$1 == _jenisBukti;
                                return PopupMenuItem<String>(
                                  value: opt.$1,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          opt.$2,
                                          style: TextStyle(
                                            fontFamily: AppTheme.fontFamily,
                                            fontWeight:
                                                isSelected ? FontWeight.w600 : FontWeight.w400,
                                            color: isSelected ? p.primary : p.onSurface,
                                          ),
                                        ),
                                      ),
                                      if (isSelected)
                                        Icon(Icons.check_rounded, size: 18, color: p.primary),
                                    ],
                                  ),
                                );
                              }).toList(),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Jenis bukti lampiran',
                                  suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                                ),
                                child: Text(
                                  _currentBuktiLabel,
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 15,
                                    color: p.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_needsPeriod) ...[
                            const SizedBox(height: 16),
                            InkWell(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              onTap: _pickPeriode,
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Periode rentang surat aktif',
                                  helperText: 'Ketuk untuk memilih rentang tanggal di kalender.',
                                  suffixIcon: Icon(Icons.calendar_month_rounded),
                                ),
                                child: Text(
                                  _formatRangeLabel(_periode),
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 14.5,
                                    color: p.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ],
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
                            icon: Icons.upload_file_rounded,
                            onPressed: _pickAttachment,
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
                            label: 'Kirim pengajuan',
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
