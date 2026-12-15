import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';

/// GPU-cached Soft Navy Blue header gradient surface (#E5EDF8 -> #F2F6FC -> #FFFFFF)
/// with a subtle ambient radial accent in the top-right corner and zero blur cost.
class SoftNavyHeaderBackground extends StatelessWidget {
  const SoftNavyHeaderBackground({
    super.key,
    required this.isDark,
    this.showDecorativeAccent = true,
  });

  final bool isDark;
  final bool showDecorativeAccent;

  static List<Color> gradientColors(bool isDark) => isDark
      ? const [
          AppColors.headerGradientTopDark,
          AppColors.headerGradientMidDark,
          AppColors.headerGradientBottomDark,
        ]
      : const [
          AppColors.headerGradientTopLight,
          AppColors.headerGradientMidLight,
          AppColors.headerGradientBottomLight,
        ];

  static Color foregroundColor(bool isDark) =>
      isDark ? AppColors.headerForegroundDark : AppColors.headerForegroundLight;

  static Color subtitleColor(bool isDark) =>
      isDark ? AppColors.headerSubtitleDark : AppColors.headerSubtitleLight;

  static Color borderColor(bool isDark, {bool elevated = false}) {
    final base = isDark
        ? AppColors.headerBorderDark
        : AppColors.headerBorderLight;
    if (elevated) return base;
    return base.withValues(alpha: isDark ? 0.55 : 0.6);
  }

  static SystemUiOverlayStyle overlayStyle(bool isDark) => isDark
      ? SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        )
      : SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        );

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _SoftNavyHeaderPainter(
          isDark: isDark,
          showDecorativeAccent: showDecorativeAccent,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _SoftNavyHeaderPainter extends CustomPainter {
  const _SoftNavyHeaderPainter({
    required this.isDark,
    required this.showDecorativeAccent,
  });

  final bool isDark;
  final bool showDecorativeAccent;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;

    // 1. Primary vertical Soft Navy Blue gradient (#E5EDF8 -> #F2F6FC -> #FFFFFF)
    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: SoftNavyHeaderBackground.gradientColors(isDark),
        stops: const [0.0, 0.52, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    if (!showDecorativeAccent) return;

    // 2. Subtle top-right radial glow kept cleanly inside header height so the
    // bottom edge blends seamlessly without any visible cut line.
    final glowCenter = Offset(size.width * 0.88, size.height * 0.12);
    final glowRadius = (size.height * 0.95).clamp(72.0, 140.0);
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.brandBlue.withValues(alpha: isDark ? 0.16 : 0.10),
          AppColors.brandBlue.withValues(alpha: isDark ? 0.05 : 0.03),
          AppColors.brandBlue.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: glowCenter, radius: glowRadius));
    canvas.drawRect(rect, glowPaint);

    // 3. Soft diagonal ambient arc on top-right fading out before bottom edge
    final arcPath = Path()
      ..moveTo(size.width * 0.54, 0)
      ..quadraticBezierTo(
        size.width * 0.74,
        size.height * 0.58,
        size.width,
        size.height * 0.36,
      )
      ..lineTo(size.width, 0)
      ..close();

    final arcPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          (isDark ? AppColors.brandCyan : AppColors.brandNavy).withValues(
            alpha: isDark ? 0.08 : 0.05,
          ),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawPath(arcPath, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _SoftNavyHeaderPainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.showDecorativeAccent != showDecorativeAccent;
  }
}

/// Hairline divider at the bottom of a Soft Navy header that reacts smoothly to
/// scroll state without triggering full-page rebuilds.
class SoftNavyHeaderBottomBorder extends StatelessWidget
    implements PreferredSizeWidget {
  const SoftNavyHeaderBottomBorder({
    super.key,
    required this.isDark,
    this.isScrolledListenable,
  });

  final bool isDark;
  final ValueListenable<bool>? isScrolledListenable;

  @override
  Size get preferredSize => const Size.fromHeight(1);

  Widget _buildLine(bool isScrolled) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      height: 1,
      decoration: BoxDecoration(
        color: SoftNavyHeaderBackground.borderColor(
          isDark,
          elevated: isScrolled,
        ),
        boxShadow: isScrolled
            ? [
                BoxShadow(
                  color: (isDark ? Colors.black : AppColors.brandNavy)
                      .withValues(alpha: isDark ? 0.28 : 0.07),
                  blurRadius: 6,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listenable = isScrolledListenable;
    if (listenable == null) {
      return _buildLine(false);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: listenable,
      builder: (_, isScrolled, _) => _buildLine(isScrolled),
    );
  }
}

/// Top ambient transition strip that gently blends the white bottom edge of the
/// Soft Navy header into the light/dark page canvas below.
class SoftNavyHeaderAmbientTransition extends StatelessWidget {
  const SoftNavyHeaderAmbientTransition({
    super.key,
    required this.isDark,
    this.height = 64,
  });

  final bool isDark;
  final double height;

  @override
  Widget build(BuildContext context) {
    final edgeColor = isDark
        ? AppColors.headerGradientBottomDark
        : AppColors.headerGradientBottomLight;
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  edgeColor,
                  edgeColor.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable Soft Navy Blue AppBar builder to keep all headers synchronized
/// across staff and customer mobile screens (seamless, no divider line by default).
AppBar buildSoftNavyAppBar({
  Key? key,
  required bool isDark,
  Widget? title,
  Widget? leading,
  List<Widget>? actions,
  bool centerTitle = true,
  bool automaticallyImplyLeading = true,
  double? titleSpacing,
  double? leadingWidth,
  double? toolbarHeight,
  ValueListenable<bool>? isScrolledListenable,
  bool showBottomBorder = false,
}) {
  final foreground = SoftNavyHeaderBackground.foregroundColor(isDark);
  return AppBar(
    key: key,
    primary: true,
    toolbarHeight: toolbarHeight,
    elevation: 0,
    scrolledUnderElevation: 0,
    backgroundColor: Colors.transparent,
    foregroundColor: foreground,
    iconTheme: IconThemeData(color: foreground),
    actionsIconTheme: IconThemeData(color: foreground),
    systemOverlayStyle: SoftNavyHeaderBackground.overlayStyle(isDark),
    surfaceTintColor: Colors.transparent,
    centerTitle: centerTitle,
    titleSpacing: titleSpacing,
    leadingWidth: leadingWidth,
    automaticallyImplyLeading: automaticallyImplyLeading,
    leading: leading,
    title: title,
    actions: actions,
    flexibleSpace: SoftNavyHeaderBackground(isDark: isDark),
    bottom: showBottomBorder
        ? SoftNavyHeaderBottomBorder(
            isDark: isDark,
            isScrolledListenable: isScrolledListenable,
          )
        : null,
  );
}
