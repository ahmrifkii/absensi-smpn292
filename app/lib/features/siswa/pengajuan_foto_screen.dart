import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../core/network/api_client.dart';
import '../../core/security/security_utils.dart';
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
  bool _capturing = false;
  bool _initializingCamera = false;
  bool _submitting = false;
  bool _submitted = false;
  String? _submittedTime;
  String? _submittedDate;
  String? _errorMsg;
  String _idempotencyKey = const Uuid().v4();

  Future<void> _openCamera() async {
    if (_initializingCamera || _cameraController != null || _submitting) return;
    CameraController? pending;
    setState(() {
      _initializingCamera = true;
      _errorMsg = null;
    });

    try {
      final cameras = await availableCameras();
      if (!mounted) return;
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
      pending = ctrl;
      await ctrl.initialize();
      if (mounted) {
        setState(() {
          _cameraController = ctrl;
          pending = null;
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
    } finally {
      await pending?.dispose();
    }
  }

  Future<void> _capturePhoto() async {
    final ctrl = _cameraController;
    if (_capturing || ctrl == null || !ctrl.value.isInitialized) return;
    setState(() => _capturing = true);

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
          _cameraController = null;
          _capturedBytes = finalBytes;
          _capturedFileName = 'wajah.jpg';
          _capturedContentType = 'image/jpeg';
          _errorMsg = null;
        });
        await ctrl.dispose();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PengajuanFotoScreen] Capture error: $e');
      }
      if (mounted) {
        setState(() => _errorMsg = 'Gagal mengambil foto dari kamera. Silakan coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _pickFileFallback() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
      withData: false,
    );
    if (!mounted || res == null || res.files.isEmpty) return;
    final picked = res.files.first;
    if (picked.size > SecurityUtils.defaultMaxUploadBytes) {
      setState(() => _errorMsg = 'Ukuran berkas terlalu besar (maksimal 5 MB).');
      return;
    }

    // Baca bytes setelah lolos batas ukuran untuk mencegah OOM.
    final withBytes = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (!mounted || withBytes == null || withBytes.files.isEmpty) return;
    final file = withBytes.files.first;
    if (file.bytes == null) return;
    try {
      final validated = SecurityUtils.validateUploadedFile(
        fileName: file.name,
        bytes: file.bytes!,
        allowedExtensions: const {'jpg', 'jpeg', 'png'},
      );
      setState(() {
        _capturedBytes = file.bytes!;
        _capturedFileName = validated.safeFileName;
        _capturedContentType = validated.contentType;
        _errorMsg = null;
      });
    } on FormatException catch (e) {
      setState(() => _errorMsg = e.message);
    }
  }

  Future<void> _submit() async {
    if (_submitting || _capturing) return;
    final alasan = _alasanCtrl.text.trim();
    if (_capturedBytes == null) {
      setState(() => _errorMsg = 'Ambil foto wajah langsung dari kamera terlebih dahulu.');
      return;
    }
    if (alasan.length < 5) {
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

      if (!mounted) return;
      final created = await ApiClient.instance.post('/pengajuan-foto', data: {
        'fotoPath': path,
        'alasan': alasan,
        'kunciPermintaan': _idempotencyKey,
      }) as Map<String, dynamic>;

      _idempotencyKey = const Uuid().v4();
      if (mounted) {
        setState(() {
          _submitted = true;
          _submittedTime = formatJamMenit(created['waktuPengajuan']?.toString());
          _submittedDate = formatTanggalLengkapStr(created['tanggal']?.toString());
        });
      }
    } on ApiException catch (e) {
      if (e.code != 'NETWORK_ERROR') {
        _idempotencyKey = const Uuid().v4();
      }
      if (mounted) setState(() => _errorMsg = e.message);
    } catch (e) {
      _idempotencyKey = const Uuid().v4();
      if (mounted) {
        setState(() => _errorMsg = SecurityUtils.sanitizeUserFacingError(e));
      }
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
    final p = context.palette;

    if (_submitted) {
      return MobileFrameWrapper(
        child: Scaffold(
          backgroundColor: Colors.transparent,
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
                          decoration: BoxDecoration(
                            color: p.warningContainer,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.warning.withValues(alpha: 0.45)),
                          ),
                          child: Icon(
                            Icons.access_time_rounded,
                            color: p.onWarningContainer,
                            size: 38,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: Text(
                          'Menunggu persetujuan',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w400,
                            color: p.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          'Pengajuan sudah terkirim. Admin/guru akan memeriksa foto dan alasan Anda.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: p.onSurfaceVariant, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SmpnCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const StatusPill.fromStatus('PENDING', uppercase: true, showDot: true),
                            const SizedBox(height: 14),
                            _kvRow(context, 'Metode', 'Foto alternatif', isMono: false),
                            const SizedBox(height: 10),
                            _kvRow(context, 'Dikirim', '${_submittedTime ?? '-'} WIB', isMono: true),
                            const SizedBox(height: 10),
                            _kvRow(context, 'Kehadiran', 'Belum disahkan', isMono: false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Text(
                          'Tidak perlu mengirim ulang.\nHasil keputusan akan muncul di riwayat.',
                          style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 20),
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

    final cameraActive = _capturedBytes == null &&
        _cameraController != null &&
        _cameraController!.value.isInitialized;

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.warningContainer,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: p.warning.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          'Foto tidak langsung dihitung hadir.\nTunggu persetujuan admin/guru.',
                          style: TextStyle(
                            fontSize: 13,
                            color: p.onWarningContainer,
                            fontWeight: FontWeight.w500,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Foto wajah',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (cameraActive) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          child: AspectRatio(
                            aspectRatio: _cameraController!.value.aspectRatio,
                            child: CameraPreview(_cameraController!),
                          ),
                        ),
                        const SizedBox(height: 12),
                        PrimaryActionButton(
                          label: 'Ambil foto wajah',
                          icon: Icons.camera_alt_outlined,
                          onPressed: _capturing ? null : _capturePhoto,
                        ),
                      ] else ...[
                        SmpnCard(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                          child: Column(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: p.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.photo_camera_outlined,
                                  size: 28,
                                  color: p.primary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Ambil foto wajah Anda',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: p.onSurface,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Pastikan wajah terlihat dengan jelas.',
                                style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant),
                              ),
                              const SizedBox(height: 16),
                              if (_initializingCamera)
                                CircularProgressIndicator(color: p.primary)
                              else
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    FilledButton.tonalIcon(
                                      onPressed: _openCamera,
                                      icon: const Icon(Icons.videocam_outlined, size: 18),
                                      label: const Text('Buka kamera'),
                                      style: FilledButton.styleFrom(shape: const StadiumBorder()),
                                    ),
                                    if (kIsWeb)
                                      OutlinedButton.icon(
                                        onPressed: _pickFileFallback,
                                        icon: const Icon(Icons.upload_file_rounded, size: 18),
                                        label: const Text('Pilih file (Web)'),
                                        style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ] else ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.lg),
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
                                color: Colors.black.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(AppRadius.full),
                              ),
                              child: const Text(
                                'Foto siap',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 18),
                    Text(
                      'Alasan menggunakan foto',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _alasanCtrl,
                      enabled: !_submitting,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText:
                            'Contoh: GPS belum bisa membaca lokasi meskipun saya di sekolah.',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _capturedBytes == null
                          ? 'Foto hanya dapat dilihat oleh Anda dan petugas pemeriksa yang berwenang.'
                          : 'Admin/guru memeriksa foto dan alasan sebelum kehadiran disahkan.',
                      style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant, height: 1.45),
                    ),
                    if (_errorMsg != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.errorContainer,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Text(
                          _errorMsg!,
                          style: TextStyle(color: p.onErrorContainer, fontSize: 13),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    PrimaryActionButton(
                      label: 'Kirim pengajuan',
                      loading: _submitting,
                      glow: !cameraActive,
                      onPressed: _capturing ? null : _submit,
                    ),
                    const SizedBox(height: 10),
                    if (_capturedBytes != null)
                      SecondaryActionButton(
                        label: 'Ambil ulang foto',
                        onPressed: _submitting || _capturing
                            ? null
                            : () => setState(() => _capturedBytes = null),
                      )
                    else
                      Center(
                        child: Text(
                          'Waktu pengajuan dicatat saat diterima server.',
                          style: TextStyle(fontSize: 12, color: p.onSurfaceVariant),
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

  Widget _kvRow(BuildContext context, String label, String value, {bool isMono = false}) {
    final p = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: p.onSurfaceVariant)),
        Text(
          value,
          style: isMono
              ? AppTheme.monoStyle(
                  context,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: p.onSurface,
                )
              : TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.onSurface,
                ),
        ),
      ],
    );
  }
}
