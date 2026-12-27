import 'package:flutter/foundation.dart';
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

class _GpsViewStateHelper {
  static String formatAkurasiLabel(double akurasi, double ambang) {
    if (akurasi <= 0) return 'Sinyal GPS terdeteksi';
    if (akurasi <= ambang) return 'Sinyal GPS baik • Siap divalidasi server';
    return 'Sinyal GPS lemah • Disarankan pindah ke area terbuka';
  }
}

class _GpsValidasiScreenState extends State<GpsValidasiScreen> with WidgetsBindingObserver {
  _GpsViewState _viewState = _GpsViewState.loading;
  DeviceLocationResult? _loc;
  Map<String, dynamic>? _today;
  Map<String, dynamic>? _gpsResult;
  String? _problemMessage;
  LocationFailureType? _failureType;
  bool _submitting = false;
  bool _refreshingLoc = false;
  String _idempotencyKey = const Uuid().v4();

  double get _targetAccuracyMeters {
    final ambang = (_today?['ambangAkurasiGps'] as num?)?.toDouble() ?? 50.0;
    return ambang.clamp(15.0, 50.0).toDouble();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCheck();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !kIsWeb &&
        _viewState == _GpsViewState.ready &&
        !_refreshingLoc &&
        (_loc == null || !_loc!.isFreshAt())) {
      _refreshLocationOnly(silent: true);
    }
  }

  Future<void> _initCheck() async {
    if (kIsWeb) {
      setState(() {
        _failureType = null;
        _problemMessage =
            'Absensi GPS hanya dapat dilakukan melalui aplikasi Android sekolah. Gunakan APK Android, atau ajukan absensi foto / laporkan kendala.';
        _viewState = _GpsViewState.problem;
      });
      return;
    }

    setState(() {
      _viewState = _GpsViewState.loading;
      _problemMessage = null;
      _failureType = null;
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

      if (today['bisaAbsenGps'] == false) {
        if (mounted) {
          setState(() {
            _problemMessage = today['alasanTidakBisaAbsenGps']?.toString() ??
                'Absensi GPS saat ini tidak tersedia.';
            _viewState = _GpsViewState.problem;
          });
        }
        return;
      }

      final loc = await LocationService.captureCurrentLocation(
        desiredAccuracyMeters: _targetAccuracyMeters,
      );
      if (loc.isMocked) {
        throw LocationFailure(
          'Lokasi tiruan terdeteksi. Nonaktifkan aplikasi lokasi palsu terlebih dahulu.',
          type: LocationFailureType.mockDetected,
        );
      }

      if (mounted) {
        setState(() {
          _loc = loc;
          _idempotencyKey = const Uuid().v4();
          _viewState = _GpsViewState.ready;
        });
      }
    } on LocationFailure catch (e) {
      if (mounted) {
        setState(() {
          _failureType = e.type;
          _problemMessage = e.message;
          _viewState = _GpsViewState.problem;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _failureType = null;
          _problemMessage = e.toString();
          _viewState = _GpsViewState.problem;
        });
      }
    }
  }

  Future<void> _refreshLocationOnly({bool silent = false}) async {
    if (_refreshingLoc || _submitting) return;
    setState(() => _refreshingLoc = true);
    try {
      final loc = await LocationService.captureCurrentLocation(
        desiredAccuracyMeters: _targetAccuracyMeters,
      );
      if (mounted) {
        setState(() {
          _loc = loc;
          _idempotencyKey = const Uuid().v4();
        });
        if (!silent) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Lokasi GPS diperbarui.')),
          );
        }
      }
    } on LocationFailure catch (e) {
      if (mounted) {
        setState(() {
          _failureType = e.type;
          _problemMessage = e.message;
          _viewState = _GpsViewState.problem;
        });
      }
    } catch (e) {
      if (mounted && !silent) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _refreshingLoc = false);
    }
  }

  Future<void> _submitGps() async {
    if (_submitting || _refreshingLoc) return;
    var loc = _loc;
    if (loc == null) {
      await _initCheck();
      return;
    }

    setState(() => _submitting = true);
    try {
      if (!loc.isFreshAt()) {
        final refreshed = await LocationService.captureCurrentLocation(
          desiredAccuracyMeters: _targetAccuracyMeters,
        );
        if (refreshed.isMocked) {
          throw LocationFailure(
            'Lokasi tiruan terdeteksi. Nonaktifkan aplikasi lokasi palsu terlebih dahulu.',
            type: LocationFailureType.mockDetected,
          );
        }
        loc = refreshed;
        if (mounted) setState(() => _loc = refreshed);
      }

      final deviceId = await ApiClient.instance.getOrCreateDeviceId();
      if (!mounted) return;
      if (loc.isMocked || !loc.hasValidReading || !loc.isFreshAt()) {
        throw LocationFailure('Data lokasi tidak valid. Perbarui lokasi sebelum mengirim.');
      }
      final res = await ApiClient.instance.post('/absensi/gps', data: {
        'latitude': loc.latitude,
        'longitude': loc.longitude,
        'akurasi': loc.akurasi,
        'isMocked': loc.isMocked,
        'capturedAtUtc': loc.capturedAt.toUtc().toIso8601String(),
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
    } on LocationFailure catch (e) {
      if (mounted) {
        setState(() {
          _failureType = e.type;
          _problemMessage = e.message;
          _viewState = _GpsViewState.problem;
        });
      }
    } on ApiException catch (e) {
      if (e.code != 'NETWORK_ERROR') {
        _idempotencyKey = const Uuid().v4();
      }
      if (mounted) {
        setState(() {
          _failureType = null;
          _problemMessage = e.message;
          _viewState = _GpsViewState.problem;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _failureType = null;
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
    final p = context.palette;

    switch (_viewState) {
      case _GpsViewState.loading:
        return _maybeWrap(Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(
              children: [
                FigmaPageHeader(
                  title: 'Absen dengan GPS',
                  subtitle: 'Metode utama • tanpa foto',
                  onBack: _backToHome,
                ),
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: p.primary),
                        const SizedBox(height: 16),
                        Text(
                          'Memeriksa sinyal GPS terbaik...',
                          style: TextStyle(color: p.onSurfaceVariant, fontSize: 14),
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
        final ambang = (_today?['ambangAkurasiGps'] as num?)?.toDouble() ?? 50.0;
        final akurasi = _loc?.akurasi ?? 0;
        final isAccurateEnough = akurasi > 0 && akurasi <= ambang;

        return _maybeWrap(Scaffold(
          backgroundColor: Colors.transparent,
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
                      // Ilustrasi peta Royal Sapphire bersih tanpa membocorkan koordinat/radius (BR-05)
                      Container(
                        height: 205,
                        decoration: BoxDecoration(
                          color: p.isDark
                              ? const Color(0xFF0B1B2E)
                              : const Color(0xFFDCE8F7),
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(color: p.outlineVariant),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.lg - 1),
                          child: Stack(
                            children: [
                              CustomPaint(
                                size: Size.infinite,
                                painter: _SchoolMapMockPainter(isDark: p.isDark),
                              ),
                              Positioned(
                                top: 14,
                                left: 14,
                                child: StatusPill.fromStatus(
                                  isAccurateEnough ? 'HADIR' : 'TELAT',
                                  labelOverride:
                                      isAccurateEnough ? 'Sinyal GPS baik' : 'Sinyal GPS lemah',
                                  showDot: true,
                                ),
                              ),
                              Center(
                                child: Container(
                                  width: 136,
                                  height: 112,
                                  decoration: BoxDecoration(
                                    color: p.primaryContainer.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(AppRadius.md),
                                    border: Border.all(
                                      color: p.primary.withValues(alpha: 0.45),
                                    ),
                                  ),
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'SMPN 292',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          color: p.onPrimaryContainer,
                                        ),
                                      ),
                                      Transform.translate(
                                        offset: const Offset(0, 12),
                                        child: Container(
                                          width: 48,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            color: p.surfaceContainerLowest,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: p.primary.withValues(alpha: 0.3),
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.location_on_outlined,
                                            color: p.primary,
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
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: StatusPill.fromStatus(
                          isAccurateEnough ? 'HADIR' : 'TELAT',
                          labelOverride: _GpsViewStateHelper.formatAkurasiLabel(akurasi, ambang),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Siap mencatat kehadiran',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w400,
                          color: p.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isAccurateEnough
                            ? 'Koordinat perangkat telah terbaca. Tekan tombol di bawah untuk memvalidasi di server dan mencatat absensi.'
                            : 'Akurasi GPS belum optimal. Anda dapat memperbarui lokasi di area lebih terbuka sebelum mengirim.',
                        style: TextStyle(fontSize: 13, color: p.onSurfaceVariant, height: 1.45),
                      ),
                      const SizedBox(height: 16),
                      SmpnCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tanggalText,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: p.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Jam kehadiran dan validasi radius diproses di server.',
                              style: TextStyle(fontSize: 13, color: p.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      PrimaryActionButton(
                        label: 'Kirim absensi GPS',
                        icon: Icons.send_rounded,
                        loading: _submitting,
                        onPressed: _refreshingLoc ? null : _submitGps,
                      ),
                      const SizedBox(height: 10),
                      SecondaryActionButton(
                        label: _refreshingLoc ? 'Memperbarui lokasi...' : 'Perbarui lokasi GPS',
                        icon: Icons.refresh_rounded,
                        onPressed: (_submitting || _refreshingLoc) ? null : _refreshLocationOnly,
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: _backToHome,
                          child: Text(
                            'Kembali',
                            style: TextStyle(
                              color: p.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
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

      case _GpsViewState.success:
        final status = _gpsResult?['status']?.toString() ?? 'HADIR';
        final jamMenit = formatJamMenit(_gpsResult?['jamAbsen']?.toString());
        final tgl = formatTanggalBulan(
          _gpsResult?['tanggal']?.toString() ?? _today?['tanggal']?.toString(),
        );
        return _maybeWrap(Scaffold(
          backgroundColor: Colors.transparent,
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
                          decoration: BoxDecoration(
                            color: p.successContainer,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.success.withValues(alpha: 0.45)),
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            color: p.onSuccessContainer,
                            size: 42,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          'Anda sudah absen',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w400,
                            color: p.onSurface,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Jam absen $jamMenit WIB • $tgl',
                          textAlign: TextAlign.center,
                          style: AppTheme.monoStyle(context, fontSize: 13),
                        ),
                        const SizedBox(height: 18),
                        StatusPill.fromStatus(status, uppercase: true, showDot: true),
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
          backgroundColor: Colors.transparent,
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
                            _kvRow(context, 'Dikirim', '$jamKirim WIB', isMono: true),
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
          backgroundColor: Colors.transparent,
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
                          decoration: BoxDecoration(
                            color: p.warningContainer,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.warning.withValues(alpha: 0.45)),
                          ),
                          child: Icon(
                            Icons.location_on_outlined,
                            color: p.onWarningContainer,
                            size: 38,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Lokasi belum dapat divalidasi',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w400,
                          color: p.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _problemMessage ??
                            'Aktifkan izin lokasi dan coba kembali. Pastikan Anda berada di area sekolah.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: p.onSurfaceVariant, height: 1.45),
                      ),
                      const SizedBox(height: 20),
                      SmpnCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Masih mengalami kendala?',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: p.onSurface,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Anda dapat mengajukan foto wajah beserta alasan untuk diperiksa oleh admin/guru.',
                              style: TextStyle(
                                fontSize: 13,
                                color: p.onSurfaceVariant,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      if (_failureType == LocationFailureType.serviceDisabled) ...[
                        PrimaryActionButton(
                          label: 'Buka Pengaturan GPS',
                          onPressed: () => LocationService.openLocationSettings(),
                        ),
                        const SizedBox(height: 10),
                      ] else if (_failureType == LocationFailureType.permissionDeniedForever) ...[
                        PrimaryActionButton(
                          label: 'Buka Pengaturan Izin',
                          onPressed: () => LocationService.openAppSettings(),
                        ),
                        const SizedBox(height: 10),
                      ],
                      PrimaryActionButton(
                        label: 'Coba GPS lagi',
                        icon: Icons.refresh_rounded,
                        onPressed: _initCheck,
                      ),
                      const SizedBox(height: 10),
                      SecondaryActionButton(
                        label: 'Ajukan dengan foto',
                        icon: Icons.photo_camera_outlined,
                        onPressed: () async {
                          final changed = await context.push<bool>('/siswa/foto');
                          if (mounted && changed == true) await _initCheck();
                        },
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: () => context.push('/siswa/kendala'),
                          child: Text(
                            'Laporkan kendala',
                            style: TextStyle(
                              color: p.primary,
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

class _SchoolMapMockPainter extends CustomPainter {
  final bool isDark;

  _SchoolMapMockPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = isDark
          ? const Color(0xFF60B2FF).withValues(alpha: 0.16)
          : Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(0, size.height * 0.22), Offset(size.width, size.height * 0.24), roadPaint);
    canvas.drawLine(Offset(0, size.height * 0.78), Offset(size.width, size.height * 0.80), roadPaint);
    canvas.drawLine(Offset(size.width * 0.22, 0), Offset(size.width * 0.19, size.height), roadPaint);
    canvas.drawLine(Offset(size.width * 0.70, 0), Offset(size.width * 0.67, size.height), roadPaint);
  }

  @override
  bool shouldRepaint(covariant _SchoolMapMockPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
