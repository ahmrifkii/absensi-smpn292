import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/security/security_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/smpn_widgets.dart';

/// Layar wajib saat akun masih memakai kata sandi sementara (akun baru / hasil reset Operator).
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _oldCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final oldPass = _oldCtrl.text;
    final newPass = _newCtrl.text;
    final confirmPass = _confirmCtrl.text;

    if (oldPass.isEmpty) {
      setState(() => _error = 'Kata sandi sementara / lama wajib diisi.');
      return;
    }
    final strengthErr = SecurityUtils.validatePasswordStrength(
      newPass,
      oldPassword: oldPass,
    );
    if (strengthErr != null) {
      setState(() => _error = strengthErr);
      return;
    }
    if (newPass != confirmPass) {
      setState(() => _error = 'Konfirmasi kata sandi baru tidak sama.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).changePassword(oldPass, newPass);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            FigmaPageHeader(
              title: 'Ganti kata sandi',
              subtitle: 'Keamanan akun SMP Negeri 292',
              showBrandLogo: true,
              trailing: TextButton(
                onPressed: _loading ? null : () => ref.read(authProvider.notifier).logout(),
                child: Text(
                  'Keluar',
                  style: TextStyle(color: p.error, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: LiquidGlassBox(
                      borderRadius: AppRadius.xl,
                      blur: 24,
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: p.warningContainer,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(color: p.warning.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  size: 20,
                                  color: p.onWarningContainer,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Demi keamanan, ganti kata sandi sementara Anda dengan kata sandi baru '
                                    '(minimal 8 karakter, memuat huruf dan angka).',
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 13,
                                      color: p.onWarningContainer,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          TextField(
                            controller: _oldCtrl,
                            obscureText: _obscure,
                            decoration: InputDecoration(
                              labelText: 'Kata sandi sementara / lama',
                              prefixIcon: Icon(Icons.lock_clock_outlined, color: p.onSurfaceVariant),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _newCtrl,
                            obscureText: _obscure,
                            decoration: InputDecoration(
                              labelText: 'Kata sandi baru',
                              prefixIcon: Icon(Icons.lock_outline_rounded, color: p.onSurfaceVariant),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                  color: p.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _confirmCtrl,
                            obscureText: _obscure,
                            decoration: InputDecoration(
                              labelText: 'Ulangi kata sandi baru',
                              prefixIcon: Icon(Icons.lock_reset_rounded, color: p.onSurfaceVariant),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: p.errorContainer,
                                borderRadius: BorderRadius.circular(AppRadius.md),
                              ),
                              child: Text(
                                _error!,
                                style: TextStyle(color: p.onErrorContainer, fontSize: 13),
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          PrimaryActionButton(
                            label: 'Simpan kata sandi',
                            icon: Icons.check_circle_outline_rounded,
                            loading: _loading,
                            onPressed: _submit,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
