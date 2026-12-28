import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'liquid_glass.dart';
import 'liquid_navigation.dart';
import 'liquid_theme_switcher.dart';
import 'smpn_logo_crest.dart';

const List<String> _namaHariId = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

const List<String> _namaBulanId = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

const List<String> _singkatBulanId = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

DateTime? parseIsoDate(String? iso) {
  if (iso == null || iso.length < 10) return null;
  final clean = iso.substring(0, 10);
  final parts = clean.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// Menghasilkan contoh: "Jumat, 25 Desember 2026"
String formatTanggalLengkap(DateTime dt) {
  final hari = _namaHariId[(dt.weekday - 1).clamp(0, 6)];
  final bulan = _namaBulanId[(dt.month - 1).clamp(0, 11)];
  return '$hari, ${dt.day} $bulan ${dt.year}';
}

String formatTanggalLengkapStr(String? iso) {
  final dt = parseIsoDate(iso);
  if (dt == null) return iso ?? '-';
  return formatTanggalLengkap(dt);
}

/// Menghasilkan contoh: "25 Desember 2026"
String formatTanggalBulan(String? iso) {
  final dt = parseIsoDate(iso);
  if (dt == null) return iso ?? '-';
  final bulan = _namaBulanId[(dt.month - 1).clamp(0, 11)];
  return '${dt.day} $bulan ${dt.year}';
}

/// Menghasilkan contoh: "25 Des 2026"
String formatTanggalSingkat(String? iso) {
  final dt = parseIsoDate(iso);
  if (dt == null) return iso ?? '-';
  final bulan = _singkatBulanId[(dt.month - 1).clamp(0, 11)];
  return '${dt.day} $bulan ${dt.year}';
}

/// Menghasilkan contoh: "Desember 2026" dari "2026-12"
String formatBulanTahun(String yyyyMm) {
  final parts = yyyyMm.split('-');
  if (parts.length != 2) return yyyyMm;
  final y = parts[0];
  final m = int.tryParse(parts[1]);
  if (m == null || m < 1 || m > 12) return yyyyMm;
  return '${_namaBulanId[m - 1]} $y';
}

/// Menghasilkan "06:25" dari "06:25:00"
String formatJamMenit(String? hhmmss) {
  if (hhmmss == null || hhmmss.isEmpty) return '-';
  return hhmmss.length >= 5 ? hhmmss.substring(0, 5) : hhmmss;
}

String inisialNama(String nama) {
  final parts = nama.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return 'U';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

String greetingByHour(int hour) {
  if (hour < 11) return 'Selamat pagi';
  if (hour < 15) return 'Selamat siang';
  if (hour < 18) return 'Selamat sore';
  return 'Selamat malam';
}

String namaDepan(String fullName) {
  final clean = fullName.trim();
  if (clean.isEmpty) return 'Pengguna';
  return clean.split(RegExp(r'\s+')).first;
}

/// Badge status adaptif Light & Dark Mode sesuai DESIGN.md Bagian 8.
class StatusPill extends StatelessWidget {
  final String label;
  final Color? bg;
  final Color? fg;
  final Color? borderColor;
  final String? _statusKey;
  final bool _isBrand;
  final bool uppercase;
  final EdgeInsets padding;
  final bool showDot;

  const StatusPill({
    super.key,
    required this.label,
    this.bg,
    this.fg,
    this.borderColor,
    this.uppercase = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    this.showDot = false,
  })  : _statusKey = null,
        _isBrand = false;

  const StatusPill.fromStatus(
    String status, {
    super.key,
    String? labelOverride,
    this.uppercase = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    this.showDot = false,
  })  : _statusKey = status,
        _isBrand = false,
        label = labelOverride ?? '',
        bg = null,
        fg = null,
        borderColor = null;

  const StatusPill.brand(
    this.label, {
    super.key,
    this.uppercase = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    this.showDot = false,
  })  : _statusKey = null,
        _isBrand = true,
        bg = null,
        fg = null,
        borderColor = null;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    Color resolvedBg;
    Color resolvedFg;
    Color resolvedBorder;
    String resolvedLabel = label;

    if (_statusKey != null) {
      final style = AppTheme.statusStyle(context, _statusKey);
      resolvedBg = style.bg;
      resolvedFg = style.fg;
      resolvedBorder = style.border;
      if (resolvedLabel.isEmpty) {
        resolvedLabel = AppTheme.statusLabel(_statusKey);
      }
    } else if (_isBrand) {
      resolvedBg = p.secondaryContainer.withValues(alpha: p.isDark ? 0.78 : 0.90);
      resolvedFg = p.onSecondaryContainer;
      resolvedBorder = p.isDark
          ? AppBrandColors.crestGold.withValues(alpha: 0.42)
          : AppBrandColors.crestAmber.withValues(alpha: 0.32);
    } else {
      resolvedBg = bg ?? p.primaryContainer;
      resolvedFg = fg ?? p.onPrimaryContainer;
      resolvedBorder = borderColor ?? resolvedFg.withValues(alpha: 0.22);
    }

    final displayText = uppercase ? resolvedLabel.toUpperCase() : resolvedLabel;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: resolvedBg,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: resolvedBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: resolvedFg,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              displayText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                color: resolvedFg,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: uppercase ? 0.4 : 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu permukaan `.liquid-glass` Royal Sapphire & Gold.
class SmpnCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;
  final bool glass;

  const SmpnCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.borderColor,
    this.radius = AppRadius.lg,
    this.onTap,
    this.glass = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final Widget container = glass
        ? LiquidGlassBox(
            width: double.infinity,
            borderRadius: radius,
            padding: padding,
            borderColor: borderColor,
            tint: color,
            child: child,
          )
        : Container(
            width: double.infinity,
            padding: padding,
            decoration: BoxDecoration(
              color: color ?? p.surfaceContainerLow,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: borderColor ?? p.outlineVariant),
            ),
            child: child,
          );

    if (onTap == null) return container;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: container,
      ),
    );
  }
}

