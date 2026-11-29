class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000/api',
  );

  static const String apkDownloadUrl = String.fromEnvironment(
    'APK_DOWNLOAD_URL',
    defaultValue: '',
  );

  /// Hanya untuk demo/uji. Build produksi JANGAN mengaktifkan ini
  /// (default false): flutter build ... --dart-define=DEMO_MODE=true
  static const bool demoMode = bool.fromEnvironment('DEMO_MODE', defaultValue: false);

  /// Kata sandi akun demo, disuplai saat build demo (--dart-define=DEMO_PASSWORD=...). Tidak ditanam di kode.
  static const String demoPassword = String.fromEnvironment('DEMO_PASSWORD', defaultValue: '');

  static const String appTitle = 'Absensi SMP Negeri 292 Jakarta Barat';
  static const String currentVersion = '1.0.0';
}
