import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/network/api_client.dart';
import '../../core/routing/app_router.dart';
import '../../core/services/native_fcm_service.dart';
import '../../core/services/web_notification_bridge.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/smpn_widgets.dart';
import '../operator_pejabat/lokasi_gps_screen.dart';
import 'dashboard_kelas_screen.dart';
import 'kendala_kelas_screen.dart';
import 'verifikasi_foto_screen.dart';
import 'verifikasi_izin_screen.dart';

class WaliShell extends ConsumerStatefulWidget {
  final int initialTab;

  const WaliShell({
    super.key,
    this.initialTab = 0,
  });

  @override
  ConsumerState<WaliShell> createState() => _WaliShellState();
}

class _WaliShellState extends ConsumerState<WaliShell> {
  late int _index;
  Timer? _pollTimer;
  List<Map<String, dynamic>> _notifications = [];
  final Set<int> _seenNotifIds = {};
  bool _initialPollDone = false;
  String _notifPermission = 'unsupported';
  WebPushEnvironment _pushEnv = const WebPushEnvironment();
  int _subscribedDeviceCount = 0;
  bool _fcmReady = false;
  bool _fcmTokenRegistered = false;
  bool _nativeFcmAvailable = false;
  bool _pushBusy = false;
  bool _bannerDismissed = false;
  Map<String, dynamic>? _activeAlert;

  bool get _isNativeMobile => !kIsWeb && isNativeFcmSupported;

  bool get _isPushActiveOnDevice {
    if (_isNativeMobile) {
      return _nativeFcmAvailable && _fcmTokenRegistered;
    }
    return _notifPermission == 'granted' && _subscribedDeviceCount > 0;
  }

