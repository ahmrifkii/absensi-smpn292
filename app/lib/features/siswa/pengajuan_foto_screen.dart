import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';

class PengajuanFotoScreen extends StatefulWidget {
  const PengajuanFotoScreen({super.key});

  @override
  State<PengajuanFotoScreen> createState() => _PengajuanFotoScreenState();
}

class _PengajuanFotoScreenState extends State<PengajuanFotoScreen> {
  CameraController? _cameraController;
  Uint8List? _capturedBytes;
  String _capturedFileName = 'wajah.jpg';
  String _capturedContentType = 'image/jpeg';
  final _alasanCtrl = TextEditingController();
  bool _cameraStarted = false;
  bool _initializingCamera = false;
  bool _submitting = false;
  bool _submitted = false;
  String? _submittedTime;
  String? _submittedDate;
  String? _errorMsg;
  final String _idempotencyKey = const Uuid().v4();

  Future<void> _openCamera() async {
    setState(() {
      _cameraStarted = true;
      _initializingCamera = true;
      _errorMsg = null;
    });

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _initializingCamera = false;
            _errorMsg = 'Kamera tidak tersedia pada perangkat ini.';
          });
        }
        return;
      }

      final front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      final ctrl = CameraController(front, ResolutionPreset.medium, enableAudio: false);
      await ctrl.initialize();
      if (mounted) {
        setState(() {
          _cameraController = ctrl;
          _initializingCamera = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _initializingCamera = false;
          _errorMsg =
              'Izin kamera tidak tersedia. Di HP Android pastikan izin kamera aktif, atau pilih file foto jika uji coba dari komputer.';
        });
      }
    }
  }

  Future<void> _capturePhoto() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) return;

    try {
      final xfile = await ctrl.takePicture();
      final rawBytes = await xfile.readAsBytes();
      Uint8List finalBytes = rawBytes;

      if (!kIsWeb) {
        finalBytes = await FlutterImageCompress.compressWithList(
          rawBytes,
          minWidth: 900,
          minHeight: 900,
          quality: 75,
        );
      }

      if (mounted) {
        setState(() {
          _capturedBytes = finalBytes;
          _capturedFileName = 'wajah.jpg';
          _capturedContentType = 'image/jpeg';
          _errorMsg = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _errorMsg = 'Gagal mengambil foto: $e');
    }
  }

  Future<void> _pickFileFallback() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (res != null && res.files.isNotEmpty && res.files.first.bytes != null) {
      final picked = res.files.first;
      final isPng = picked.name.toLowerCase().endsWith('.png');
      setState(() {
        _capturedBytes = picked.bytes!;
        _capturedFileName = isPng ? 'wajah.png' : 'wajah.jpg';
        _capturedContentType = isPng ? 'image/png' : 'image/jpeg';
        _errorMsg = null;
      });
    }
  }

  Future<void> _submit() async {
    if (_capturedBytes == null) {
      setState(() => _errorMsg = 'Ambil foto wajah langsung dari kamera terlebih dahulu.');
      return;
    }
    if (_alasanCtrl.text.trim().length < 5) {
      setState(() => _errorMsg = 'Alasan wajib diisi minimal 5 karakter.');
      return;
    }

    setState(() {
      _submitting = true;
      _errorMsg = null;
    });

    try {
      final path = await ApiClient.instance.uploadToSignedStorage(
        jenis: 'FOTO_ABSEN',
        fileName: _capturedFileName,
        bytes: _capturedBytes!,
        contentType: _capturedContentType,
      );

      final created = await ApiClient.instance.post('/pengajuan-foto', data: {
        'fotoPath': path,
        'alasan': _alasanCtrl.text.trim(),
        'kunciPermintaan': _idempotencyKey,
      }) as Map<String, dynamic>;

      if (mounted) {
        setState(() {
          _submitted = true;
          _submittedTime = formatJamMenit(created['waktuPengajuan']?.toString());
          _submittedDate = formatTanggalLengkapStr(created['tanggal']?.toString());
        });
      }
    } catch (e) {
      if (mounted) setState(() => _errorMsg = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _alasanCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_submitted) {
      // Layar Murid • 08 Menunggu keputusan.png
      return MobileFrameWrapper(
        child: Scaffold(
          backgroundColor: AppTheme.pageBg,
          body: SafeArea(
            child: Column(
              children: [
                FigmaPageHeader(
                  title: 'Status pengajuan',
                  subtitle: _submittedDate ?? 'Hari ini',
                  onBack: () => context.pop(true),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    children: [
                      Center(
                        child: Container(
                          width: 88,
                          height: 88,
                          decoration: const BoxDecoration(
                            color: AppTheme.amberSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.access_time_rounded,
                            color: AppTheme.amberText,
                            size: 38,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Center(
                        child: Text(
                          'Menunggu persetujuan',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'Pengajuan sudah terkirim. Admin/guru akan memeriksa foto dan alasan Anda.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: AppTheme.textMuted, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 22),
                      SmpnCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const StatusPill(
                              label: 'MENUNGGU',
                              bg: AppTheme.amberSoft,
                              fg: AppTheme.amberText,
                            ),
                            const SizedBox(height: 14),
                            _kvRow('Metode', 'Foto alternatif'),
                            const SizedBox(height: 10),
                            _kvRow('Dikirim', '${_submittedTime ?? '-'} WIB'),
                            const SizedBox(height: 10),
                            _kvRow('Kehadiran', 'Belum disahkan'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.mutedSurface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          'Tidak perlu mengirim ulang.\nHasil keputusan akan muncul di riwayat.',
                          style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 22),
                      PrimaryActionButton(
                        label: 'Kembali ke beranda',
                        onPressed: () => context.pop(true),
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

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: AppTheme.pageBg,
        body: SafeArea(
          child: Column(
            children: [
              FigmaPageHeader(
                title: 'Ajukan dengan foto',
                subtitle: 'Alternatif absensi',
                onBack: () => context.pop(false),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    if (_capturedBytes == null) ...[
                      // Banner amber persis seperti 06 Form foto.png
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.amberSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          'Foto tidak langsung dihitung hadir.\nTunggu persetujuan admin/guru.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.amberText,
                            fontWeight: FontWeight.w500,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Foto wajah',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_cameraStarted &&
                          _cameraController != null &&
                          _cameraController!.value.isInitialized) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: AspectRatio(
                            aspectRatio: _cameraController!.value.aspectRatio,
                            child: CameraPreview(_cameraController!),
                          ),
                        ),
                        const SizedBox(height: 12),
                        PrimaryActionButton(
                          label: 'Ambil foto wajah',
                          onPressed: _capturePhoto,
                        ),
                      ] else ...[
                        SmpnCard(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.photo_camera_outlined,
                                size: 32,
                                color: AppTheme.emeraldPrimary,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Ambil foto wajah Anda',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Pastikan wajah terlihat dengan jelas.',
                                style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                              ),
                              const SizedBox(height: 14),
                              if (_initializingCamera)
                                const CircularProgressIndicator(color: AppTheme.emeraldPrimary)
                              else
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    InkWell(
                                      onTap: _openCamera,
                                      borderRadius: BorderRadius.circular(999),
                                      child: const StatusPill(
                                        label: 'Buka kamera',
                                        bg: AppTheme.sageSoft,
                                        fg: AppTheme.emeraldPrimary,
                                      ),
                                    ),
                                    if (kIsWeb)
                                      InkWell(
                                        onTap: _pickFileFallback,
                                        borderRadius: BorderRadius.circular(999),
                                        child: const StatusPill(
                                          label: 'Pilih file (Web)',
                                          bg: AppTheme.mutedSurface,
                                          fg: AppTheme.textPrimary,
                                        ),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ] else ...[
                      // Preview foto siap kirim seperti 07 Foto dan alasan siap dikirim.png
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Image.memory(
                              _capturedBytes!,
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 12,
                            left: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Foto siap',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    const Text(
                      'Alasan menggunakan foto',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _alasanCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText:
                            'Contoh: GPS belum bisa membaca lokasi meskipun saya di sekolah.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _capturedBytes == null
                          ? 'Foto hanya dapat dilihat oleh Anda dan petugas pemeriksa yang berwenang.'
                          : 'Admin/guru memeriksa foto dan alasan sebelum kehadiran disahkan.',
                      style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted, height: 1.45),
                    ),
                    if (_errorMsg != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.roseSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _errorMsg!,
                          style: const TextStyle(color: AppTheme.roseText, fontSize: 13),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    PrimaryActionButton(
                      label: 'Kirim pengajuan',
                      loading: _submitting,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 10),
                    if (_capturedBytes != null)
                      SecondaryActionButton(
                        label: 'Ambil ulang foto',
                        onPressed: () => setState(() => _capturedBytes = null),
                      )
                    else
                      const Center(
                        child: Text(
                          'Waktu pengajuan dicatat saat diterima server.',
                          style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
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

  Widget _kvRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.textMuted)),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}
