import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../core/network/api_client.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';

enum _GpsViewState {
  loading,
  ready,
  problem,
  success,
  pendingPhoto,
}

class GpsValidasiScreen extends StatefulWidget {
  final VoidCallback? onGoHome;
  final VoidCallback? onGoRiwayat;
  final bool wrapInMobileFrame;

  const GpsValidasiScreen({
    super.key,
    this.onGoHome,
    this.onGoRiwayat,
    this.wrapInMobileFrame = false,
  });

  @override
  State<GpsValidasiScreen> createState() => _GpsValidasiScreenState();
}

class _GpsValidasiScreenState extends State<GpsValidasiScreen> {
  _GpsViewState _viewState = _GpsViewState.loading;
  DeviceLocationResult? _loc;
  Map<String, dynamic>? _today;
  Map<String, dynamic>? _gpsResult;
  String? _problemMessage;
  bool _submitting = false;
  String _idempotencyKey = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    _initCheck();
  }

  Future<void> _initCheck() async {
    setState(() {
      _viewState = _GpsViewState.loading;
      _problemMessage = null;
    });

    try {
      final today = await ApiClient.instance.get('/absensi/hari-ini') as Map<String, dynamic>;
      _today = today;
      final status = today['status']?.toString() ?? 'BELUM_ABSEN';
      final fotoAktif = today['pengajuanFotoAktif'] as Map<String, dynamic>?;

      if (status == 'HADIR' || status == 'TELAT') {
        if (mounted) {
          setState(() {
            _gpsResult = {
              'status': status,
              'jamAbsen': today['jamAbsen'],
              'tanggal': today['tanggal'],
            };
            _viewState = _GpsViewState.success;
          });
        }
        return;
      }

      if (fotoAktif?['status'] == 'PENDING') {
        if (mounted) {
          setState(() => _viewState = _GpsViewState.pendingPhoto);
        }
        return;
      }

      if (today['hariEfektif'] != true) {
        if (mounted) {
          setState(() {
            _problemMessage =
                'Hari ini bukan hari efektif sekolah (${today['keteranganHariNonEfektif'] ?? 'Libur'}). Absensi tidak dibuka.';
            _viewState = _GpsViewState.problem;
          });
        }
        return;
      }

      final loc = await LocationService.captureCurrentLocation();
      if (loc.isMocked) {
        throw LocationFailure(
          'Lokasi tiruan terdeteksi. Nonaktifkan aplikasi lokasi palsu terlebih dahulu.',
        );
      }

      if (mounted) {
        setState(() {
          _loc = loc;
          _viewState = _GpsViewState.ready;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _problemMessage = e.toString();
          _viewState = _GpsViewState.problem;
        });
      }
    }
  }

  Future<void> _submitGps() async {
    final loc = _loc;
    if (loc == null) {
      await _initCheck();
      return;
    }

    setState(() => _submitting = true);
    try {
      final deviceId = await ApiClient.instance.getOrCreateDeviceId();
      final res = await ApiClient.instance.post('/absensi/gps', data: {
        'latitude': loc.latitude,
        'longitude': loc.longitude,
        'akurasi': loc.akurasi,
        'isMocked': loc.isMocked,
        'kunciPermintaan': _idempotencyKey,
        'deviceId': deviceId,
      }) as Map<String, dynamic>;

      _idempotencyKey = const Uuid().v4();
      if (mounted) {
        setState(() {
          _gpsResult = res;
          _viewState = _GpsViewState.success;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _problemMessage = e.toString();
          _viewState = _GpsViewState.problem;
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _backToHome() {
    if (widget.onGoHome != null) {
      widget.onGoHome!();
    } else if (context.canPop()) {
      context.pop(true);
    } else {
      context.go('/siswa');
    }
  }

  Widget _maybeWrap(Widget child) {
    return widget.wrapInMobileFrame ? MobileFrameWrapper(child: child) : child;
  }

  @override
  Widget build(BuildContext context) {
    switch (_viewState) {
      case _GpsViewState.loading:
        return _maybeWrap(Scaffold(
          backgroundColor: AppTheme.pageBg,
          body: SafeArea(
            child: Column(
              children: [
                FigmaPageHeader(
                  title: 'Absen dengan GPS',
                  subtitle: 'Metode utama • tanpa foto',
                  onBack: _backToHome,
                ),
                const Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: AppTheme.emeraldPrimary),
                        SizedBox(height: 16),
                        Text(
                          'Memeriksa lokasi GPS Anda...',
                          style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ));

      case _GpsViewState.ready:
        final tanggalText = formatTanggalLengkapStr(_today?['tanggal']?.toString());
        return _maybeWrap(Scaffold(
          backgroundColor: AppTheme.pageBg,
          body: SafeArea(
            child: Column(
              children: [
                FigmaPageHeader(
                  title: 'Absen dengan GPS',
                  subtitle: 'Metode utama • tanpa foto',
                  onBack: _backToHome,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      // Ilustrasi peta bersih tanpa membocorkan koordinat/radius (BR-05)
                      Container(
                        height: 205,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDDE7E1),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(17),
                          child: Stack(
                            children: [
                              CustomPaint(
                                size: Size.infinite,
                                painter: _SchoolMapMockPainter(),
                              ),
                              Positioned(
                                top: 14,
                                left: 14,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Text(
                                    'Lokasi terdeteksi',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.emeraldPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              Center(
                                child: Container(
                                  width: 130,
                                  height: 112,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFB7CBBF),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'SMPN 292',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: AppTheme.emeraldPrimary,
                                        ),
                                      ),
                                      Transform.translate(
                                        offset: const Offset(0, 12),
                                        child: Container(
                                          width: 48,
                                          height: 48,
                                          decoration: const BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.location_on_outlined,
                                            color: AppTheme.emeraldPrimary,
                                            size: 26,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: StatusPill(
                          label: 'Lokasi memenuhi ketentuan',
                          bg: AppTheme.sageSoft,
                          fg: AppTheme.emeraldPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Siap mencatat kehadiran',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Lokasi Anda sudah diperiksa. Tekan tombol di bawah untuk mengirim absensi.',
                        style: TextStyle(fontSize: 13, color: AppTheme.textMuted, height: 1.45),
                      ),
                      const SizedBox(height: 18),
                      SmpnCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tanggalText,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Jam kehadiran mengikuti waktu server.',
                              style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      PrimaryActionButton(
                        label: 'Kirim absensi GPS',
                        loading: _submitting,
                        onPressed: _submitGps,
                      ),
                      const SizedBox(height: 12),
                      SecondaryActionButton(
                        label: 'Kembali',
                        onPressed: _backToHome,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ));

      case _GpsViewState.success:
        final status = _gpsResult?['status']?.toString() ?? 'HADIR';
        final jamMenit = formatJamMenit(_gpsResult?['jamAbsen']?.toString());
        final tgl = formatTanggalBulan(
          _gpsResult?['tanggal']?.toString() ?? _today?['tanggal']?.toString(),
        );
        return _maybeWrap(Scaffold(
          backgroundColor: AppTheme.pageBg,
          body: SafeArea(
            child: Column(
              children: [
                FigmaPageHeader(
                  title: 'Absensi berhasil',
                  subtitle: 'Metode utama • GPS',
                  onBack: _backToHome,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                    child: Column(
                      children: [
                        const Spacer(flex: 1),
                        Container(
                          width: 92,
                          height: 92,
                          decoration: const BoxDecoration(
                            color: AppTheme.sageSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: AppTheme.emeraldPrimary,
                            size: 40,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Anda sudah absen',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Jam absen $jamMenit WIB • $tgl',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14, color: AppTheme.textMuted),
                        ),
                        const SizedBox(height: 20),
                        StatusPill.fromStatus(status, uppercase: true),
                        const Spacer(flex: 2),
                        PrimaryActionButton(
                          label: 'Kembali ke beranda',
                          onPressed: _backToHome,
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ));

      case _GpsViewState.pendingPhoto:
        final fotoAktif = _today?['pengajuanFotoAktif'] as Map<String, dynamic>?;
        final jamKirim = formatJamMenit(fotoAktif?['waktuPengajuan']?.toString());
        final tglLengkap = formatTanggalLengkapStr(_today?['tanggal']?.toString());
        return _maybeWrap(Scaffold(
          backgroundColor: AppTheme.pageBg,
          body: SafeArea(
            child: Column(
              children: [
                FigmaPageHeader(
                  title: 'Status pengajuan',
                  subtitle: tglLengkap,
                  onBack: _backToHome,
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
                            _kvRow('Dikirim', '$jamKirim WIB'),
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
                        label: 'Lihat riwayat',
                        onPressed: () {
                          if (widget.onGoRiwayat != null) {
                            widget.onGoRiwayat!();
                          } else {
                            context.go('/siswa');
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ));

      case _GpsViewState.problem:
        return _maybeWrap(Scaffold(
          backgroundColor: AppTheme.pageBg,
          body: SafeArea(
            child: Column(
              children: [
                FigmaPageHeader(
                  title: 'Absen dengan GPS',
                  subtitle: 'Absensi harian',
                  onBack: _backToHome,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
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
                            Icons.location_on_outlined,
                            color: AppTheme.amberText,
                            size: 38,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Lokasi belum dapat divalidasi',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _problemMessage ??
                            'Aktifkan izin lokasi dan coba kembali. Pastikan Anda berada di area sekolah.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: AppTheme.textMuted, height: 1.45),
                      ),
                      const SizedBox(height: 22),
                      const SmpnCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Masih mengalami kendala?',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Anda dapat mengajukan foto wajah beserta alasan untuk diperiksa oleh admin/guru.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.textMuted,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      PrimaryActionButton(
                        label: 'Coba GPS lagi',
                        onPressed: _initCheck,
                      ),
                      const SizedBox(height: 12),
                      SecondaryActionButton(
                        label: 'Ajukan dengan foto',
                        onPressed: () async {
                          final changed = await context.push<bool>('/siswa/foto');
                          if (changed == true) await _initCheck();
                        },
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: TextButton(
                          onPressed: () => context.push('/siswa/kendala'),
                          child: const Text(
                            'Laporkan kendala',
                            style: TextStyle(
                              color: AppTheme.emeraldPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ));
    }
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

class _SchoolMapMockPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(0, size.height * 0.22), Offset(size.width, size.height * 0.24), roadPaint);
    canvas.drawLine(Offset(0, size.height * 0.78), Offset(size.width, size.height * 0.80), roadPaint);
    canvas.drawLine(Offset(size.width * 0.22, 0), Offset(size.width * 0.19, size.height), roadPaint);
    canvas.drawLine(Offset(size.width * 0.70, 0), Offset(size.width * 0.67, size.height), roadPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