  @override
  void initState() {
    super.initState();
    _index = widget.initialTab.clamp(0, 4);
    final pendingTab = consumePendingWaliTab() ?? consumePendingNativeFcmTab();
    if (pendingTab != null) {
      _index = waliTabIndexFromQuery(pendingTab);
    }
    listenWaliDeepLinkTab((tab) {
      if (!mounted) return;
      setState(() => _index = waliTabIndexFromQuery(tab));
      _fetchNotifications();
    });
    listenNativeFcmDeepLinkTab((tab) {
      if (!mounted) return;
      setState(() => _index = waliTabIndexFromQuery(tab));
      _fetchNotifications();
    });

    _notifPermission = getWebNotificationPermission();
    _fetchNotifications();
    unawaited(_refreshPushEnvironmentAndStatus(autoSyncIfGranted: true));

    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _fetchNotifications();
    });
  }

  @override
  void didUpdateWidget(covariant WaliShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      setState(() => _index = widget.initialTab.clamp(0, 4));
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  String _titleForJenis(String jenis) {
    switch (jenis) {
      case 'PENGAJUAN_FOTO_BARU':
        return 'Pengajuan Foto (GPS Error)';
      case 'PENGAJUAN_SAKIT_BARU':
        return 'Pengajuan Sakit Baru';
      case 'PENGAJUAN_IZIN_BARU':
        return 'Pengajuan Izin Baru';
      case 'LAPORAN_KENDALA_BARU':
        return 'Laporan Kendala Baru';
      default:
        return 'Peringatan MyAbsensi 292';
    }
  }

  int _tabForReferensi(String? refTipe) {
    switch (refTipe) {
      case 'PENGAJUAN_FOTO':
        return 0;
      case 'PENGAJUAN':
        return 2;
      case 'LAPORAN_KENDALA':
        return 3;
      default:
        return 1;
    }
  }

  String _urlForReferensi(String? refTipe) {
    switch (refTipe) {
      case 'PENGAJUAN_FOTO':
        return '/#/wali?tab=antrean';
      case 'PENGAJUAN':
        return '/#/wali?tab=izin';
      case 'LAPORAN_KENDALA':
        return '/#/wali?tab=kendala';
      default:
        return '/#/wali?tab=dasbor';
    }
  }

  String _tagForNotif(Map<String, dynamic> notif) {
    final refTipe = notif['referensiTipe']?.toString();
    final refId = notif['referensiId'];
    if (refId != null) {
      if (refTipe == 'PENGAJUAN_FOTO') return 'foto-$refId';
      if (refTipe == 'PENGAJUAN') return 'pengajuan-$refId';
      if (refTipe == 'LAPORAN_KENDALA') return 'kendala-$refId';
    }
    return 'myabsensi-${notif['id']}';
  }

  Future<void> _refreshPushEnvironmentAndStatus({bool autoSyncIfGranted = false}) async {
    final env = await getWebPushEnvironment();
    int count = _subscribedDeviceCount;
    bool fcmReady = _fcmReady;
    bool fcmTokenRegistered = _fcmTokenRegistered;

    try {
      final statusRes = await ApiClient.instance.get('/notifikasi/web-push-status');
      if (statusRes is Map) {
        count = (statusRes['subscribedCount'] as num?)?.toInt() ?? 0;
        fcmReady = statusRes['fcmReady'] == true;
        fcmTokenRegistered = statusRes['fcmTokenRegistered'] == true;
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _pushEnv = env;
        _notifPermission = env.permission;
        _subscribedDeviceCount = count;
        _fcmReady = fcmReady;
        _fcmTokenRegistered = fcmTokenRegistered;
        _nativeFcmAvailable = isNativeFcmAvailable;
      });
    }

    if (autoSyncIfGranted) {
      if (_isNativeMobile) {
        final fcmResult = await syncNativeFcmToken();
        if (mounted) {
          setState(() {
            _nativeFcmAvailable = fcmResult.available;
            if (fcmResult.tokenRegistered) {
              _fcmTokenRegistered = true;
            }
          });
        }
      } else if (env.permission == 'granted' && env.pushSupported) {
        await _syncWebPushSubscription();
      }
    }
  }

  Future<bool> _syncWebPushSubscription({bool sendConfirmationPush = false}) async {
    try {
      final keyRes =
          await ApiClient.instance.get('/notifikasi/vapid-public-key') as Map<String, dynamic>;
      final publicKey = keyRes['publicKey']?.toString();
      if (publicKey == null || publicKey.isEmpty) return false;

      final result = await requestAndSubscribeWebPush(publicKey);
      if (mounted) {
        setState(() => _notifPermission = result.permission);
      }

      final sub = result.subscription;
      if (sub != null && sub['endpoint'] != null && sub['keys'] is Map) {
        final keys = Map<String, dynamic>.from(sub['keys'] as Map);
        await ApiClient.instance.post(
          '/notifikasi/web-push-subscribe',
          data: {
            'endpoint': sub['endpoint'].toString(),
            'keys': {
              'p256dh': keys['p256dh'].toString(),
              'auth': keys['auth'].toString(),
            },
            'userAgent': kIsWeb ? 'Web Browser (MyAbsensi 292)' : 'Mobile App',
          },
        );
        await _refreshPushEnvironmentAndStatus();
        if (sendConfirmationPush) {
          try {
            await ApiClient.instance.post('/notifikasi/web-push-test');
          } catch (_) {}
        }
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _enablePhoneNotifications() async {
    if (_pushBusy) return;

    if (_isNativeMobile) {
      setState(() => _pushBusy = true);
      try {
        final res = await syncNativeFcmToken();
        await _refreshPushEnvironmentAndStatus();
        if (!mounted) return;
        setState(() => _nativeFcmAvailable = res.available);

        if (res.tokenRegistered) {
          if (_fcmReady) {
            try {
              await ApiClient.instance.post('/notifikasi/web-push-test');
            } catch (_) {}
            if (!mounted) return;
            showAppSnackBar(
              context,
              'Firebase Cloud aktif! Notifikasi tes sudah dikirim ke HP Anda.',
            );
          } else {
            showAppSnackBar(
              context,
              'Token HP terdaftar, namun kredensial Firebase Server di backend belum diisi.',
            );
          }
        } else if (res.error == 'FIREBASE_NOT_CONFIGURED') {
          showAppSnackBar(
            context,
            'APK ini belum berisi file google-services.json Firebase. Tambahkan secret Firebase di GitHub terlebih dahulu.',
            isError: true,
          );
        } else if (res.error == 'PERMISSION_DENIED') {
          showAppSnackBar(
            context,
            'Izin notifikasi ditolak. Aktifkan melalui Pengaturan Aplikasi → MyAbsensi 292 → Notifikasi.',
            isError: true,
          );
        } else {
          showAppSnackBar(
            context,
            'Gagal mengaktifkan Firebase Cloud di HP ini. Pastikan koneksi internet aktif dan coba lagi.',
            isError: true,
          );
        }
      } finally {
        if (mounted) {
          setState(() => _pushBusy = false);
        }
      }
      return;
    }

    if (_pushEnv.needsIosHomeScreenInstall) {
      showAppSnackBar(
        context,
        'Di iPhone/iPad, ketuk tombol Bagikan lalu "Tambahkan ke Layar Utama" terlebih dahulu untuk mengaktifkan push notifikasi.',
      );
      return;
    }

    setState(() => _pushBusy = true);
    try {
      final subscribed = await _syncWebPushSubscription(sendConfirmationPush: true);
      if (!mounted) return;
      if (subscribed) {
        showAppSnackBar(
          context,
          'Push notifikasi HP aktif! Notifikasi tes sudah dikirim ke bilah notifikasi HP Anda.',
        );
      } else if (_notifPermission == 'denied') {
        showAppSnackBar(
          context,
          'Izin notifikasi diblokir browser. Aktifkan melalui Pengaturan Situs di browser HP Anda.',
          isError: true,
        );
      } else if (!_pushEnv.isSecureContext) {
        showAppSnackBar(
          context,
          'Push notifikasi membutuhkan koneksi HTTPS (buka melalui https://absensi-smpn292-app.vercel.app).',
          isError: true,
        );
      } else {
        showAppSnackBar(
          context,
          'Perangkat belum berhasil didaftarkan untuk push notifikasi. Pastikan browser mendukung Web Push dan coba lagi.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _pushBusy = false);
      }
    }
  }

  Future<void> _sendTestPhoneNotification() async {
    if (_pushBusy) return;
    setState(() => _pushBusy = true);
    try {
      if (_isNativeMobile && !_fcmTokenRegistered) {
        await syncNativeFcmToken();
      } else if (!_isNativeMobile && _subscribedDeviceCount == 0 && _pushEnv.pushSupported) {
        await _syncWebPushSubscription();
      }
      final res = await ApiClient.instance.post('/notifikasi/web-push-test');
      if (!mounted) return;
      final sent = res is Map ? ((res['sent'] as num?)?.toInt() ?? 0) : 0;
      if (sent > 0) {
        showAppSnackBar(
          context,
          'Notifikasi tes dikirim ke $sent perangkat terdaftar! Cek bilah notifikasi di atas.',
        );
      } else {
        showAppSnackBar(
          context,
          'Belum ada perangkat HP aktif. Ketuk "Aktifkan Push HP" terlebih dahulu.',
          isError: true,
        );
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(
          context,
          'Gagal mengirim notifikasi tes ke server. Coba lagi sebentar.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _pushBusy = false);
      }
    }
  }

  Future<void> _fetchNotifications() async {
    try {
      final rawList = await ApiClient.instance.get('/notifikasi') as List<dynamic>;
      final items = rawList
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      final newlyArrived = <Map<String, dynamic>>[];
      for (final n in items) {
        final id = (n['id'] as num?)?.toInt();
        final unread = n['dibaca'] != true;
        if (id != null && !_seenNotifIds.contains(id)) {
          _seenNotifIds.add(id);
          if (_initialPollDone && unread) {
            newlyArrived.add(n);
          }
        }
      }
      _initialPollDone = true;

      if (newlyArrived.isNotEmpty) {
        final latest = newlyArrived.first;
        // Cegah bunyi ganda bila server Web Push/FCM sudah aktif pada perangkat ini.
        if (kIsWeb && _subscribedDeviceCount == 0) {
          final title = _titleForJenis(latest['jenis']?.toString() ?? '');
          final body = latest['pesan']?.toString() ?? 'Ada laporan siswa baru untuk ditinjau.';
          unawaited(
            showWebLocalNotification(
              title: title,
              body: body,
              tag: _tagForNotif(latest),
              url: _urlForReferensi(latest['referensiTipe']?.toString()),
              renotify: false,
            ),
          );
        }
        if (mounted) {
          setState(() {
            _activeAlert = latest;
          });
        }
      } else if (_activeAlert == null && mounted) {
        final firstUnread = items
            .where((n) => n['dibaca'] != true)
            .cast<Map<String, dynamic>?>()
            .firstOrNull;
        if (firstUnread != null) {
          setState(() => _activeAlert = firstUnread);
        }
      }

      if (mounted) {
        setState(() => _notifications = items);
      }
    } catch (_) {
      // Abaikan error polling sementara
    }
  }

  Future<void> _openNotificationTarget(Map<String, dynamic> notif) async {
    final id = (notif['id'] as num?)?.toInt();
    final tabIdx = _tabForReferensi(notif['referensiTipe']?.toString());
    if (mounted) {
      setState(() {
        _index = tabIdx;
        if (_activeAlert?['id'] == id) _activeAlert = null;
        for (final n in _notifications) {
          if (n['id'] == id) n['dibaca'] = true;
        }
      });
    }
    if (id != null) {
      try {
        await ApiClient.instance.patch('/notifikasi/$id/baca');
      } catch (_) {}
    }
  }

  void _showNotificationSheet() {
    unawaited(_refreshPushEnvironmentAndStatus());
    final p = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surfaceContainerHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isPushActive = _isPushActiveOnDevice;
          final statusLabel = _isNativeMobile
              ? (isPushActive
                  ? (_fcmReady
                      ? 'Push HP Aktif (Firebase Cloud)'
                      : 'Token HP Terdaftar (Menunggu Server)')
                  : 'Push HP Belum Aktif (Firebase Cloud)')
              : (isPushActive
                  ? 'Push HP Aktif ($_subscribedDeviceCount perangkat)'
                  : 'Push HP Belum Aktif');

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.notifications_active_rounded, color: p.primary, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Notifikasi Laporan Masuk',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: p.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isPushActive
                          ? p.primary.withValues(alpha: p.isDark ? 0.2 : 0.08)
                          : p.surfaceContainer,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: isPushActive
                            ? p.primary.withValues(alpha: 0.35)
                            : p.outlineVariant,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isPushActive
                                  ? Icons.mark_chat_unread_rounded
                                  : Icons.notifications_off_outlined,
                              size: 18,
                              color: isPushActive ? p.primary : p.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: p.onSurface,
                                ),
                              ),
                            ),
                            if (_pushBusy)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            else if (isPushActive)
                              FilledButton.tonal(
                                onPressed: () async {
                                  Navigator.of(ctx).pop();
                                  await _sendTestPhoneNotification();
                                },
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  minimumSize: const Size(0, 32),
                                ),
                                child: const Text('Tes Push HP', style: TextStyle(fontSize: 12)),
                              )
                            else
                              FilledButton(
                                onPressed: () async {
                                  Navigator.of(ctx).pop();
                                  await _enablePhoneNotifications();
                                  if (mounted) setSheetState(() {});
                                },
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  minimumSize: const Size(0, 32),
                                ),
                                child:
                                    const Text('Aktifkan Push HP', style: TextStyle(fontSize: 12)),
                              ),
                          ],
                        ),
                        if (_isNativeMobile && !_nativeFcmAvailable) ...[
                          const SizedBox(height: 6),
                          Text(
                            'APK ini belum terhubung ke google-services.json Firebase. Tambahkan secret GOOGLE_SERVICES_JSON_BASE64 di GitHub untuk build APK FCM penuh.',
                            style: TextStyle(fontSize: 11.5, color: p.onSurfaceVariant),
                          ),
                        ] else if (_isNativeMobile && _nativeFcmAvailable && !_fcmReady) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Kredensial Firebase Service Account belum ditambahkan di backend Vercel.',
                            style: TextStyle(fontSize: 11.5, color: p.onSurfaceVariant),
                          ),
                        ] else if (!_isNativeMobile && _pushEnv.needsIosHomeScreenInstall) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Di iPhone/iPad: ketuk Bagikan → "Tambahkan ke Layar Utama" terlebih dahulu agar push muncul seperti WhatsApp.',
                            style: TextStyle(fontSize: 11.5, color: p.onSurfaceVariant),
                          ),
                        ] else if (!_isNativeMobile && !_pushEnv.isSecureContext) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Push notifikasi memerlukan HTTPS (buka melalui https://absensi-smpn292-app.vercel.app).',
                            style: TextStyle(fontSize: 11.5, color: p.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_notifications.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          'Belum ada notifikasi laporan baru.',
                          style: TextStyle(color: p.onSurfaceVariant),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _notifications.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final n = _notifications[i];
                          final unread = n['dibaca'] != true;
                          return Material(
                            color: unread
                                ? p.primary.withValues(alpha: p.isDark ? 0.18 : 0.08)
                                : p.surfaceContainer,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppRadius.md),
                              ),
                              leading: Icon(
                                n['referensiTipe'] == 'PENGAJUAN_FOTO'
                                    ? Icons.camera_alt_rounded
                                    : n['referensiTipe'] == 'PENGAJUAN'
                                        ? Icons.event_note_rounded
                                        : Icons.report_problem_rounded,
                                color: unread ? p.primary : p.onSurfaceVariant,
                              ),
                              title: Text(
                                _titleForJenis(n['jenis']?.toString() ?? ''),
                                style: TextStyle(
                                  fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                                  fontSize: 13.5,
                                  color: p.onSurface,
                                ),
                              ),
                              subtitle: Text(
                                n['pesan']?.toString() ?? '',
                                style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant),
                              ),
                              trailing: unread
                                  ? Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: p.error,
                                        shape: BoxShape.circle,
                                      ),
                                    )
                                  : null,
                              onTap: () {
                                Navigator.of(ctx).pop();
                                _openNotificationTarget(n);
                              },
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = ref.watch(authProvider).user;
    final kelasName = user?.waliKelasNamaKelas ?? '-';
    final unreadCount = _notifications.where((n) => n['dibaca'] != true).length;
    final showEnableBanner = !_bannerDismissed &&
        (_isNativeMobile
            ? (_nativeFcmAvailable && !_fcmTokenRegistered)
            : (_notifPermission != 'unsupported' &&
                (_notifPermission != 'granted' ||
                    (_pushEnv.pushSupported && _subscribedDeviceCount == 0))));

    final pages = [
      VerifikasiFotoScreen(
        headerTitle: 'Pengajuan foto',
        headerSubtitle: 'Kelas $kelasName • Wali kelas',
        showBottomLogout: true,
      ),
      const DashboardKelasScreen(),
      const VerifikasiIzinScreen(),
      const KendalaKelasScreen(),
      const LokasiGpsScreen(isWaliKelasScope: true),
    ];

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              if (showEnableBanner)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: LiquidGlassBox(
                    borderRadius: AppRadius.md,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    borderColor: p.primary.withValues(alpha: 0.4),
                    child: Row(
                      children: [
                        Icon(Icons.notifications_active_outlined, size: 18, color: p.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _isNativeMobile
                                ? 'Aktifkan notifikasi Firebase Cloud agar laporan izin/foto langsung masuk ke HP.'
                                : (_pushEnv.needsIosHomeScreenInstall
                                    ? 'Tambahkan ke Layar Utama (iPhone) untuk menerima push notifikasi seperti WhatsApp.'
                                    : 'Aktifkan push notifikasi HP agar laporan izin/foto langsung masuk seperti WhatsApp.'),
                            style: TextStyle(fontSize: 11.5, color: p.onSurface),
                          ),
                        ),
                        TextButton(
                          onPressed: _pushBusy ? null : _enablePhoneNotifications,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 32),
                          ),
                          child: Text(_pushBusy ? '...' : 'Aktifkan'),
                        ),
                        IconButton(
                          onPressed: () => setState(() => _bannerDismissed = true),
                          icon: const Icon(Icons.close_rounded, size: 16),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_activeAlert != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Material(
                    color: p.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, size: 20, color: p.onErrorContainer),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _titleForJenis(_activeAlert!['jenis']?.toString() ?? ''),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: p.onErrorContainer,
                                  ),
                                ),
                                Text(
                                  _activeAlert!['pesan']?.toString() ?? '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: p.onErrorContainer),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          FilledButton(
                            onPressed: () => _openNotificationTarget(_activeAlert!),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              minimumSize: const Size(0, 32),
                              backgroundColor: p.error,
                              foregroundColor: p.onError,
                            ),
                            child: const Text('Tinjau', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: Stack(
                  children: [
                    pages[_index],
                    Positioned(
                      right: 16,
                      bottom: 12,
                      child: FloatingActionButton.small(
                        heroTag: 'wali-notif-fab',
                        tooltip: 'Notifikasi laporan masuk',
                        onPressed: _showNotificationSheet,
                        child: Badge.count(
                          count: unreadCount,
                          isLabelVisible: unreadCount > 0,
                          child: const Icon(Icons.notifications_rounded),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: FigmaBottomNav(
          currentIndex: _index,
          labels: const ['Antrean', 'Dasbor', 'Izin', 'Kendala', 'GPS'],
          icons: const [
            Icons.pending_actions_rounded,
            Icons.dashboard_rounded,
            Icons.event_note_rounded,
            Icons.report_problem_rounded,
            Icons.location_on_rounded,
          ],
          onTap: (v) => setState(() => _index = v),
        ),
      ),
    );
  }
}
