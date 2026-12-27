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

bool get isNativeFcmSupported => false;

bool get isNativeFcmAvailable => false;

Future<void> initializeNativeFcm() async {}

Future<NativeFcmResult> syncNativeFcmToken() async {
  return const NativeFcmResult();
}

Future<void> unregisterNativeFcmToken() async {}

String? consumePendingNativeFcmTab() => null;

void listenNativeFcmDeepLinkTab(void Function(String tab) onTab) {}
