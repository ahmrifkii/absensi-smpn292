import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import '../theme/theme_provider.dart';

/// Tombol ubah tema Light / Dark Mode Liquid Glass (Ref: Dribbble 26315882).
/// - Track kapsul kaca: `78×42px`, padding `4px`, rounded-full.
/// - Thumb lensa kaca: `32×32px`, meluncur `translateX(0)` (Light) ↔ `translateX(36)` (Dark)
///   dengan kurva spring `380ms Cubic(0.34, 1.56, 0.64, 1)` + press squeeze elastis.
class LiquidThemeSwitcher extends ConsumerStatefulWidget {
  const LiquidThemeSwitcher({super.key});

  @override
  ConsumerState<LiquidThemeSwitcher> createState() => _LiquidThemeSwitcherState();
}

class _LiquidThemeSwitcherState extends ConsumerState<LiquidThemeSwitcher> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    final isDark = mode == ThemeMode.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final switchDuration = disableAnimations ? Duration.zero : AppMotion.themeSwitcher;
    final iconDuration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 300);

    final trackBorder = isDark
        ? const Color(0xFF60B2FF).withValues(alpha: 0.34)
        : AppBrandColors.crestNavy.withValues(alpha: 0.18);

    return Semantics(
      button: true,
      toggled: isDark,
      label: 'Ganti tema terang/gelap',
      child: Tooltip(
        message: isDark ? 'Ubah ke Mode Terang' : 'Ubah ke Mode Gelap',
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: (_) => setState(() => _pressed = false),
          onTap: () => ref.read(themeModeProvider.notifier).toggle(),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: AnimatedContainer(
                duration: AppMotion.themeTransition,
                curve: Curves.ease,
                width: 78,
                height: 42,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(color: trackBorder),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [
                            const Color(0xFF071321).withValues(alpha: 0.86),
                            AppBrandColors.crestNavy.withValues(alpha: 0.62),
                          ]
                        : [
                            Colors.white.withValues(alpha: 0.84),
                            const Color(0xFFD6E7FA).withValues(alpha: 0.72),
                          ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.42)
                          : AppBrandColors.crestNavy.withValues(alpha: 0.10),
                      blurRadius: 8,
                      spreadRadius: -2,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    // Ikon latar belakang (matahari kiri, bulan kanan)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SizedBox(
                          width: 32,
                          height: 32,
                          child: Center(
                            child: AnimatedOpacity(
                              duration: iconDuration,
                              opacity: isDark ? 0.55 : 0.0,
                              child: const Icon(
                                Icons.light_mode_outlined,
                                size: 17,
                                color: Color(0xFFA9BDD4),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 32,
                          height: 32,
                          child: Center(
                            child: AnimatedOpacity(
                              duration: iconDuration,
                              opacity: isDark ? 0.0 : 0.55,
                              child: const Icon(
                                Icons.dark_mode_outlined,
                                size: 17,
                                color: Color(0xFF425469),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    // Thumb lensa kaca cair yang meluncur
                    AnimatedPositioned(
                      duration: switchDuration,
                      curve: AppMotion.springCurve,
                      left: isDark ? 36 : 0,
                      top: 0,
                      bottom: 0,
                      child: AnimatedScale(
                        duration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 140),
                        curve: Curves.easeOut,
                        scale: 1.0,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.diagonal3Values(
                            _pressed ? 1.14 : 1.0,
                            _pressed ? 0.90 : 1.0,
                            1.0,
                          ),
                          child: AnimatedContainer(
                            duration: AppMotion.themeTransition,
                            curve: Curves.ease,
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFF60B2FF).withValues(alpha: 0.68)
                                    : AppBrandColors.crestGold.withValues(alpha: 0.58),
                              ),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: isDark
                                    ? [
                                        const Color(0xFF60B2FF).withValues(alpha: 0.52),
                                        AppBrandColors.crestNavy.withValues(alpha: 0.94),
                                      ]
                                    : [
                                        Colors.white,
                                        const Color(0xFFFEF0C7).withValues(alpha: 0.94),
                                      ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: isDark
                                      ? const Color(0xFF60B2FF).withValues(alpha: 0.44)
                                      : AppBrandColors.crestAmber.withValues(alpha: 0.30),
                                  blurRadius: isDark ? 14 : 12,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Center(
                              child: AnimatedSwitcher(
                                duration: iconDuration,
                                switchInCurve: Curves.easeOut,
                                switchOutCurve: Curves.easeIn,
                                transitionBuilder: (child, anim) {
                                  final rotate = Tween<double>(
                                    begin: -35 * math.pi / 180,
                                    end: 0,
                                  ).animate(anim);
                                  final scale = Tween<double>(begin: 0.75, end: 1.0).animate(anim);
                                  return FadeTransition(
                                    opacity: anim,
                                    child: ScaleTransition(
                                      scale: scale,
                                      child: AnimatedBuilder(
                                        animation: rotate,
                                        builder: (_, w) => Transform.rotate(
                                          angle: rotate.value,
                                          child: w,
                                        ),
                                        child: child,
                                      ),
                                    ),
                                  );
                                },
                                child: isDark
                                    ? const Icon(
                                        Icons.dark_mode_rounded,
                                        key: ValueKey('moon'),
                                        size: 18,
                                        color: AppBrandColors.crestGold,
                                      )
                                    : const Icon(
                                        Icons.light_mode_rounded,
                                        key: ValueKey('sun'),
                                        size: 18,
                                        color: AppBrandColors.crestAmber,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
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
