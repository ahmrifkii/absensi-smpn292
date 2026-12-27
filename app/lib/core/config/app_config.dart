class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://backend-amber-five-31.vercel.app/api',
  );

  static const String apkDownloadUrl = String.fromEnvironment(
    'APK_DOWNLOAD_URL',
    defaultValue: '',
  );

  static const String appTitle = 'MyAbsensi 292';
  static const String currentVersion = '1.2.2';
}
