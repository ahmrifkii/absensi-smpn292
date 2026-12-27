import 'dart:convert';
import 'dart:js_interop';

@JS('myAbsensiPush.getPermission')
external JSString? _jsGetPermission();

@JS('myAbsensiPush.getEnvironmentInfo')
external JSPromise<JSString>? _jsGetEnvironmentInfo();

@JS('myAbsensiPush.requestAndSubscribe')
external JSPromise<JSString>? _jsRequestAndSubscribe(JSString vapidPublicKey);

@JS('myAbsensiPush.unsubscribeCurrent')
external JSPromise<JSString>? _jsUnsubscribeCurrent();

@JS('myAbsensiPush.consumePendingTab')
external JSString? _jsConsumePendingTab();

@JS('myAbsensiPush.registerTabListener')
external void _jsRegisterTabListener(JSFunction callback);

@JS('myAbsensiPush.showLocalNotification')
external JSPromise<JSBoolean>? _jsShowLocalNotification(
  JSString title,
  JSString body,
  JSString tag,
  JSString url,
  JSBoolean renotify,
);

class WebPushSubscribeResult {
  final String permission;
  final Map<String, dynamic>? subscription;
  final String? error;

  const WebPushSubscribeResult({
    required this.permission,
    this.subscription,
    this.error,
  });
}

class WebPushEnvironment {
  final String permission;
  final bool pushSupported;
  final bool isSecureContext;
  final bool isIos;
  final bool isStandalone;
  final bool hasSubscription;

  const WebPushEnvironment({
    this.permission = 'unsupported',
    this.pushSupported = false,
    this.isSecureContext = true,
    this.isIos = false,
    this.isStandalone = false,
    this.hasSubscription = false,
  });

  bool get needsIosHomeScreenInstall => isIos && !isStandalone;
}

String getWebNotificationPermission() {
  try {
    return _jsGetPermission()?.toDart ?? 'unsupported';
  } catch (_) {
    return 'unsupported';
  }
}

Future<WebPushEnvironment> getWebPushEnvironment() async {
  try {
    final promise = _jsGetEnvironmentInfo();
    if (promise == null) {
      return WebPushEnvironment(permission: getWebNotificationPermission());
    }
    final raw = (await promise.toDart).toDart;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return WebPushEnvironment(
      permission: decoded['permission']?.toString() ?? 'unsupported',
      pushSupported: decoded['pushSupported'] == true,
      isSecureContext: decoded['isSecureContext'] != false,
      isIos: decoded['isIos'] == true,
      isStandalone: decoded['isStandalone'] == true,
      hasSubscription: decoded['hasSubscription'] == true,
    );
  } catch (_) {
    return WebPushEnvironment(permission: getWebNotificationPermission());
  }
}

Future<WebPushSubscribeResult> requestAndSubscribeWebPush(String? vapidPublicKey) async {
  try {
    final promise = _jsRequestAndSubscribe((vapidPublicKey ?? '').toJS);
    if (promise == null) {
      return const WebPushSubscribeResult(permission: 'unsupported', error: 'UNSUPPORTED');
    }
    final raw = (await promise.toDart).toDart;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final perm = decoded['permission']?.toString() ?? 'default';
    final subRaw = decoded['subscription'];
    return WebPushSubscribeResult(
      permission: perm,
      subscription: subRaw is Map ? Map<String, dynamic>.from(subRaw) : null,
      error: decoded['error']?.toString(),
    );
  } catch (_) {
    return WebPushSubscribeResult(
      permission: getWebNotificationPermission(),
      error: 'BRIDGE_ERROR',
    );
  }
}

Future<String?> unsubscribeWebPushLocally() async {
  try {
    final promise = _jsUnsubscribeCurrent();
    if (promise == null) return null;
    final endpoint = (await promise.toDart).toDart;
    return endpoint.isEmpty ? null : endpoint;
  } catch (_) {
    return null;
  }
}

String? consumePendingWaliTab() {
  try {
    final tab = _jsConsumePendingTab()?.toDart;
    if (tab == null || tab.isEmpty) return null;
    return tab;
  } catch (_) {
    return null;
  }
}

void listenWaliDeepLinkTab(void Function(String tab) onTab) {
  try {
    _jsRegisterTabListener(((JSString tab) {
      onTab(tab.toDart);
    }).toJS);
  } catch (_) {}
}

Future<bool> showWebLocalNotification({
  required String title,
  required String body,
  String tag = 'myabsensi-notif',
  String url = '/#/wali',
  bool renotify = false,
}) async {
  try {
    final promise = _jsShowLocalNotification(
      title.toJS,
      body.toJS,
      tag.toJS,
      url.toJS,
      renotify.toJS,
    );
    if (promise == null) return false;
    return (await promise.toDart).toDart;
  } catch (_) {
    return false;
  }
}
