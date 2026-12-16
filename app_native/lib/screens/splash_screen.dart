import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app/app_routes.dart';
import '../theme/app_motion.dart';
import '../theme/app_typography.dart';
import '../utils/auth_provider.dart';
import '../utils/backend_data_provider.dart';
import 'onboarding_screen.dart';

/// Quản lý đường dẫn và precache ảnh của màn hình Splash.
///
/// Tách riêng họa tiết trang trí thành PNG trong suốt (@1x, @2x, @3x) và
/// precache sẵn trước khi dựng khung hình đầu tiên để tránh nháy trắng hoặc
/// hiện trễ họa tiết đáy 1–2 frame.
class SplashAssets {
  const SplashAssets._();

  static const String logo = 'assets/images/app_logo.png';
  static const String topDecor = 'assets/images/splash_top_decor.png';
  static const String bottomDecor = 'assets/images/splash_bottom_decor.png';

  static const List<String> all = [
    logo,
    topDecor,
    bottomDecor,
  ];

  /// Giải mã và nạp sẵn toàn bộ ảnh Splash vào `PaintingBinding.instance.imageCache`
  /// ngay trong `main()` trước khi gọi `runApp(...)`.
  ///
  /// Sử dụng `devicePixelRatio` thực tế của thiết bị để nạp đúng biến thể
  /// `@1x` / `@2x` / `@3x` trùng khớp khóa cache với `Image.asset`.
  static Future<void> precacheInMain({
    Duration timeout = const Duration(milliseconds: 1500),
  }) async {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    final devicePixelRatio = views.isNotEmpty
        ? views.first.devicePixelRatio
        : 1.0;
    final configuration = ImageConfiguration(
      bundle: rootBundle,
      devicePixelRatio: devicePixelRatio,
    );

    try {
      await Future.wait(
        all.map((path) => _resolveIntoImageCache(AssetImage(path), configuration)),
      ).timeout(timeout);
    } catch (_) {
      // Không chặn khởi động app nếu precache quá hạn hoặc chạy trong môi trường test.
    }
  }

  /// Precache bằng API chuẩn `precacheImage` khi có `BuildContext`
  /// (cache hit tức thì nếu đã nạp trong `main()`).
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

  static Future<void> _resolveIntoImageCache(
    ImageProvider provider,
    ImageConfiguration configuration,
  ) {
    final completer = Completer<void>();
    final stream = provider.resolve(configuration);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (ImageInfo _, bool _) {
        stream.removeListener(listener);
        if (!completer.isCompleted) {
          completer.complete();
        }
      },
      onError: (Object _, StackTrace? _) {
        stream.removeListener(listener);
        if (!completer.isCompleted) {
          completer.complete();
        }
      },
    );
    stream.addListener(listener);
    return completer.future;
  }
}

