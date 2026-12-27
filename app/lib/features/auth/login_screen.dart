import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/security/security_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/liquid_theme_switcher.dart';
import '../../core/widgets/smpn_logo_crest.dart';
import '../../core/widgets/smpn_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _errorMsg;
  String? _downloadUrl;

  @override
  void initState() {
    super.initState();
    if (AppConfig.apkDownloadUrl.isNotEmpty &&
        SecurityUtils.isSafeExternalUrl(AppConfig.apkDownloadUrl) &&
        !SecurityUtils.isPlaceholderDownloadUrl(AppConfig.apkDownloadUrl)) {
      _downloadUrl = AppConfig.apkDownloadUrl;
    }
    _checkAppVersion();
  }

  Future<void> _checkAppVersion() async {
    try {
      final data = await ApiClient.instance.get('/app-version') as Map<String, dynamic>;
      final url = data['downloadUrl']?.toString() ?? '';
      if (url.isNotEmpty &&
          SecurityUtils.isSafeExternalUrl(url) &&
          !SecurityUtils.isPlaceholderDownloadUrl(url) &&
          mounted) {
        setState(() => _downloadUrl = url);
      }
    } catch (_) {}
  }

  Future<void> _openDownloadUrl() async {
    final raw = _downloadUrl;
    if (raw == null ||
        !SecurityUtils.isSafeExternalUrl(raw) ||
        SecurityUtils.isPlaceholderDownloadUrl(raw)) {
      if (mounted) {
        showAppSnackBar(context, 'Tautan unduhan aplikasi belum tersedia.', isError: true);
      }
      return;
    }
    final uri = Uri.tryParse(raw);
    if (uri == null || !await canLaunchUrl(uri)) {
      if (mounted) {
        showAppSnackBar(context, 'Tidak dapat membuka tautan unduhan.', isError: true);
      }
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _submit() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _errorMsg = null;
    });

    try {
      await ref.read(authProvider.notifier).login(
            _usernameCtrl.text,
            _passwordCtrl.text,
          );
    } catch (e) {
      if (mounted) {
        setState(() => _errorMsg = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Widget _buildLoginCard(BuildContext context, AppPalette p) {
    return LiquidGlassBox(
      borderRadius: AppRadius.xl,
      blur: 26,
      padding: const EdgeInsets.all(28),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const LogoCrestBadge.loginHero(),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MyAbsensi 292',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 22,
                          fontWeight: FontWeight.w400,
                          color: p.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Portal Absensi siswa',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12.5,
                          color: p.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Divider(color: p.outlineVariant.withValues(alpha: 0.65)),
            const SizedBox(height: 20),
            Text(
              'Masuk ke akun Anda',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 20,
                fontWeight: FontWeight.w400,
                color: p.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Gunakan username yang diberikan sekolah.',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 13,
                color: p.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Nama pengguna',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: p.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _usernameCtrl,
              decoration: InputDecoration(
                hintText: 'Username',
                prefixIcon: Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: p.onSurfaceVariant,
                ),
              ),
              textInputAction: TextInputAction.next,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Username wajib diisi.' : null,
            ),
            const SizedBox(height: 16),
            Text(
              'Kata sandi',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: p.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _passwordCtrl,
              obscureText: _obscure,
              decoration: InputDecoration(
                hintText: 'Masukkan kata sandi',
                prefixIcon: Icon(
                  Icons.lock_outline_rounded,
                  size: 20,
                  color: p.onSurfaceVariant,
                ),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: p.onSurfaceVariant,
                    size: 20,
                  ),
                ),
              ),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Kata sandi wajib diisi.' : null,
            ),
            if (_errorMsg != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.errorContainer,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: p.error.withValues(alpha: 0.35)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline_rounded, size: 18, color: p.onErrorContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMsg!,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          color: p.onErrorContainer,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            PrimaryActionButton(
              label: 'Masuk',
              icon: Icons.login_rounded,
              loading: _loading,
              onPressed: _submit,
            ),
            if (_downloadUrl != null && _downloadUrl!.isNotEmpty) ...[
              const SizedBox(height: 10),
              SecondaryActionButton(
                label: kIsWeb ? 'Unduh Aplikasi Android (.apk)' : 'Unduh Pembaruan APK',
                icon: Icons.download_rounded,
                onPressed: _openDownloadUrl,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 68, 24, 32),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isDesktop = constraints.maxWidth >= 900;
                    if (!isDesktop) {
                      return ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: _buildLoginCard(context, p),
                      );
                    }

                    return ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1040),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Kolom Hero Kiri (Desktop)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 48),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  LiquidChip(
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: p.isDark
                                                ? AppBrandColors.crestGold
                                                : AppBrandColors.crestNavy,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'SISTEM ABSENSI TERPADU',
                                          style: AppTheme.monoStyle(
                                            context,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: p.onPrimaryContainer,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'SMP Negeri 292\nJakarta Barat',
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 36,
                                      fontWeight: FontWeight.w400,
                                      height: 44 / 36,
                                      letterSpacing: -0.5,
                                      color: p.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 440),
                                    child: Text(
                                      'Presensi harian berbasis geofence GPS, verifikasi foto alternatif, '
                                      'dan pemantauan kelas secara real-time untuk siswa, wali kelas, dan operator.',
                                      style: TextStyle(
                                        fontFamily: AppTheme.fontFamily,
                                        fontSize: 14,
                                        height: 22 / 14,
                                        color: p.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // Kolom Kartu Login Kanan
                          SizedBox(
                            width: 440,
                            child: _buildLoginCard(context, p),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            // Tombol Liquid Glass Theme Switcher di kanan atas (DESIGN.md Bagian 10)
            const Positioned(
              top: 16,
              right: 20,
              child: LiquidThemeSwitcher(),
            ),
          ],
        ),
      ),
    );
  }
}
