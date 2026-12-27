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

String getWebNotificationPermission() => 'unsupported';

Future<WebPushEnvironment> getWebPushEnvironment() async {
  return const WebPushEnvironment();
}

Future<WebPushSubscribeResult> requestAndSubscribeWebPush(String? vapidPublicKey) async {
  return const WebPushSubscribeResult(permission: 'unsupported', error: 'UNSUPPORTED');
}

Future<String?> unsubscribeWebPushLocally() async => null;

String? consumePendingWaliTab() => null;

void listenWaliDeepLinkTab(void Function(String tab) onTab) {}

Future<bool> showWebLocalNotification({
  required String title,
  required String body,
  String tag = 'myabsensi-notif',
  String url = '/#/wali',
  bool renotify = false,
}) async {
  return false;
}