/// Màn hình Splash tách thành 3 lớp độc lập để hiển thị sắc nét và không bị
/// méo/lệch trên mọi tỷ lệ màn hình (iPhone màn dài, iPad, Android màn vuông):
///
/// - **Lớp 1**: Nền `LinearGradient` vẽ trực tiếp bằng `BoxDecoration`.
/// - **Lớp 2**: Họa tiết trang trí trong suốt (`splash_top_decor.png` ở góc trên
///   phải và `splash_bottom_decor.png` bám sát đáy với `BoxFit.fitWidth`).
/// - **Lớp 3**: Nội dung trung tâm bằng Widget Flutter (`app_logo.png`, thương
///   hiệu **Inverter Like New**, slogan và `CircularProgressIndicator`).
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.statusMessage = 'Đang khởi động...',
    this.showLoadingIndicator = true,
    this.autoBootstrap = true,
    this.minimumDisplayDuration = const Duration(seconds: 2),
  });

  final String statusMessage;
  final bool showLoadingIndicator;

  /// Tự động kiểm tra phiên đăng nhập (`AuthProvider.tryAutoLogin`) và điều
  /// hướng sang màn hình chính hoặc đăng nhập khi khởi động ứng dụng.
  final bool autoBootstrap;

  /// Thời gian tối thiểu hiển thị Splash để chuyển cảnh mượt, tránh nháy màn.
  final Duration minimumDisplayDuration;

  static const Key backgroundLayerKey = ValueKey('splash_layer_gradient');
  static const Key topDecorLayerKey = ValueKey('splash_layer_top_decor');
  static const Key bottomDecorLayerKey = ValueKey('splash_layer_bottom_decor');
  static const Key centerContentLayerKey = ValueKey('splash_layer_content');

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _precached = false;
  bool _bootstrapping = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      SplashAssets.precache(context);
      OnboardingAssets.precache(context);
    }
    if (widget.autoBootstrap && !_bootstrapping) {
      _bootstrapping = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _bootstrapApp();
        }
      });
    }
  }

  T? _tryRead<T>() {
    try {
      return Provider.of<T>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _bootstrapApp() async {
    final auth = _tryRead<AuthProvider>();
    if (auth == null) return;

    final minimumDelay = widget.minimumDisplayDuration > Duration.zero
        ? Future<void>.delayed(widget.minimumDisplayDuration)
        : Future<void>.value();

    final results = await Future.wait<dynamic>([
      auth.tryAutoLogin(),
      minimumDelay,
    ]);
    if (!mounted) return;

    final success = results[0] == true;
    final String targetRoute;
    if (success) {
      if (!auth.isAttendanceAccount && !auth.isCustomer) {
        _tryRead<BackendDataProvider>()?.loadAll(
          isManagerOrAbove: auth.isManagerOrAbove,
        );
      }
      targetRoute =
          auth.isAttendanceAccount ? AppRoutes.dashboard : AppRoutes.home;
    } else {
      targetRoute = AppRoutes.onboarding;
    }

    final routeBuilder = AppRoutes.routes[targetRoute];
    if (routeBuilder == null) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        targetRoute,
        (route) => false,
      );
      return;
    }

    final transitionDuration = AppMotion.resolveDuration(
      context,
      AppMotion.normal,
    );
    Navigator.of(context).pushAndRemoveUntil<void>(
      PageRouteBuilder<void>(
        settings: RouteSettings(name: targetRoute),
        transitionDuration: transitionDuration,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (routeContext, _, _) => routeBuilder(routeContext),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
            child: child,
          );
        },
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: const Color(0xFFD2E5FD),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFEAF3FD),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Lớp 1 – Nền Gradient (Vẽ bằng code, sắc nét mọi độ phân giải)
            const Positioned.fill(
              key: SplashScreen.backgroundLayerKey,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.0, 0.28, 0.54, 0.80, 1.0],
                    colors: [
                      Color(0xFFCFE8FD),
                      Color(0xFFEDF5FE),
                      Color(0xFFF9FBFF),
                      Color(0xFFE7F1FE),
                      Color(0xFFD2E5FD),
                    ],
                  ),
                ),
              ),
            ),

            // Lớp 2a – Họa tiết các đường chéo mờ góc trên phải (PNG trong suốt)
            Positioned(
              key: SplashScreen.topDecorLayerKey,
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Image.asset(
                  SplashAssets.topDecor,
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.topRight,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              ),
            ),

            // Lớp 2b – Cụm khối 3D & tấm pin năng lượng mặt trời bám sát đáy
            Positioned(
              key: SplashScreen.bottomDecorLayerKey,
              bottom: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Image.asset(
                  SplashAssets.bottomDecor,
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.bottomCenter,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              ),
            ),

            // Lớp 3 – Nội dung trung tâm (Widget Flutter căn giữa, responsive)
            SafeArea(
              key: SplashScreen.centerContentLayerKey,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxWidth = constraints.maxWidth;
                  final maxHeight = constraints.maxHeight;
                  final isCompactHeight = maxHeight < 560;
                  final isVeryShort = maxHeight < 420;

                  final maxLogoByHeight = math.max(88.0, maxHeight * 0.28);
                  final logoWidth = math.min(
                    (maxWidth * 0.56).clamp(110.0, 250.0),
                    maxLogoByHeight,
                  );
                  final titleFontSize = isCompactHeight
                      ? (maxWidth * 0.068).clamp(22.0, 28.0)
                      : (maxWidth * 0.078).clamp(26.0, 34.0);
                  final sloganFontSize = isCompactHeight
                      ? (maxWidth * 0.035).clamp(12.5, 14.5)
                      : (maxWidth * 0.037).clamp(13.5, 16.0);

                  final content = ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: maxHeight,
                      maxWidth: 520,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: (maxWidth * 0.07).clamp(20.0, 40.0),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (!isVeryShort) const Spacer(flex: 3),
                          if (isVeryShort) const SizedBox(height: 12),

                          // Logo thương hiệu
                          Image.asset(
                            SplashAssets.logo,
                            width: logoWidth,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                            semanticLabel: 'Logo Inverter Like New',
                          ),

                          SizedBox(height: isCompactHeight ? 12 : 20),

                          // Tên thương hiệu
                          Text(
                            'Inverter Like New',
                            textAlign: TextAlign.center,
                            style: AppTypography.primary(
                              fontSize: titleFontSize,
                              fontWeight: FontWeight.w800,
                              color: Theme.of(context).colorScheme.primary,
                              letterSpacing: -0.4,
                              height: 1.15,
                            ),
                          ),

                          SizedBox(height: isCompactHeight ? 6 : 8),

                          // Slogan
                          Text(
                            'Dịch vụ sửa chữa biến tần hàng đầu Việt Nam',
                            textAlign: TextAlign.center,
                            style: AppTypography.primary(
                              fontSize: sloganFontSize,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF4B5B85),
                              letterSpacing: -0.1,
                              height: 1.35,
                            ),
                          ),

                          if (!isVeryShort) const Spacer(flex: 4),
                          if (isVeryShort) const SizedBox(height: 18),

                          // Loading indicator & thông điệp khởi động
                          if (widget.showLoadingIndicator) ...[
                            const SizedBox(
                              width: 30,
                              height: 30,
                              child: CircularProgressIndicator(
                                strokeWidth: 3.0,
                                backgroundColor: Color(0xFFBBD7FA),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF15429E),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              widget.statusMessage,
                              textAlign: TextAlign.center,
                              style: AppTypography.primary(
                                fontSize: isCompactHeight ? 12.5 : 13.5,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF465B88),
                              ),
                            ),
                          ],

                          SizedBox(
                            height: isCompactHeight
                                ? 18
                                : (maxHeight * 0.045).clamp(24.0, 44.0),
                          ),
                        ],
                      ),
                    ),
                  );

                  if (isVeryShort) {
                    return SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: Center(child: content),
                    );
                  }

                  return Center(child: content);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
