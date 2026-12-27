import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

const double kCardBlur = 0;
const double kOverlayBlur = 26;
const double kPillBlur = 28;

/// Latar global dengan ambient radial glow Royal Sapphire & Gold (DESIGN.md Bagian 7).
class LiquidAppWrapper extends StatelessWidget {
  final Widget child;

  const LiquidAppWrapper({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = p.isDark;

    return AnimatedContainer(
      duration: AppMotion.themeTransition,
      curve: Curves.ease,
      color: p.background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Orb 1 — (12%, 14%) Royal Navy glow
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.76, -0.72),
                    radius: isDark ? 0.92 : 0.88,
                    colors: [
                      const Color(0xFF02457D).withValues(alpha: isDark ? 0.45 : 0.09),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Orb 2 — (88%, 82%) Gold (Light) / Sapphire Sky (Dark)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.76, 0.64),
                    radius: isDark ? 0.96 : 0.92,
                    colors: [
                      isDark
                          ? const Color(0xFF60B2FF).withValues(alpha: 0.16)
                          : const Color(0xFFFCC220).withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Orb 3 — (52%, 45%) Cyan (Light) / Sovereign Gold (Dark)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.04, -0.10),
                    radius: 1.0,
                    colors: [
                      isDark
                          ? const Color(0xFFFCC220).withValues(alpha: 0.09)
                          : const Color(0xFF38BDF8).withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Permukaan kaca cair `.liquid-glass` adaptif Light & Dark (DESIGN.md Bagian 7).
class LiquidGlassBox extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? tint;
  final Color? borderColor;
  final double? width;
  final double? height;
  final BoxConstraints? constraints;
  final List<BoxShadow>? boxShadow;

  const LiquidGlassBox({
    super.key,
    required this.child,
    this.borderRadius = AppRadius.lg,
    this.blur = kCardBlur,
    this.padding,
    this.margin,
    this.tint,
    this.borderColor,
    this.width,
    this.height,
    this.constraints,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = p.isDark;
    final radius = BorderRadius.circular(borderRadius);

    final baseTop = tint ??
        (isDark
            ? p.surfaceContainer.withValues(alpha: 0.72)
            : p.surfaceContainerLowest.withValues(alpha: 0.86));
    final baseBottom = tint != null
        ? tint!.withValues(alpha: (tint!.a * 0.78).clamp(0.0, 1.0))
        : (isDark
            ? p.surfaceContainerLow.withValues(alpha: 0.58)
            : p.surfaceContainerLow.withValues(alpha: 0.74));

    final effectiveBorder = borderColor ??
        (isDark
            ? p.outlineVariant.withValues(alpha: 0.72)
            : p.outlineVariant.withValues(alpha: 0.85));

    final shadows = boxShadow ??
        [
          BoxShadow(
            color: isDark
                ? p.surfaceContainerLowest.withValues(alpha: 0.65)
                : AppBrandColors.crestNavy.withValues(alpha: 0.10),
            blurRadius: isDark ? 36 : 28,
            spreadRadius: -10,
            offset: const Offset(0, 14),
          ),
        ];

    final content = Stack(
      children: [
        // Specular top sheen rim
        Positioned(
          top: 0,
          left: borderRadius * 0.6,
          right: borderRadius * 0.6,
          height: 1,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    (isDark ? const Color(0xFFE8F0FA) : Colors.white)
                        .withValues(alpha: isDark ? 0.28 : 0.92),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
        padding != null ? Padding(padding: padding!, child: child) : child,
      ],
    );

    final decoration = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [baseTop, baseBottom],
      ),
      border: Border.all(color: effectiveBorder),
      borderRadius: radius,
    );

    if (blur <= 0) {
      return AnimatedContainer(
        duration: AppMotion.themeTransition,
        curve: Curves.ease,
        margin: margin,
        width: width,
        height: height,
        constraints: constraints,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: shadows,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: DecoratedBox(
            decoration: decoration,
            child: content,
          ),
        ),
      );
    }

    return Container(
      margin: margin,
      width: width,
      height: height,
      constraints: constraints,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadows,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            decoration: decoration,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Chip kaca cair `.liquid-chip` (DESIGN.md Bagian 7).
class LiquidChip extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;

  const LiquidChip({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = p.isDark;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? p.primaryContainer.withValues(alpha: isDark ? 0.65 : 0.78),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
          color: borderColor ?? p.primary.withValues(alpha: isDark ? 0.42 : 0.25),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? p.surfaceContainerLowest.withValues(alpha: 0.42)
                : AppBrandColors.crestNavy.withValues(alpha: 0.08),
            blurRadius: 16,
            spreadRadius: -6,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}
