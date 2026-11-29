import 'package:flutter/material.dart';

class AppTheme {
  // Palet warna sesuai mockup Figma SMPN 292
  static const Color forestDark = Color(0xFF13382B);
  static const Color forestSidebarActive = Color(0xFF285243);
  static const Color emeraldPrimary = Color(0xFF146C53);
  static const Color pageBg = Color(0xFFF6F9F7);
  static const Color webOuterBg = Color(0xFFEDF2EF);
  static const Color cardBg = Color(0xFFFFFFFF);
  static const Color cardBorder = Color(0xFFE3EAE6);
  static const Color inputBorder = Color(0xFFDCE4E0);
  static const Color sageSoft = Color(0xFFE5F0EA);
  static const Color detailPanelBg = Color(0xFFE8F1EC);
  static const Color oliveSoft = Color(0xFFE8EFE2);
  static const Color mutedSurface = Color(0xFFEBF0ED);
  static const Color rowHighlight = Color(0xFFF3F6F4);
  static const Color amberSoft = Color(0xFFFDF0D5);
  static const Color amberText = Color(0xFF8C5B0A);
  static const Color roseSoft = Color(0xFFFCE6E4);
  static const Color roseText = Color(0xFF9F2D27);
  static const Color infoBlueSoft = Color(0xFFE4F0F8);
  static const Color infoBlueText = Color(0xFF0E5A8A);
  static const Color textPrimary = Color(0xFF13382B);
  static const Color textMuted = Color(0xFF697772);
  static const Color navDotInactive = Color(0xFFC5CFCB);

  static ThemeData light() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: emeraldPrimary,
      primary: emeraldPrimary,
      onPrimary: Colors.white,
      secondary: forestDark,
      onSecondary: Colors.white,
      surface: cardBg,
      onSurface: textPrimary,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: baseScheme,
      scaffoldBackgroundColor: pageBg,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: pageBg,
        foregroundColor: textPrimary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: textMuted, fontSize: 14),
        labelStyle: const TextStyle(color: textPrimary, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: emeraldPrimary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: emeraldPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: cardBg,
          foregroundColor: emeraldPrimary,
          side: const BorderSide(color: cardBorder),
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
        headlineSmall: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
        titleLarge: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
        titleMedium: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(color: textPrimary),
        bodyMedium: TextStyle(color: textPrimary),
        bodySmall: TextStyle(color: textMuted),
      ),
    );
  }

  static Color statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'HADIR':
      case 'APPROVED':
      case 'DISETUJUI':
      case 'DITINDAKLANJUTI':
        return emeraldPrimary;
      case 'TELAT':
      case 'PENDING':
      case 'MENUNGGU':
      case 'BARU':
        return amberText;
      case 'SAKIT':
      case 'IZIN':
        return infoBlueText;
      case 'ALPA':
      case 'REJECTED':
      case 'DITOLAK':
        return roseText;
      case 'BELUM_ABSEN':
        return Colors.white;
      default:
        return textMuted;
    }
  }

  static Color statusBgColor(String status) {
    switch (status.toUpperCase()) {
      case 'HADIR':
      case 'APPROVED':
      case 'DISETUJUI':
      case 'DITINDAKLANJUTI':
        return sageSoft;
      case 'TELAT':
      case 'PENDING':
      case 'MENUNGGU':
      case 'BARU':
        return amberSoft;
      case 'SAKIT':
      case 'IZIN':
        return infoBlueSoft;
      case 'ALPA':
      case 'REJECTED':
      case 'DITOLAK':
        return roseSoft;
      case 'BELUM_ABSEN':
        return forestSidebarActive;
      default:
        return mutedSurface;
    }
  }

  static String statusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'HADIR':
        return 'Hadir';
      case 'TELAT':
        return 'Telat';
      case 'SAKIT':
        return 'Sakit';
      case 'IZIN':
        return 'Izin';
      case 'ALPA':
        return 'Alpa';
      case 'BELUM_ABSEN':
        return 'Belum Absen';
      case 'PENDING':
        return 'Menunggu';
      case 'APPROVED':
        return 'Disetujui';
      case 'REJECTED':
        return 'Ditolak';
      case 'BARU':
        return 'Baru';
      case 'DITINDAKLANJUTI':
        return 'Ditindaklanjuti';
      default:
        return status;
    }
  }
}
