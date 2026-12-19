import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_routes.dart';
import '../theme/app_motion.dart';
import '../theme/app_typography.dart';
import 'login_page.dart';

/// Đường dẫn ảnh và hàm precache cho chuỗi màn hình Onboarding.
class OnboardingAssets {
  const OnboardingAssets._();

  static const String slide1Hero = 'assets/images/onboarding_1_hero.png';
  static const String slide2Hero = 'assets/images/onboarding_2_hero.png';
  static const String slide3Hero = 'assets/images/onboarding_3_hero.png';

  static const List<String> all = [
    slide1Hero,
    slide2Hero,
    slide3Hero,
  ];

  static Future<void> precache(BuildContext context) async {
    await Future.wait(
      all.map(
        (path) => precacheImage(
          AssetImage(path),
          context,
          onError: (_, _) {},
        ),
      ),
    );
  }
}

/// Dữ liệu cho từng trang trong chuỗi Onboarding.
class OnboardingSlideData {
  const OnboardingSlideData({
    required this.heroAsset,
    required this.title,
    required this.description,
    this.primaryButtonLabel = 'Tiếp tục',
    this.secondaryButtonLabel = 'Bỏ qua',
    this.secondaryNavigatesToLogin = false,
    this.semanticHeroLabel,
  });

  final String heroAsset;
  final String title;
  final String description;
  final String primaryButtonLabel;
  final String secondaryButtonLabel;
  final bool secondaryNavigatesToLogin;
  final String? semanticHeroLabel;
}

