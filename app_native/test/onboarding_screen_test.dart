import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:system_inverter_likenew/app/app_routes.dart';
import 'package:system_inverter_likenew/screens/onboarding_screen.dart';

void main() {
  test('resolution-aware @1x, @2x, @3x Onboarding 1, 2 & 3 hero PNGs exist', () {
    for (final file in const [
      'assets/images/onboarding_1_hero.png',
      'assets/images/2.0x/onboarding_1_hero.png',
      'assets/images/3.0x/onboarding_1_hero.png',
      'assets/images/onboarding_2_hero.png',
      'assets/images/2.0x/onboarding_2_hero.png',
      'assets/images/3.0x/onboarding_2_hero.png',
      'assets/images/onboarding_3_hero.png',
      'assets/images/2.0x/onboarding_3_hero.png',
      'assets/images/3.0x/onboarding_3_hero.png',
    ]) {
      expect(
        File(file).existsSync(),
        isTrue,
        reason: 'Missing onboarding asset: $file',
      );
    }
  });

  testWidgets('Onboarding advances Slide 1 -> Slide 2 -> Slide 3 -> Explore', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: const OnboardingScreen(),
        routes: {
          AppRoutes.explore: (_) =>
              const Scaffold(body: Text('EXPLORE PORTAL')),
          AppRoutes.login: (_) => const Scaffold(body: Text('LOGIN FORM')),
        },
      ),
    );
    await tester.pump();

    // Layer 1: Code LinearGradient background
    final bgDecorated = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byKey(OnboardingScreen.backgroundLayerKey),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      (bgDecorated.decoration as BoxDecoration).gradient,
      isA<LinearGradient>(),
    );

    // Slide 1
    final slide1Image = tester.widget<Image>(
      find.byKey(OnboardingScreen.heroImageKeyFor(0)),
    );
    expect(
      (slide1Image.image as AssetImage).assetName,
      OnboardingAssets.slide1Hero,
    );
    expect(find.text('Quản lý thiết bị\ndễ dàng'), findsOneWidget);
    expect(find.text('Tiếp tục'), findsOneWidget);
    expect(find.text('Bỏ qua'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(OnboardingScreen.dotsRowKey),
        matching: find.byType(AnimatedContainer),
      ),
      findsNWidgets(3),
    );

    // Slide 1 -> Slide 2
    await tester.tap(find.byKey(OnboardingScreen.primaryCtaKey));
    await tester.pumpAndSettle();

    final slide2Image = tester.widget<Image>(
      find.byKey(OnboardingScreen.heroImageKeyFor(1)),
    );
    expect(
      (slide2Image.image as AssetImage).assetName,
      OnboardingAssets.slide2Hero,
    );
    expect(find.text('Dịch vụ nhanh chóng,\nminh bạch'), findsOneWidget);
    expect(find.text('Tiếp tục'), findsOneWidget);
    expect(find.text('Bỏ qua'), findsOneWidget);

    // Slide 2 -> Slide 3
    await tester.tap(find.byKey(OnboardingScreen.primaryCtaKey));
    await tester.pumpAndSettle();

    final slide3Image = tester.widget<Image>(
      find.byKey(OnboardingScreen.heroImageKeyFor(2)),
    );
    expect(
      (slide3Image.image as AssetImage).assetName,
      OnboardingAssets.slide3Hero,
    );
    expect(find.text('An tâm trong từng thiết bị'), findsOneWidget);
    expect(
      find.text(
        'Lưu trữ thông tin bảo hành và tra cứu lịch sử dịch vụ thuận tiện.',
      ),
      findsOneWidget,
    );
    expect(find.text('Bắt đầu ngay'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsOneWidget);

    // Slide 3 primary CTA -> Explore
    await tester.tap(find.byKey(OnboardingScreen.primaryCtaKey));
    await tester.pumpAndSettle();

    expect(find.text('EXPLORE PORTAL'), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
  });

  testWidgets('Tapping Đăng nhập on Onboarding 3 navigates directly to Login', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: const OnboardingScreen(initialPage: 2),
        routes: {
          AppRoutes.login: (_) => const Scaffold(body: Text('LOGIN FORM')),
        },
      ),
    );
    await tester.pump();

    expect(find.text('An tâm trong từng thiết bị'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsOneWidget);

    await tester.tap(find.byKey(OnboardingScreen.skipButtonKey));
    await tester.pumpAndSettle();

    expect(find.text('LOGIN FORM'), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
  });

  testWidgets('Tapping Bỏ qua on Slide 1 navigates straight to Explore route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: const OnboardingScreen(),
        routes: {
          AppRoutes.explore: (_) =>
              const Scaffold(body: Text('EXPLORE PORTAL')),
        },
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(OnboardingScreen.skipButtonKey));
    await tester.pumpAndSettle();

    expect(find.text('EXPLORE PORTAL'), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
  });

  testWidgets('All 3 Onboarding slides adapt cleanly across phone, square, and iPad sizes', (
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

    for (final pageIndex in const [0, 1, 2]) {
      for (final entry in viewports.entries) {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: OnboardingScreen(initialPage: pageIndex),
          ),
        );
        await tester.pump();

        expect(
          tester.takeException(),
          isNull,
          reason:
              'Unexpected overflow on slide $pageIndex / ${entry.key} (${entry.value})',
        );
        expect(find.byKey(OnboardingScreen.primaryCtaKey), findsOneWidget);
        expect(find.byKey(OnboardingScreen.skipButtonKey), findsOneWidget);
      }
    }

    addTearDown(tester.view.reset);
  });
}
