import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/security/security_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_snackbar.dart';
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

/// Membuka panel responsif **Ubah Kata Sandi** mandiri (bottom sheet di mobile, dialog di desktop).
Future<bool> showChangePasswordDialog(
  BuildContext context, {
  Future<void> Function(String oldPass, String newPass)? onSubmit,
}) async {
  final p = context.palette;
  final isMobile = MediaQuery.sizeOf(context).width < 700;
  bool? result;

  if (isMobile) {
    result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surfaceContainerHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: ChangePasswordDialog(onSubmit: onSubmit),
          ),
        ),
      ),
    );
  } else {
    result = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: p.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
            child: ChangePasswordDialog(onSubmit: onSubmit),
          ),
        ),
      ),
    );
  }

  if (result == true && context.mounted) {
    showAppSnackBar(context, 'Kata sandi berhasil diperbarui.');
  }
  return result == true;
}

/// Form ubah kata sandi mandiri yang dipakai oleh seluruh role dari menu profil / sidebar.
class ChangePasswordDialog extends ConsumerStatefulWidget {
  final Future<void> Function(String oldPass, String newPass)? onSubmit;

  const ChangePasswordDialog({super.key, this.onSubmit});

  @override
  ConsumerState<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<ChangePasswordDialog> {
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
      setState(() => _error = 'Kata sandi lama wajib diisi.');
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
      final handler = widget.onSubmit ??
          (String o, String n) => ref.read(authProvider.notifier).changePassword(o, n);
      await handler(oldPass, newPass);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.lock_reset_rounded, color: p.primary, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Ubah kata sandi',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: p.onSurface,
                ),
              ),
            ),
            IconButton(
              onPressed: _loading ? null : () => Navigator.of(context).pop(false),
              icon: const Icon(Icons.close_rounded, size: 20),
              tooltip: 'Tutup',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Minimal 8 karakter, memuat huruf dan angka, serta berbeda dari sandi lama. '
          'Sesi di perangkat lain otomatis keluar.',
          style: TextStyle(
            fontSize: 12.5,
            color: p.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _oldCtrl,
          obscureText: _obscure,
          enabled: !_loading,
          onChanged: (_) => setState(() => _error = null),
          decoration: InputDecoration(
            labelText: 'Kata sandi lama',
            prefixIcon: Icon(Icons.lock_clock_outlined, color: p.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _newCtrl,
          obscureText: _obscure,
          enabled: !_loading,
          onChanged: (_) => setState(() => _error = null),
          decoration: InputDecoration(
            labelText: 'Kata sandi baru',
            prefixIcon: Icon(Icons.lock_outline_rounded, color: p.onSurfaceVariant),
            suffixIcon: IconButton(
              tooltip: _obscure ? 'Tampilkan' : 'Sembunyikan',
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
          enabled: !_loading,
          onChanged: (_) => setState(() => _error = null),
          decoration: InputDecoration(
            labelText: 'Ulangi kata sandi baru',
            prefixIcon: Icon(Icons.lock_reset_rounded, color: p.onSurfaceVariant),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.errorContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Text(
              _error!,
              style: TextStyle(color: p.onErrorContainer, fontSize: 12.5),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _loading ? null : () => Navigator.of(context).pop(false),
                child: const Text('Batal'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan sandi'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
