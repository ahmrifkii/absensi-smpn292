import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Menampilkan snackbar aplikasi dengan warna adaptif Light / Dark sesuai DESIGN.md.
void showAppSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final p = context.palette;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          color: isError ? p.onErrorContainer : p.onSuccessContainer,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: isError ? p.errorContainer : p.successContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: (isError ? p.error : p.success).withValues(alpha: 0.45),
        ),
      ),
    ),
  );
}