/// Chuỗi màn hình Onboarding giới thiệu tính năng ứng dụng sau trang Splash.
///
/// Tách 3 lớp độc lập để hiển thị sắc nét trên mọi tỷ lệ màn hình:
/// - **Lớp 1**: Nền `LinearGradient` vẽ trực tiếp bằng code.
/// - **Lớp 2**: Ảnh minh họa 3D isometric PNG trong suốt (`@1x`, `@2x`, `@3x`).
/// - **Lớp 3**: Tiêu đề, mô tả, indicator 3 chấm, nút `Tiếp tục` và `Bỏ qua`.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    this.slides = defaultSlides,
    this.totalStepIndicators = 3,
    this.initialPage = 0,
    this.onComplete,
    this.onSkip,
    this.onLogin,
  });

  static const List<OnboardingSlideData> defaultSlides = [
    OnboardingSlideData(
      heroAsset: OnboardingAssets.slide1Hero,
      title: 'Quản lý thiết bị\ndễ dàng',
      description:
          'Theo dõi thông tin thiết bị, lịch sử sửa chữa và tình trạng bảo hành trên một nền tảng.',
      primaryButtonLabel: 'Tiếp tục',
      secondaryButtonLabel: 'Bỏ qua',
      semanticHeroLabel: 'Minh họa 3D quản lý thiết bị biến tần',
    ),
    OnboardingSlideData(
      heroAsset: OnboardingAssets.slide2Hero,
      title: 'Dịch vụ nhanh chóng,\nminh bạch',
      description:
          'Gửi yêu cầu sửa chữa, nhận báo giá và theo dõi tiến độ xử lý.',
      primaryButtonLabel: 'Tiếp tục',
      secondaryButtonLabel: 'Bỏ qua',
      semanticHeroLabel: 'Minh họa 3D kỹ thuật viên sửa chữa biến tần chuyên nghiệp',
    ),
    OnboardingSlideData(
      heroAsset: OnboardingAssets.slide3Hero,
      title: 'An tâm trong từng thiết bị',
      description:
          'Lưu trữ thông tin bảo hành và tra cứu lịch sử dịch vụ thuận tiện.',
      primaryButtonLabel: 'Bắt đầu ngay',
      secondaryButtonLabel: 'Đăng nhập',
      secondaryNavigatesToLogin: true,
      semanticHeroLabel: 'Minh họa 3D thẻ bảo hành và lịch theo dõi dịch vụ',
    ),
  ];

  final List<OnboardingSlideData> slides;

  /// Tổng số chấm chỉ báo trang (3 trang trong bộ Onboarding).
  final int totalStepIndicators;

  final int initialPage;
  final VoidCallback? onComplete;
  final VoidCallback? onSkip;
  final VoidCallback? onLogin;

  static const Key backgroundLayerKey = ValueKey('onboarding_layer_gradient');
  static Key heroImageKeyFor(int index) => ValueKey('onboarding_hero_image_$index');
  static const Key dotsRowKey = ValueKey('onboarding_dots_row');
  static const Key primaryCtaKey = ValueKey('onboarding_primary_cta');
  static const Key skipButtonKey = ValueKey('onboarding_skip_button');

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final PageController _pageController;
  late int _currentPage;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(0, math.max(0, widget.slides.length - 1));
    _pageController = PageController(initialPage: _currentPage);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      OnboardingAssets.precache(context);
      LoginAssets.precache(context);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _navigateToRoute(String routeName) {
    Navigator.of(context).pushNamedAndRemoveUntil(
      routeName,
      (route) => false,
    );
  }

  void _handleContinue() {
    if (_currentPage < widget.slides.length - 1) {
      final duration = AppMotion.resolveDuration(context, AppMotion.medium);
      if (duration == Duration.zero) {
        _pageController.jumpToPage(_currentPage + 1);
      } else {
        _pageController.nextPage(
          duration: duration,
          curve: AppMotion.easeStandard,
        );
      }
      return;
    }

    if (widget.onComplete != null) {
      widget.onComplete!();
      return;
    }
    _navigateToRoute(AppRoutes.explore);
  }

  void _handleSecondaryAction(OnboardingSlideData activeSlide) {
    if (activeSlide.secondaryNavigatesToLogin) {
      if (widget.onLogin != null) {
        widget.onLogin!();
        return;
      }
      _navigateToRoute(AppRoutes.login);
      return;
    }
    if (widget.onSkip != null) {
      widget.onSkip!();
      return;
    }
    _navigateToRoute(AppRoutes.explore);
  }

  @override
  Widget build(BuildContext context) {
    final activeSlide = widget.slides[_currentPage];
    final dotCount = math.max(widget.totalStepIndicators, widget.slides.length);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: const Color(0xFFF6F9FE),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F9FE),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Lớp 1 – Nền Gradient xanh băng mịn hòa sang trắng sáng ở nửa dưới
            const Positioned.fill(
              key: OnboardingScreen.backgroundLayerKey,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.0, 0.36, 0.56, 1.0],
                    colors: [
                      Color(0xFFE7F0FD),
                      Color(0xFFEDF4FE),
                      Color(0xFFFAFBFD),
                      Color(0xFFF5F8FE),
                    ],
                  ),
                ),
              ),
            ),

            // Lớp 2 & 3 – Nội dung Onboarding responsive
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxWidth = constraints.maxWidth;
                  final maxHeight = constraints.maxHeight;
                  final isCompactHeight = maxHeight < 600;
                  final isVeryShort = maxHeight < 460;
                  final horizontalPad = (maxWidth * 0.068).clamp(20.0, 40.0);

                  final content = Column(
                    children: [
                      // Khu vực slide (Minh họa 3D + Tiêu đề + Mô tả)
                      Expanded(
                        child: PageView.builder(
                          controller: _pageController,
                          physics: widget.slides.length > 1
                              ? const BouncingScrollPhysics()
                              : const NeverScrollableScrollPhysics(),
                          itemCount: widget.slides.length,
                          onPageChanged: (index) {
                            setState(() => _currentPage = index);
                          },
                          itemBuilder: (context, index) {
                            return _OnboardingSlideView(
                              slideIndex: index,
                              slide: widget.slides[index],
                              maxWidth: maxWidth,
                              maxHeight: maxHeight,
                              isCompactHeight: isCompactHeight,
                              isVeryShort: isVeryShort,
                              horizontalPad: horizontalPad,
                            );
                          },
                        ),
                      ),

                      // Thanh chấm chỉ báo 3 bước + Nút Tiếp tục + Bỏ qua
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          isCompactHeight ? 8 : 14,
                          horizontalPad,
                          isCompactHeight ? 16 : (maxHeight * 0.032).clamp(20.0, 36.0),
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _OnboardingDots(
                                key: OnboardingScreen.dotsRowKey,
                                count: dotCount,
                                activeIndex: _currentPage,
                              ),
                              SizedBox(height: isCompactHeight ? 18 : 26),
                              _PrimaryPillButton(
                                key: OnboardingScreen.primaryCtaKey,
                                label: activeSlide.primaryButtonLabel,
                                height: isCompactHeight ? 48 : 54,
                                onPressed: _handleContinue,
                              ),
                              SizedBox(height: isCompactHeight ? 6 : 10),
                              TextButton(
                                key: OnboardingScreen.skipButtonKey,
                                onPressed: () =>
                                    _handleSecondaryAction(activeSlide),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF1E70E6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 10,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                child: Text(
                                  activeSlide.secondaryButtonLabel,
                                  style: AppTypography.primary(
                                    fontSize: isCompactHeight ? 14 : 15,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1E70E6),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );

                  if (isVeryShort) {
                    return SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: SizedBox(
                        height: math.max(maxHeight, 480),
                        child: content,
                      ),
                    );
                  }

                  return content;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingSlideView extends StatelessWidget {
  const _OnboardingSlideView({
    required this.slideIndex,
    required this.slide,
    required this.maxWidth,
    required this.maxHeight,
    required this.isCompactHeight,
    required this.isVeryShort,
    required this.horizontalPad,
  });

  final int slideIndex;
  final OnboardingSlideData slide;
  final double maxWidth;
  final double maxHeight;
  final bool isCompactHeight;
  final bool isVeryShort;
  final double horizontalPad;

  @override
  Widget build(BuildContext context) {
    final titleFontSize = isCompactHeight
        ? (maxWidth * 0.062).clamp(21.0, 26.0)
        : (maxWidth * 0.072).clamp(25.0, 31.0);
    final descFontSize = isCompactHeight
        ? (maxWidth * 0.034).clamp(12.5, 14.0)
        : (maxWidth * 0.037).clamp(13.5, 15.5);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPad),
      child: Column(
        children: [
          SizedBox(height: isCompactHeight ? 8 : (maxHeight * 0.03).clamp(14.0, 32.0)),

          // Lớp 2 – Hình minh họa 3D isometric PNG trong suốt
          Expanded(
            flex: isCompactHeight ? 5 : 6,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.min(maxWidth, 460),
                  maxHeight: math.max(150.0, maxHeight * 0.46),
                ),
                child: Image.asset(
                  slide.heroAsset,
                  key: OnboardingScreen.heroImageKeyFor(slideIndex),
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  semanticLabel: slide.semanticHeroLabel,
                ),
              ),
            ),
          ),

          SizedBox(height: isCompactHeight ? 10 : 18),

          // Lớp 3 – Tiêu đề & mô tả bằng Widget Flutter sắc nét
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  slide.title,
                  textAlign: TextAlign.center,
                  style: AppTypography.primary(
                    fontSize: titleFontSize,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF132668),
                    height: 1.22,
                    letterSpacing: -0.4,
                  ),
                ),
                SizedBox(height: isCompactHeight ? 8 : 12),
                Text(
                  slide.description,
                  textAlign: TextAlign.center,
                  style: AppTypography.primary(
                    fontSize: descFontSize,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF4B5B85),
                    height: 1.48,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: isVeryShort ? 4 : 10),
        ],
      ),
    );
  }
}

class _OnboardingDots extends StatelessWidget {
  const _OnboardingDots({
    super.key,
    required this.count,
    required this.activeIndex,
  });

  final int count;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.resolveDuration(context, AppMotion.fast);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (index) {
        final isActive = index == activeIndex;
        return AnimatedContainer(
          duration: duration,
          curve: AppMotion.easeStandard,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive
                ? const Color(0xFF1E70E6)
                : const Color(0xFFB7CBEF),
          ),
        );
      }),
    );
  }
}

class _PrimaryPillButton extends StatelessWidget {
  const _PrimaryPillButton({
    super.key,
    required this.label,
    required this.height,
    required this.onPressed,
  });

  final String label;
  final double height;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFF2174EB),
            Color(0xFF1762D9),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1966DE).withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(height / 2),
          child: Center(
            child: Text(
              label,
              style: AppTypography.primary(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
