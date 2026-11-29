import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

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

/// Menghasilkan contoh: "Selasa, 17 November 2026"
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

/// Menghasilkan contoh: "17 November 2026"
String formatTanggalBulan(String? iso) {
  final dt = parseIsoDate(iso);
  if (dt == null) return iso ?? '-';
  final bulan = _namaBulanId[(dt.month - 1).clamp(0, 11)];
  return '${dt.day} $bulan ${dt.year}';
}

/// Menghasilkan contoh: "17 Nov 2026"
String formatTanggalSingkat(String? iso) {
  final dt = parseIsoDate(iso);
  if (dt == null) return iso ?? '-';
  final bulan = _singkatBulanId[(dt.month - 1).clamp(0, 11)];
  return '${dt.day} $bulan ${dt.year}';
}

/// Menghasilkan contoh: "November 2026" dari "2026-11"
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

class StatusPill extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;
  final bool uppercase;
  final EdgeInsets padding;

  const StatusPill({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
    this.uppercase = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
  });

  factory StatusPill.fromStatus(String status, {bool uppercase = false}) {
    return StatusPill(
      label: uppercase ? AppTheme.statusLabel(status).toUpperCase() : AppTheme.statusLabel(status),
      bg: AppTheme.statusBgColor(status),
      fg: AppTheme.statusColor(status),
      uppercase: uppercase,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        uppercase ? label.toUpperCase() : label,
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: uppercase ? 0.4 : 0,
        ),
      ),
    );
  }
}

class SmpnCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color borderColor;
  final double radius;
  final VoidCallback? onTap;

  const SmpnCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color = AppTheme.cardBg,
    this.borderColor = AppTheme.cardBorder,
    this.radius = 16,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final container = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
      ),
      child: child,
    );

    if (onTap == null) return container;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: container,
    );
  }
}

class PrimaryActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final double height;

  const PrimaryActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.emeraldPrimary,
          disabledBackgroundColor: AppTheme.emeraldPrimary.withValues(alpha: 0.45),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: loading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
              )
            : Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class SecondaryActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color? textColor;
  final double height;

  const SecondaryActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.textColor,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppTheme.cardBg,
          foregroundColor: textColor ?? AppTheme.emeraldPrimary,
          side: const BorderSide(color: AppTheme.cardBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class FigmaPageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  const FigmaPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.onBack,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onBack != null)
            Padding(
              padding: const EdgeInsets.only(right: 10, top: 2),
              child: InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(10),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.arrow_back_rounded, size: 22, color: AppTheme.textPrimary),
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Membungkus tampilan mobile agar tetap proporsional (maks 440px) saat dibuka di browser desktop.
class MobileFrameWrapper extends StatelessWidget {
  final Widget child;

  const MobileFrameWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (!kIsWeb || width < 600) {
      return child;
    }

    return Container(
      color: AppTheme.webOuterBg,
      alignment: Alignment.center,
      child: Container(
        width: 430,
        margin: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppTheme.pageBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppTheme.cardBorder),
          boxShadow: [
            BoxShadow(
              color: AppTheme.forestDark.withValues(alpha: 0.08),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// Bottom Navigation persis seperti mockup Figma (dot kecil + label)
class FigmaBottomNav extends StatelessWidget {
  final int currentIndex;
  final List<String> labels;
  final ValueChanged<int> onTap;

  const FigmaBottomNav({
    super.key,
    required this.currentIndex,
    required this.labels,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.cardBorder)),
      ),
      padding: const EdgeInsets.only(top: 10, bottom: 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: List.generate(labels.length, (idx) {
            final active = idx == currentIndex;
            return Expanded(
              child: InkWell(
                onTap: () => onTap(idx),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active ? AppTheme.emeraldPrimary : AppTheme.navDotInactive,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      labels[idx],
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? AppTheme.emeraldPrimary : AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// Shell Desktop Sidebar + Header putih sesuai Operator_Desktop_web.zip
class DesktopSidebarShell extends StatelessWidget {
  final String roleHeader;
  final String userName;
  final List<String> menuLabels;
  final int activeIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;
  final Widget body;

  const DesktopSidebarShell({
    super.key,
    required this.roleHeader,
    required this.userName,
    required this.menuLabels,
    required this.activeIndex,
    required this.onSelect,
    required this.onLogout,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;
        if (isDesktop) {
          return Scaffold(
            backgroundColor: AppTheme.pageBg,
            body: Row(
              children: [
                Container(
                  width: 240,
                  color: AppTheme.forestDark,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'SMP NEGERI 292',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 36),
                      ...List.generate(menuLabels.length, (i) {
                        final active = i == activeIndex;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            onTap: () => onSelect(i),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              decoration: BoxDecoration(
                                color: active ? AppTheme.forestSidebarActive : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                menuLabels[i],
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: active ? 1 : 0.78),
                                  fontSize: 14,
                                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      const Spacer(),
                      InkWell(
                        onTap: onLogout,
                        borderRadius: BorderRadius.circular(10),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Text(
                            'Keluar',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 64,
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(bottom: BorderSide(color: AppTheme.cardBorder)),
                        ),
                        child: Row(
                          children: [
                            Text(
                              roleHeader,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppTheme.sageSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                userName,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.emeraldPrimary,
                                ),
                              ),
                            ),
                          ],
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

        return Scaffold(
          backgroundColor: AppTheme.pageBg,
          appBar: AppBar(
            backgroundColor: Colors.white,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(roleHeader, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text(userName, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: onLogout,
                child: const Text('Keluar', style: TextStyle(color: AppTheme.emeraldPrimary)),
              ),
            ],
          ),
          body: body,
          bottomNavigationBar: menuLabels.length > 1
              ? FigmaBottomNav(
                  currentIndex: activeIndex,
                  labels: menuLabels,
                  onTap: onSelect,
                )
              : null,
        );
      },
    );
  }
}
