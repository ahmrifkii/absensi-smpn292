import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import '../theme/app_theme.dart';

/// Navbar vertikal kaca cair mengambang untuk Desktop Ruang Operator / Admin
/// (Ref: Dribbble 26361614 — Liquid Glass).
class LiquidDesktopNav extends StatefulWidget {
  final List<String> labels;
  final List<IconData>? icons;
  final int activeIndex;
  final ValueChanged<int> onSelect;

  const LiquidDesktopNav({
    super.key,
    required this.labels,
    this.icons,
    required this.activeIndex,
    required this.onSelect,
  });

  @override
  State<LiquidDesktopNav> createState() => _LiquidDesktopNavState();
}

class _LiquidDesktopNavState extends State<LiquidDesktopNav>
    with SingleTickerProviderStateMixin {
  static const double _itemHeight = 48;
  static const double _itemGap = 6;

  int? _hoveredIndex;
  late final AnimationController _stretchCtrl;

  @override
  void initState() {
    super.initState();
    _stretchCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.desktopNav,
    );
  }

  @override
  void didUpdateWidget(covariant LiquidDesktopNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeIndex != widget.activeIndex) {
      _pulseStretch();
    }
  }

  void _pulseStretch() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _stretchCtrl.forward(from: 0);
  }

  @override
  void dispose() {
    _stretchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = p.isDark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final lensIndex = _hoveredIndex ?? widget.activeIndex;
    final targetTop = lensIndex * (_itemHeight + _itemGap);
    final totalHeight = widget.labels.isEmpty
        ? 0.0
        : widget.labels.length * _itemHeight + (widget.labels.length - 1) * _itemGap;

    return SizedBox(
      height: totalHeight,
      child: Stack(
        children: [
          // Active Liquid Lens (.liquid-nav-pill)
          AnimatedPositioned(
            duration: disableAnimations ? Duration.zero : AppMotion.desktopNav,
            curve: AppMotion.springCurve,
            top: targetTop,
            left: 0,
            right: 0,
            height: _itemHeight,
            child: AnimatedBuilder(
              animation: _stretchCtrl,
              builder: (_, child) {
                final t = _stretchCtrl.value;
                // Mid-flight subtle morph: scaleX 1.06, scaleY 0.96 -> 1.0
                final bell = t == 0 ? 0.0 : (1.0 - (2 * t - 1).abs());
                final sx = 1.0 + 0.06 * bell;
                final sy = 1.0 - 0.04 * bell;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(sx, sy, 1.0),
                  child: child,
                );
              },
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isDark
                        ? [
                            const Color(0xFF60B2FF).withValues(alpha: 0.24),
                            AppBrandColors.crestNavy.withValues(alpha: 0.72),
                          ]
                        : [
                            Colors.white.withValues(alpha: 0.94),
                            const Color(0xFFD6E7FA).withValues(alpha: 0.76),
                          ],
                  ),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF60B2FF).withValues(alpha: 0.44)
                        : AppBrandColors.crestNavy.withValues(alpha: 0.22),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? AppBrandColors.crestNavy.withValues(alpha: 0.50)
                          : AppBrandColors.crestNavy.withValues(alpha: 0.18),
                      blurRadius: isDark ? 22 : 18,
                      spreadRadius: -6,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      top: 0,
                      left: 18,
                      right: 18,
                      height: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              (isDark ? const Color(0xFFE8F0FA) : Colors.white)
                                  .withValues(alpha: isDark ? 0.36 : 0.96),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Menu items
          Column(
            children: List.generate(widget.labels.length, (i) {
              final active = i == widget.activeIndex;
              final hovered = i == _hoveredIndex;
              final hasIcon = widget.icons != null && i < widget.icons!.length;
              final color = active
                  ? (isDark ? const Color(0xFFE8F3FF) : AppBrandColors.crestNavy)
                  : (hovered ? p.onSurface : p.onSurfaceVariant);

              return Padding(
                padding: EdgeInsets.only(bottom: i == widget.labels.length - 1 ? 0 : _itemGap),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onEnter: (_) => setState(() => _hoveredIndex = i),
                  onExit: (_) => setState(() => _hoveredIndex = null),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      _pulseStretch();
                      widget.onSelect(i);
                    },
                    child: SizedBox(
                      height: _itemHeight,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: AppMotion.springCurve,
                        transform: Matrix4.translationValues(hovered ? 2 : 0, 0, 0),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            if (hasIcon) ...[
                              Icon(
                                widget.icons![i],
                                size: 20,
                                color: active ? p.primary : color,
                                fill: active ? 1.0 : 0.0,
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 200),
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 14,
                                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                                  color: color,
                                ),
                                child: Text(
                                  widget.labels[i],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Bottom Tab Navigation kapsul kaca cair mengambang untuk Mobile Web & App
/// (Ref: Dribbble 26298309 — Liquid Glass UI Tab Navigation).
/// Memakai fisika SpringSimulation(mass: 1, stiffness: 280, damping: 22)
/// dengan liquid drag stretch (scaleX hingga 1.12, scaleY hingga 0.92).
class LiquidMobileTabBar extends StatefulWidget {
  final int currentIndex;
  final List<String> labels;
  final List<IconData>? icons;
  final ValueChanged<int> onTap;

  const LiquidMobileTabBar({
    super.key,
    required this.currentIndex,
    required this.labels,
    this.icons,
    required this.onTap,
  });

  @override
  State<LiquidMobileTabBar> createState() => _LiquidMobileTabBarState();
}

class _LiquidMobileTabBarState extends State<LiquidMobileTabBar>
    with SingleTickerProviderStateMixin {
  static const SpringDescription _spring = SpringDescription(
    mass: 1.0,
    stiffness: 280.0,
    damping: 22.0,
  );

  late final AnimationController _bubbleCtrl;

  @override
  void initState() {
    super.initState();
    _bubbleCtrl = AnimationController.unbounded(
      vsync: this,
      value: widget.currentIndex.toDouble(),
    );
  }

  @override
  void didUpdateWidget(covariant LiquidMobileTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex ||
        oldWidget.labels.length != widget.labels.length) {
      final target = widget.currentIndex.toDouble();
      if (MediaQuery.disableAnimationsOf(context)) {
        _bubbleCtrl.value = target;
      } else {
        final simulation = SpringSimulation(_spring, _bubbleCtrl.value, target, 0.0);
        _bubbleCtrl.animateWith(simulation);
      }
    }
  }

  @override
  void dispose() {
    _bubbleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = p.isDark;
    final count = widget.labels.length;
    if (count == 0) return const SizedBox.shrink();

    final hasIcons = widget.icons != null && widget.icons!.length == count;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.full),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? const Color(0xFF040B14).withValues(alpha: 0.78)
                    : AppBrandColors.crestNavy.withValues(alpha: 0.18),
                blurRadius: isDark ? 36 : 32,
                spreadRadius: -8,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0B1B2E).withValues(alpha: 0.78)
                      : Colors.white.withValues(alpha: 0.80),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF60B2FF).withValues(alpha: 0.24)
                        : AppBrandColors.crestNavy.withValues(alpha: 0.14),
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final tabWidth = constraints.maxWidth / count;

                    return Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        // Refractive Active Bubble (.liquid-tab-bubble)
                        AnimatedBuilder(
                          animation: _bubbleCtrl,
                          builder: (_, child) {
                            final maxIdx = (count - 1).toDouble();
                            final pos = _bubbleCtrl.value.clamp(-0.15, maxIdx + 0.15);
                            final velocity = _bubbleCtrl.velocity.abs();
                            final dragFactor = (velocity * 0.028).clamp(0.0, 1.0);
                            final sx = 1.0 + 0.12 * dragFactor;
                            final sy = 1.0 - 0.08 * dragFactor;

                            return Positioned(
                              left: pos * tabWidth,
                              top: 0,
                              bottom: 0,
                              width: tabWidth,
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.diagonal3Values(sx, sy, 1.0),
                                child: child,
                              ),
                            );
                          },
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(AppRadius.full),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: isDark
                                    ? [
                                        const Color(0xFF60B2FF).withValues(alpha: 0.28),
                                        AppBrandColors.crestNavy.withValues(alpha: 0.68),
                                      ]
                                    : [
                                        Colors.white.withValues(alpha: 0.96),
                                        const Color(0xFFD6E7FA).withValues(alpha: 0.72),
                                      ],
                              ),
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFF60B2FF).withValues(alpha: 0.48)
                                    : AppBrandColors.crestNavy.withValues(alpha: 0.24),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: isDark
                                      ? AppBrandColors.crestNavy.withValues(alpha: 0.55)
                                      : AppBrandColors.crestNavy.withValues(alpha: 0.20),
                                  blurRadius: isDark ? 20 : 16,
                                  spreadRadius: -4,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  top: 0.5,
                                  left: 14,
                                  right: 14,
                                  height: 1.5,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.transparent,
                                          (isDark ? const Color(0xFFE8F0FA) : Colors.white)
                                              .withValues(alpha: isDark ? 0.42 : 0.96),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Tab buttons
                        Row(
                          children: List.generate(count, (idx) {
                            final active = idx == widget.currentIndex;
                            final fg = active ? p.primary : p.onSurfaceVariant;

                            return Expanded(
                              child: Semantics(
                                selected: active,
                                button: true,
                                label: widget.labels[idx],
                                child: InkWell(
                                  onTap: () => widget.onTap(idx),
                                  borderRadius: BorderRadius.circular(AppRadius.full),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                    child: AnimatedScale(
                                      duration: MediaQuery.disableAnimationsOf(context)
                                          ? Duration.zero
                                          : const Duration(milliseconds: 220),
                                      curve: AppMotion.springCurve,
                                      scale: active ? 1.05 : 1.0,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          if (hasIcons)
                                            Icon(
                                              widget.icons![idx],
                                              size: 20,
                                              color: fg,
                                              fill: active ? 1.0 : 0.0,
                                            )
                                          else
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: active
                                                    ? p.primary
                                                    : p.onSurfaceVariant.withValues(alpha: 0.45),
                                              ),
                                            ),
                                          const SizedBox(height: 3),
                                          Text(
                                            widget.labels[idx],
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            softWrap: false,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontFamily: AppTheme.fontFamily,
                                              fontSize: 11,
                                              fontWeight:
                                                  active ? FontWeight.w600 : FontWeight.w400,
                                              height: 1.2,
                                              color: fg,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
