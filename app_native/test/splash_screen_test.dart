import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/app/app_routes.dart';
import 'package:system_inverter_likenew/screens/onboarding_screen.dart';
import 'package:system_inverter_likenew/screens/splash_screen.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';

class _FakeAuthProvider extends AuthProvider {
  _FakeAuthProvider({required this.autoLoginResult});

  final bool autoLoginResult;
  bool tryAutoLoginCalled = false;

  @override
  Future<bool> tryAutoLogin() async {
    tryAutoLoginCalled = true;
    return autoLoginResult;
  }
}

void main() {
  test('resolution-aware @1x, @2x, @3x transparent decor PNGs exist', () {
    for (final file in const [
      'assets/images/splash_top_decor.png',
      'assets/images/2.0x/splash_top_decor.png',
      'assets/images/3.0x/splash_top_decor.png',
      'assets/images/splash_bottom_decor.png',
      'assets/images/2.0x/splash_bottom_decor.png',
      'assets/images/3.0x/splash_bottom_decor.png',
      'assets/images/app_logo.png',
    ]) {
      expect(
        File(file).existsSync(),
        isTrue,
        reason: 'Missing splash asset: $file',
      );
    }
  });

  testWidgets('SplashScreen renders 3 distinct layers with exact structure', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(),
      ),
    );
    await tester.pump();

    // Layer 1: Code-drawn LinearGradient background
    final bgFinder = find.descendant(
      of: find.byKey(SplashScreen.backgroundLayerKey),
      matching: find.byType(DecoratedBox),
    );
    expect(bgFinder, findsOneWidget);
    final bgDecoration =
        tester.widget<DecoratedBox>(bgFinder).decoration as BoxDecoration;
    expect(bgDecoration.gradient, isA<LinearGradient>());
    expect(bgDecoration.image, isNull);

    // Layer 2a: Top-right diagonal transparent PNG
    final topPositioned = tester.widget<Positioned>(
      find.byKey(SplashScreen.topDecorLayerKey),
    );
    expect(topPositioned.top, 0);
    expect(topPositioned.left, 0);
    expect(topPositioned.right, 0);
    final topImage = tester.widget<Image>(
      find.descendant(
        of: find.byKey(SplashScreen.topDecorLayerKey),
        matching: find.byType(Image),
      ),
    );
    expect(topImage.fit, BoxFit.fitWidth);
    expect(topImage.gaplessPlayback, isTrue);
    expect(
      (topImage.image as AssetImage).assetName,
      SplashAssets.topDecor,
    );

    // Layer 2b: Bottom 3D cubes & solar panel pinned to bottom with fitWidth
    final bottomPositioned = tester.widget<Positioned>(
      find.byKey(SplashScreen.bottomDecorLayerKey),
    );
    expect(bottomPositioned.bottom, 0);
    expect(bottomPositioned.left, 0);
    expect(bottomPositioned.right, 0);
    final bottomImage = tester.widget<Image>(
      find.descendant(
        of: find.byKey(SplashScreen.bottomDecorLayerKey),
        matching: find.byType(Image),
      ),
    );
    expect(bottomImage.fit, BoxFit.fitWidth);
    expect(bottomImage.alignment, Alignment.bottomCenter);
    expect(bottomImage.gaplessPlayback, isTrue);
    expect(
      (bottomImage.image as AssetImage).assetName,
      SplashAssets.bottomDecor,
    );

    // Layer 3: Centered Flutter widgets (logo, brand title, slogan, loading)
    expect(find.byKey(SplashScreen.centerContentLayerKey), findsOneWidget);
    expect(find.text('Inverter Like New'), findsOneWidget);
    expect(
      find.text('Dịch vụ sửa chữa biến tần hàng đầu Việt Nam'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Đang khởi động...'), findsOneWidget);
  });

  testWidgets('SplashScreen adapts cleanly across phone, square, and iPad sizes', (
    tester,
  ) async {
    const viewports = <String, Size>{
      'iPhone tall': Size(390, 844),
      'iPhone SE': Size(375, 667),
      'Android square': Size(400, 440),
      'iPad portrait': Size(768, 1024),
      'iPad landscape': Size(1024, 768),
      'Compact split-screen': Size(360, 320),
    };

    for (final entry in viewports.entries) {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const MaterialApp(
          home: SplashScreen(),
        ),
      );
      await tester.pump();

      expect(
        tester.takeException(),
        isNull,
        reason: 'Unexpected overflow or error on ${entry.key} (${entry.value})',
      );
      expect(find.text('Inverter Like New'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    }

    addTearDown(tester.view.reset);
  });

  testWidgets('SplashAssets.precache completes without error', (tester) async {
    late BuildContext capturedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            capturedContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await tester.runAsync(() async {
      await SplashAssets.precache(capturedContext);
    });

    expect(tester.takeException(), isNull);
  });

  test('AppRoutes.initialPage opens SplashScreen first with 2s wait', () {
    final initial = AppRoutes.initialPage;
    expect(initial, isA<SplashScreen>());
    expect((initial as SplashScreen).minimumDisplayDuration, const Duration(seconds: 2));
    expect(AppRoutes.routes.containsKey(AppRoutes.splash), isTrue);
    expect(AppRoutes.routes.containsKey(AppRoutes.onboarding), isTrue);
  });

  testWidgets(
    'SplashScreen waits 2s then navigates to OnboardingScreen when not logged in',
    (tester) async {
      final fakeAuth = _FakeAuthProvider(autoLoginResult: false);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: fakeAuth,
          child: MaterialApp(
            home: const SplashScreen(),
            routes: {
              AppRoutes.onboarding: (_) => const OnboardingScreen(),
            },
          ),
        ),
      );

      // Still on SplashScreen before 2 seconds elapse
      await tester.pump(const Duration(milliseconds: 1500));
      expect(fakeAuth.tryAutoLoginCalled, isTrue);
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsNothing);

      // Right after 2s + fade transition: navigated to OnboardingScreen
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
    },
  );
}
