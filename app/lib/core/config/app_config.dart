class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000/api',
  );

  static const String apkDownloadUrl = String.fromEnvironment(
    'APK_DOWNLOAD_URL',
    defaultValue: '',
  );

  static const String appTitle = 'Absensi SMP Negeri 292 Jakarta Barat';
  static const String currentVersion = '1.0.0';
}
