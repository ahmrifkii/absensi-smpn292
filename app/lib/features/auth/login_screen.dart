import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';

class _DemoAccountOption {
  final String roleLabel;
  final String subLabel;
  final String username;
  final String altId;

  const _DemoAccountOption({
    required this.roleLabel,
    required this.subLabel,
    required this.username,
    required this.altId,
  });
}

const List<_DemoAccountOption> _demoAccounts = [
  _DemoAccountOption(
    roleLabel: 'Murid • Aditya Pratama',
    subLabel: 'Kelas VII A • Bisa login pakai username atau NIS',
    username: 'aditya.pratama',
    altId: '292001',
  ),
  _DemoAccountOption(
    roleLabel: 'Wali Kelas • Ibu Rina Sari',
    subLabel: 'Kelas VII A • Bisa login pakai username atau NIP',
    username: 'wali_7a',
    altId: '198501012010011001',
  ),
  _DemoAccountOption(
    roleLabel: 'Admin Piket 1 • Siti Rahma',
    subLabel: 'Cakupan Kelas VII A, VII B, VIII A',
    username: 'admin_piket_1',
    altId: '',
  ),
  _DemoAccountOption(
    roleLabel: 'Operator Sekolah',
    subLabel: 'Web & Mobile • Peta GPS, Master Data, Audit Log',
    username: 'operator1',
    altId: '',
  ),
  _DemoAccountOption(
    roleLabel: 'Kepala Sekolah',
    subLabel: 'Monitoring sekolah & lokasi GPS seluruh kelas',
    username: 'kepsek',
    altId: '',
  ),
  _DemoAccountOption(
    roleLabel: 'Wakil Kepala Sekolah',
    subLabel: 'Monitoring sekolah & lokasi GPS seluruh kelas',
    username: 'wakasek',
    altId: '',
  ),
];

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
  String _selectedRoleSubtitle = kIsWeb ? 'portal absensi • web & mobile' : 'aplikasi absensi';

  @override
  void initState() {
    super.initState();
    if (AppConfig.apkDownloadUrl.isNotEmpty) {
      _downloadUrl = AppConfig.apkDownloadUrl;
    }
    _checkAppVersion();
  }

  Future<void> _checkAppVersion() async {
    try {
      final data = await ApiClient.instance.get('/app-version') as Map<String, dynamic>;
      final url = data['downloadUrl']?.toString() ?? '';
      if (url.isNotEmpty && mounted) {
        setState(() => _downloadUrl = url);
      }
    } catch (_) {}
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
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

  void _openDemoPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pilih Akun Stakeholder Demo',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ketuk akun di bawah untuk mengisi ID & kata sandi demo otomatis (mode demo).',
                    style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 14),
                  ..._demoAccounts.map(
                    (acc) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SmpnCard(
                        padding: const EdgeInsets.all(14),
                        color: AppTheme.rowHighlight,
                        borderColor: AppTheme.cardBorder,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              acc.roleLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              acc.subLabel,
                              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ActionChip(
                                  backgroundColor: AppTheme.sageSoft,
                                  side: BorderSide.none,
                                  label: Text(
                                    'Pakai ID: ${acc.username}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.emeraldPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _usernameCtrl.text = acc.username;
                                      _passwordCtrl.text = AppConfig.demoPassword;
                                      _selectedRoleSubtitle = acc.roleLabel.toLowerCase();
                                    });
                                    Navigator.of(ctx).pop();
                                  },
                                ),
                                if (acc.altId.isNotEmpty)
                                  ActionChip(
                                    backgroundColor: Colors.white,
                                    side: const BorderSide(color: AppTheme.cardBorder),
                                    label: Text(
                                      'Pakai NIS/NIP: ${acc.altId}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _usernameCtrl.text = acc.altId;
                                        _passwordCtrl.text = AppConfig.demoPassword;
                                        _selectedRoleSubtitle = acc.roleLabel.toLowerCase();
                                      });
                                      Navigator.of(ctx).pop();
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.pageBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Kartu hero Deep Forest persis seperti Figma 01 Masuk.png
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 22),
                      decoration: BoxDecoration(
                        color: AppTheme.forestDark,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SMP Negeri 292',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _selectedRoleSubtitle,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'Masuk',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Gunakan akun yang diberikan sekolah.',
                      style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Nama pengguna',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _usernameCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Username, NIS, atau NIP',
                      ),
                      textInputAction: TextInputAction.next,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'ID pengguna wajib diisi.' : null,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Kata sandi',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        hintText: 'Masukkan kata sandi',
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            color: AppTheme.textMuted,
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
                          color: AppTheme.roseSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _errorMsg!,
                          style: const TextStyle(color: AppTheme.roseText, fontSize: 13),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    PrimaryActionButton(
                      label: 'Masuk',
                      loading: _loading,
                      onPressed: _submit,
                    ),
                    if (AppConfig.demoMode) ...[
                      const SizedBox(height: 14),
                      Center(
                        child: TextButton(
                          onPressed: _openDemoPicker,
                          child: const Text(
                            'Pilih akun demo multi-role (6 stakeholder)',
                            style: TextStyle(
                              color: AppTheme.emeraldPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (_downloadUrl != null && _downloadUrl!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SecondaryActionButton(
                        label: kIsWeb ? 'Unduh Aplikasi Android (.apk)' : 'Unduh Pembaruan APK',
                        onPressed: () => launchUrl(
                          Uri.parse(_downloadUrl!),
                          mode: LaunchMode.externalApplication,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
