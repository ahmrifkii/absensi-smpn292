import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Ilustrasi vektor perisai resmi SMP Negeri 292 Jakarta (transparan, tanpa latar krem).
/// Berisi perisai biru tua (#02457D), bingkai oranye (#F3831C), aksen emas (#FCC220),
/// bintang emas, burung hantu bergaya, buku terbuka, dan dua pena akademik.
class Smpn292CrestArtwork extends StatelessWidget {
  static const String defaultAssetPath = 'assets/images/logo_smpn292.png';

  final double size;
  final String? assetPath;

  const Smpn292CrestArtwork({
    super.key,
    required this.size,
    this.assetPath = defaultAssetPath,
  }) : assert(size >= 28, 'Tinggi perisai SMPN 292 tidak boleh < 28px (DESIGN.md Bagian 2).');

  @override
  Widget build(BuildContext context) {
    final resolvedPath = assetPath ?? defaultAssetPath;
    if (resolvedPath.isNotEmpty) {
      return Image.asset(
        resolvedPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => CustomPaint(
          size: Size.square(size),
          painter: _Smpn292CrestPainter(),
        ),
      );
    }
    return CustomPaint(
      size: Size.square(size),
      painter: _Smpn292CrestPainter(),
    );
  }
}

class _Smpn292CrestPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final h = size.height;
    final cx = s * 0.5;

    // 1. Bentuk perisai luar (bingkai Academic Amber #F3831C)
    final outerShield = Path()
      ..moveTo(cx, h * 0.04)
      ..quadraticBezierTo(s * 0.72, h * 0.09, s * 0.88, h * 0.14)
      ..lineTo(s * 0.86, h * 0.50)
      ..cubicTo(s * 0.84, h * 0.76, s * 0.68, h * 0.88, cx, h * 0.96)
      ..cubicTo(s * 0.32, h * 0.88, s * 0.16, h * 0.76, s * 0.14, h * 0.50)
      ..lineTo(s * 0.12, h * 0.14)
      ..quadraticBezierTo(s * 0.28, h * 0.09, cx, h * 0.04)
      ..close();

    canvas.drawPath(
      outerShield,
      Paint()
        ..color = AppBrandColors.crestAmber
        ..style = PaintingStyle.fill,
    );

    // 2. Kontur tengah emas tipis (#FCC220)
    final midShield = Path()
      ..moveTo(cx, h * 0.085)
      ..quadraticBezierTo(s * 0.70, h * 0.13, s * 0.835, h * 0.175)
      ..lineTo(s * 0.818, h * 0.495)
      ..cubicTo(s * 0.80, h * 0.73, s * 0.655, h * 0.84, cx, h * 0.915)
      ..cubicTo(s * 0.345, h * 0.84, s * 0.20, h * 0.73, s * 0.182, h * 0.495)
      ..lineTo(s * 0.165, h * 0.175)
      ..quadraticBezierTo(s * 0.30, h * 0.13, cx, h * 0.085)
      ..close();

    canvas.drawPath(
      midShield,
      Paint()
        ..color = AppBrandColors.crestGold
        ..style = PaintingStyle.fill,
    );

    // 3. Isi perisai Royal Navy (#02457D) dengan sedikit kedalaman vertikal
    final innerShield = Path()
      ..moveTo(cx, h * 0.115)
      ..quadraticBezierTo(s * 0.69, h * 0.155, s * 0.805, h * 0.195)
      ..lineTo(s * 0.79, h * 0.492)
      ..cubicTo(s * 0.774, h * 0.71, s * 0.635, h * 0.815, cx, h * 0.885)
      ..cubicTo(s * 0.365, h * 0.815, s * 0.226, h * 0.71, s * 0.21, h * 0.492)
      ..lineTo(s * 0.195, h * 0.195)
      ..quadraticBezierTo(s * 0.31, h * 0.155, cx, h * 0.115)
      ..close();

    canvas.drawPath(
      innerShield,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF06569B),
            AppBrandColors.crestNavy,
            Color(0xFF01315B),
          ],
        ).createShader(Rect.fromLTWH(0, 0, s, h)),
    );

    // 4. Bintang emas lima sudut di atas
    _drawStar(
      canvas,
      Offset(cx, h * 0.255),
      s * 0.085,
      s * 0.036,
      Paint()..color = AppBrandColors.crestGold,
    );

    // 5. Dua pena akademik menyilang di belakang buku
    final penPaint = Paint()
      ..color = AppBrandColors.crestGold
      ..strokeWidth = s * 0.032
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(s * 0.29, h * 0.67), Offset(s * 0.70, h * 0.44), penPaint);
    canvas.drawLine(Offset(s * 0.71, h * 0.67), Offset(s * 0.30, h * 0.44), penPaint);

    final nibPaint = Paint()..color = AppBrandColors.crestAmber;
    canvas.drawCircle(Offset(s * 0.285, h * 0.675), s * 0.02, nibPaint);
    canvas.drawCircle(Offset(s * 0.715, h * 0.675), s * 0.02, nibPaint);

    // 6. Siluet burung hantu emas bergaya (lambang kebijaksanaan)
    final owlBody = Path()
      ..moveTo(cx, h * 0.365)
      ..cubicTo(s * 0.59, h * 0.365, s * 0.635, h * 0.445, s * 0.60, h * 0.56)
      ..quadraticBezierTo(cx, h * 0.605, s * 0.40, h * 0.56)
      ..cubicTo(s * 0.365, h * 0.445, s * 0.41, h * 0.365, cx, h * 0.365)
      ..close();

    canvas.drawPath(owlBody, Paint()..color = AppBrandColors.crestGold);

    // Telinga / jambul burung hantu
    final leftTuft = Path()
      ..moveTo(s * 0.415, h * 0.395)
      ..lineTo(s * 0.395, h * 0.345)
      ..lineTo(s * 0.46, h * 0.375)
      ..close();
    final rightTuft = Path()
      ..moveTo(s * 0.585, h * 0.395)
      ..lineTo(s * 0.605, h * 0.345)
      ..lineTo(s * 0.54, h * 0.375)
      ..close();
    final tuftPaint = Paint()..color = AppBrandColors.crestGold;
    canvas.drawPath(leftTuft, tuftPaint);
    canvas.drawPath(rightTuft, tuftPaint);

    // Mata & paruh burung hantu
    final eyeBg = Paint()..color = AppBrandColors.crestNavy;
    canvas.drawCircle(Offset(cx - s * 0.055, h * 0.445), s * 0.033, eyeBg);
    canvas.drawCircle(Offset(cx + s * 0.055, h * 0.445), s * 0.033, eyeBg);
    final eyePupil = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(cx - s * 0.055, h * 0.445), s * 0.015, eyePupil);
    canvas.drawCircle(Offset(cx + s * 0.055, h * 0.445), s * 0.015, eyePupil);

    final beak = Path()
      ..moveTo(cx - s * 0.022, h * 0.478)
      ..lineTo(cx + s * 0.022, h * 0.478)
      ..lineTo(cx, h * 0.515)
      ..close();
    canvas.drawPath(beak, Paint()..color = AppBrandColors.crestAmber);

    // Sayap tipis dalam
    final wingPaint = Paint()
      ..color = AppBrandColors.crestNavy.withValues(alpha: 0.32)
      ..strokeWidth = s * 0.018
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx, h * 0.525), width: s * 0.14, height: h * 0.09),
      0.2,
      math.pi - 0.4,
      false,
      wingPaint,
    );

    // 7. Buku terbuka (putih / gading bersih)
    final leftPage = Path()
      ..moveTo(cx, h * 0.615)
      ..quadraticBezierTo(s * 0.40, h * 0.568, s * 0.285, h * 0.595)
      ..lineTo(s * 0.285, h * 0.695)
      ..quadraticBezierTo(s * 0.40, h * 0.668, cx, h * 0.715)
      ..close();

    final rightPage = Path()
      ..moveTo(cx, h * 0.615)
      ..quadraticBezierTo(s * 0.60, h * 0.568, s * 0.715, h * 0.595)
      ..lineTo(s * 0.715, h * 0.695)
      ..quadraticBezierTo(s * 0.60, h * 0.668, cx, h * 0.715)
      ..close();

    final pagePaint = Paint()..color = Colors.white;
    canvas.drawPath(leftPage, pagePaint);
    canvas.drawPath(rightPage, pagePaint);

    final spinePaint = Paint()
      ..color = AppBrandColors.crestAmber
      ..strokeWidth = s * 0.020
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(leftPage, spinePaint);
    canvas.drawPath(rightPage, spinePaint);

    // Pita "292" kecil di dasar perisai sebagai identitas numerik resmi
    final textPainter = TextPainter(
      text: TextSpan(
        text: '292',
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: s * 0.115,
          fontWeight: FontWeight.w700,
          color: AppBrandColors.crestGold,
          letterSpacing: 0.3,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(cx - textPainter.width / 2, h * 0.725),
    );
  }

  void _drawStar(Canvas canvas, Offset center, double outerR, double innerR, Paint paint) {
    final path = Path();
    const points = 5;
    for (int i = 0; i < points * 2; i++) {
      final r = i.isEven ? outerR : innerR;
      final angle = -math.pi / 2 + (i * math.pi / points);
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Wadah logo resmi SMPN 292 tanpa pinggiran/kotak putih agar menyatu mulus dengan desain.
/// - Light Mode: perisai transparan penuh dengan bayangan biru navy sangat lembut.
/// - Dark Mode: perisai transparan penuh dengan ambient glow biru es lembut agar tepi perisai tetap kontras & jelas.
class LogoCrestBadge extends StatelessWidget {
  final double containerSize;
  final double crestSize;
  final double borderRadius;
  final String? assetPath;

  const LogoCrestBadge({
    super.key,
    required this.containerSize,
    required this.crestSize,
    required this.borderRadius,
    this.assetPath,
  }) : assert(crestSize >= 28, 'Tinggi perisai tidak boleh < 28px.');

  /// Skala Login Hero Desktop (`80×80px`, logo `64×64px`, `rounded-2xl`).
  const LogoCrestBadge.loginHero({super.key, this.assetPath})
      : containerSize = 80,
        crestSize = 64,
        borderRadius = 20;

  /// Skala Header Atas Kanan / Sidebar Desktop (`44×44px`, logo `34×34px`, `rounded-xl`).
  const LogoCrestBadge.desktopHeader({super.key, this.assetPath})
      : containerSize = 44,
        crestSize = 34,
        borderRadius = 14;

  /// Skala Header Mobile Web & App (`40×40px`, logo `30×30px`, `rounded-xl`).
  const LogoCrestBadge.mobileHeader({super.key, this.assetPath})
      : containerSize = 40,
        crestSize = 30,
        borderRadius = 12;

  @override
  Widget build(BuildContext context) {
    final isDark = context.palette.isDark;

    return SizedBox(
      width: containerSize,
      height: containerSize,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: AppMotion.themeTransition,
            curve: Curves.ease,
            width: containerSize * 1.18,
            height: containerSize * 1.18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: isDark
                    ? [
                        const Color(0xFF8CC8FF).withValues(alpha: 0.36),
                        const Color(0xFF60B2FF).withValues(alpha: 0.14),
                        Colors.transparent,
                      ]
                    : [
                        AppBrandColors.crestNavy.withValues(alpha: 0.12),
                        Colors.transparent,
                      ],
                stops: isDark ? const [0.0, 0.58, 1.0] : const [0.0, 0.72],
              ),
            ),
          ),
          Smpn292CrestArtwork(
            size: containerSize,
            assetPath: assetPath ?? Smpn292CrestArtwork.defaultAssetPath,
          ),
        ],
      ),
    );
  }
}
