import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../network/api_client.dart';

const String kMyAbsensiFcmChannelId = 'myabsensi_urgent';
const String kMyAbsensiFcmChannelName = 'Notifikasi Laporan Siswa';
const String kMyAbsensiFcmChannelDescription =
    'Notifikasi prioritas tinggi untuk pengajuan sakit, izin, foto GPS error, dan kendala siswa.';

class NativeFcmResult {
  final bool supported;
  final bool available;
  final bool permissionGranted;
  final bool tokenRegistered;
  final String? error;

  const NativeFcmResult({
    this.supported = false,
    this.available = false,
    this.permissionGranted = false,
    this.tokenRegistered = false,
    this.error,
  });
}

final FlutterLocalNotificationsPlugin _localNotifications =
    FlutterLocalNotificationsPlugin();

bool _initialized = false;
bool _firebaseReady = false;
String? _pendingTab;
void Function(String tab)? _tabListener;
StreamSubscription<String>? _tokenRefreshSub;
StreamSubscription<RemoteMessage>? _onMessageSub;
StreamSubscription<RemoteMessage>? _onOpenedAppSub;

bool get isNativeFcmSupported => Platform.isAndroid || Platform.isIOS;

bool get isNativeFcmAvailable => _firebaseReady;

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

String? _extractTabFromData(Map<String, dynamic> data) {
  final direct = data['tab']?.toString().trim();
  if (direct != null && direct.isNotEmpty) return direct;

  final url = data['url']?.toString();
  if (url != null && url.contains('?')) {
    final qIdx = url.indexOf('?');
    final params = Uri.splitQueryString(url.substring(qIdx + 1));
    final fromUrl = params['tab']?.trim();
    if (fromUrl != null && fromUrl.isNotEmpty) return fromUrl;
  }

  final refTipe = data['referensiTipe']?.toString();
  switch (refTipe) {
    case 'PENGAJUAN_FOTO':
      return 'antrean';
    case 'PENGAJUAN':
      return 'izin';
    case 'LAPORAN_KENDALA':
      return 'kendala';
    default:
      return null;
  }
}

void _dispatchTab(String? tab) {
  if (tab == null || tab.isEmpty) return;
  final listener = _tabListener;
  if (listener != null) {
    listener(tab);
  } else {
    _pendingTab = tab;
  }
}

Future<void> _postTokenIfAuthenticated(String token) async {
  if (token.length < 10) return;
  try {
    final jwt = await ApiClient.instance.getToken();
    if (jwt == null || jwt.isEmpty) return;
    await ApiClient.instance.post(
      '/auth/fcm-token',
      data: {'fcmToken': token},
    );
  } catch (_) {}
}

Future<void> _showHeadsUpNotification(RemoteMessage message) async {
  final title = message.notification?.title ??
      message.data['title']?.toString() ??
      'MyAbsensi 292 • Laporan Baru';
  final body = message.notification?.body ??
      message.data['body']?.toString() ??
      'Ada laporan siswa baru yang perlu ditinjau.';
  final tag = message.data['tag']?.toString();
  final payload = jsonEncode(message.data);

  final androidDetails = AndroidNotificationDetails(
    kMyAbsensiFcmChannelId,
    kMyAbsensiFcmChannelName,
    channelDescription: kMyAbsensiFcmChannelDescription,
    importance: Importance.max,
    priority: Priority.max,
    playSound: true,
    enableVibration: true,
    tag: tag,
    ticker: title,
    category: AndroidNotificationCategory.message,
    visibility: NotificationVisibility.public,
  );
  const darwinDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );

  final notifId = (message.messageId ?? DateTime.now().millisecondsSinceEpoch.toString())
      .hashCode
      .abs();

  await _localNotifications.show(
    notifId,
    title,
    body,
    NotificationDetails(android: androidDetails, iOS: darwinDetails),
    payload: payload,
  );
}

Future<void> initializeNativeFcm() async {
  if (_initialized || !isNativeFcmSupported) return;
  _initialized = true;

  try {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _localNotifications.initialize(
      const InitializationSettings(android: androidInit, iOS: darwinInit),
      onDidReceiveNotificationResponse: (response) {
        final rawPayload = response.payload;
        if (rawPayload == null || rawPayload.isEmpty) return;
        try {
          final map = Map<String, dynamic>.from(jsonDecode(rawPayload) as Map);
          _dispatchTab(_extractTabFromData(map));
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          kMyAbsensiFcmChannelId,
          kMyAbsensiFcmChannelName,
          description: kMyAbsensiFcmChannelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
      );
    }
  } catch (_) {}

  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    _firebaseReady = true;
  } catch (_) {
    // google-services.json / GoogleService-Info.plist belum terpasang di build ini.
    _firebaseReady = false;
    return;
  }

  try {
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    final initialMsg = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMsg != null) {
      _pendingTab = _extractTabFromData(initialMsg.data);
    }

    _onMessageSub?.cancel();
    _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
      unawaited(_showHeadsUpNotification(message));
    });

    _onOpenedAppSub?.cancel();
    _onOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _dispatchTab(_extractTabFromData(message.data));
    });

    _tokenRefreshSub?.cancel();
    _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      unawaited(_postTokenIfAuthenticated(newToken));
    });
  } catch (_) {}
}

Future<NativeFcmResult> syncNativeFcmToken() async {
  if (!isNativeFcmSupported) {
    return const NativeFcmResult(supported: false);
  }

  await initializeNativeFcm();
  if (!_firebaseReady) {
    return const NativeFcmResult(
      supported: true,
      available: false,
      error: 'FIREBASE_NOT_CONFIGURED',
    );
  }

  try {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (Platform.isAndroid) {
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
    }

    final granted = settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
    if (!granted) {
      return const NativeFcmResult(
        supported: true,
        available: true,
        permissionGranted: false,
        error: 'PERMISSION_DENIED',
      );
    }

    final token = await FirebaseMessaging.instance.getToken();
    if (token == null || token.isEmpty) {
      return const NativeFcmResult(
        supported: true,
        available: true,
        permissionGranted: true,
        error: 'EMPTY_TOKEN',
      );
    }

    await ApiClient.instance.post(
      '/auth/fcm-token',
      data: {'fcmToken': token},
    );

    return const NativeFcmResult(
      supported: true,
      available: true,
      permissionGranted: true,
      tokenRegistered: true,
    );
  } catch (e) {
    return NativeFcmResult(
      supported: true,
      available: true,
      error: e.toString(),
    );
  }
}

Future<void> unregisterNativeFcmToken() async {
  if (!isNativeFcmSupported || !_firebaseReady) return;
  try {
    await FirebaseMessaging.instance.deleteToken();
  } catch (_) {}
}

String? consumePendingNativeFcmTab() {
  final tab = _pendingTab;
  _pendingTab = null;
  return (tab == null || tab.isEmpty) ? null : tab;
}

void listenNativeFcmDeepLinkTab(void Function(String tab) onTab) {
  _tabListener = onTab;
}