/// Tombol utama `.liquid-cta` berbentuk pil dengan specular rim dan pendar Royal Sapphire.
class PrimaryActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final double height;
  final bool glow;
  final IconData? icon;
  final double borderRadius;

  const PrimaryActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.height = 50,
    this.glow = true,
    this.icon,
    this.borderRadius = AppRadius.full,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onPressed != null && !loading;
    final showGlow = glow && enabled;

    final child = loading
        ? SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: p.onPrimary,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: p.onPrimary),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: enabled ? p.onPrimary : p.onPrimary.withValues(alpha: 0.72),
                  ),
                ),
              ),
            ],
          );

    return SizedBox(
      width: double.infinity,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: showGlow
              ? [
                  BoxShadow(
                    color: p.isDark
                        ? p.primary.withValues(alpha: 0.36)
                        : AppBrandColors.crestNavy.withValues(alpha: 0.28),
                    blurRadius: 22,
                    spreadRadius: -4,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: FilledButton(
          onPressed: loading ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: p.primary,
            disabledBackgroundColor: p.primary.withValues(alpha: 0.42),
            foregroundColor: p.onPrimary,
            disabledForegroundColor: p.onPrimary.withValues(alpha: 0.72),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius),
              side: BorderSide(
                color: enabled
                    ? Colors.white.withValues(alpha: p.isDark ? 0.38 : 0.28)
                    : Colors.transparent,
              ),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Tombol sekunder kaca buram berbentuk pil.
class SecondaryActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color? textColor;
  final Color? backgroundColor;
  final Color? borderColor;
  final double height;
  final IconData? icon;
  final bool isDestructive;
  final double borderRadius;

  const SecondaryActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.textColor,
    this.backgroundColor,
    this.borderColor,
    this.height = 50,
    this.icon,
    this.isDestructive = false,
    this.borderRadius = AppRadius.full,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = textColor ?? (isDestructive ? p.error : p.primary);
    final bg = backgroundColor ??
        (isDestructive
            ? p.errorContainer.withValues(alpha: p.isDark ? 0.55 : 0.75)
            : p.surfaceContainerHigh.withValues(alpha: p.isDark ? 0.60 : 0.78));
    final bc = borderColor ??
        (isDestructive
            ? p.error.withValues(alpha: 0.42)
            : p.outlineVariant.withValues(alpha: 0.85));

    return SizedBox(
      width: double.infinity,
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          side: BorderSide(color: bc),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Header halaman mobile dengan dukungan Logo Medallion SMPN 292 & Liquid Theme Switcher di kanan atas.
class FigmaPageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;
  final bool showBrandLogo;
  final bool showThemeSwitcher;

  const FigmaPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.onBack,
    this.trailing,
    this.showBrandLogo = false,
    this.showThemeSwitcher = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (onBack != null)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Material(
                color: p.surfaceContainerLow.withValues(alpha: p.isDark ? 0.72 : 0.86),
                shape: CircleBorder(
                  side: BorderSide(color: p.outlineVariant.withValues(alpha: 0.75)),
                ),
                child: InkWell(
                  onTap: onBack,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: p.onSurface,
                    ),
                  ),
                ),
              ),
            )
          else if (showBrandLogo) ...[
            const LogoCrestBadge.mobileHeader(),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: p.onSurface,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    color: p.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (showThemeSwitcher) ...[
            const SizedBox(width: 8),
            const LiquidThemeSwitcher(),
          ],
          if (trailing != null) ...[
            const SizedBox(width: 6),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Membungkus tampilan mobile agar proporsional (414px) saat dibuka di browser desktop.
class MobileFrameWrapper extends StatelessWidget {
  final Widget child;

  const MobileFrameWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (!kIsWeb || width < 600) {
      return child;
    }

    final p = context.palette;
    return Container(
      color: Colors.transparent,
      alignment: Alignment.center,
      child: Container(
        width: 414,
        margin: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: p.background.withValues(alpha: p.isDark ? 0.52 : 0.62),
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(
            color: p.isDark
                ? const Color(0xFF60B2FF).withValues(alpha: 0.24)
                : AppBrandColors.crestNavy.withValues(alpha: 0.16),
          ),
          boxShadow: [
            BoxShadow(
              color: p.isDark
                  ? Colors.black.withValues(alpha: 0.52)
                  : AppBrandColors.crestNavy.withValues(alpha: 0.14),
              blurRadius: 36,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// Bottom Navigation kapsul kaca cair (Ref: Dribbble 26298309 — Liquid Glass UI Tab Navigation).
class FigmaBottomNav extends StatelessWidget {
  final int currentIndex;
  final List<String> labels;
  final List<IconData>? icons;
  final ValueChanged<int> onTap;

  const FigmaBottomNav({
    super.key,
    required this.currentIndex,
    required this.labels,
    this.icons,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidMobileTabBar(
      currentIndex: currentIndex,
      labels: labels,
      icons: icons,
      onTap: onTap,
    );
  }
}

/// Shell Desktop Sidebar + Header kaca sesuai DESIGN.md Bagian 1, 5, dan 6.
/// - Sidebar kiri: Navbar kaca cair mengambang (Dribbble 26361614).
/// - Container atas kanan: Logo Medallion SMPN 292 + Nama Role + Liquid Theme Switcher (Dribbble 26315882).
class DesktopSidebarShell extends StatelessWidget {
  final String roleHeader;
  final String userName;
  final List<String> menuLabels;
  final List<IconData>? menuIcons;
  final int activeIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;
  final VoidCallback? onChangePassword;
  final Widget body;

  const DesktopSidebarShell({
    super.key,
    required this.roleHeader,
    required this.userName,
    required this.menuLabels,
    this.menuIcons,
    required this.activeIndex,
    required this.onSelect,
    required this.onLogout,
    this.onChangePassword,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;
        if (isDesktop) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            body: Row(
              children: [
                // Sidebar kaca cair mengambang
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                  child: SizedBox(
                    width: 260,
                    child: LiquidGlassBox(
                      borderRadius: AppRadius.xl,
                      blur: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Brand Header
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Row(
                              children: [
                                const LogoCrestBadge.desktopHeader(),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'MyAbsensi 292',
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: p.onSurface,
                                          letterSpacing: -0.1,
                                        ),
                                      ),
                                      Text(
                                        'Portal Absensi siswa',
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w400,
                                          color: p.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 28),
                          // Dribbble 26361614 Liquid Glass Desktop Nav
                          LiquidDesktopNav(
                            labels: menuLabels,
                            icons: menuIcons,
                            activeIndex: activeIndex,
                            onSelect: onSelect,
                          ),
                          const Spacer(),
                          Divider(color: p.outlineVariant.withValues(alpha: 0.55)),
                          const SizedBox(height: 8),
                          if (onChangePassword != null) ...[
                            InkWell(
                              onTap: onChangePassword,
                              borderRadius: BorderRadius.circular(AppRadius.full),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Row(
                                  children: [
                                    Icon(Icons.lock_reset_rounded, size: 18, color: p.onSurface),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Ubah kata sandi',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          color: p.onSurface,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          InkWell(
                            onTap: onLogout,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              child: Row(
                                children: [
                                  Icon(Icons.logout_rounded, size: 18, color: p.error),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Keluar',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: AppTheme.fontFamily,
                                        color: p.error,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Area konten utama + Header kaca atas kanan
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 16, 16, 0),
                        child: LiquidGlassBox(
                          borderRadius: AppRadius.lg,
                          blur: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  roleHeader,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: p.onSurface,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Container Atas Kanan: Logo SMPN 292 + Nama Role + Liquid Glass Theme Switcher
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const LogoCrestBadge.desktopHeader(),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        userName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: p.onSurface,
                                        ),
                                      ),
                                      Text(
                                        '$roleHeader · SMPN 292',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 11,
                                          color: p.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 14),
                                  const LiquidThemeSwitcher(),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(child: body),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Fallback layar sempit (< 900px)
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            titleSpacing: 12,
            title: Row(
              children: [
                const LogoCrestBadge.mobileHeader(),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        roleHeader,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: p.onSurface,
                        ),
                      ),
                      Text(
                        userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11,
                          color: p.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              const Center(child: LiquidThemeSwitcher()),
              const SizedBox(width: 2),
              if (onChangePassword != null)
                IconButton(
                  tooltip: 'Ubah kata sandi',
                  onPressed: onChangePassword,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.lock_reset_rounded, color: p.onSurface, size: 20),
                ),
              IconButton(
                tooltip: 'Keluar',
                onPressed: onLogout,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.logout_rounded, color: p.error, size: 20),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: body,
          bottomNavigationBar: menuLabels.length > 1
              ? FigmaBottomNav(
                  currentIndex: activeIndex,
                  labels: menuLabels,
                  icons: menuIcons,
                  onTap: onSelect,
                )
              : null,
        );
      },
    );
  }
}
