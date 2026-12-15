import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:system_inverter_likenew/theme/app_colors.dart';
import 'package:system_inverter_likenew/widgets/navigation/mobile_dashboard_app_bar.dart';
import 'package:system_inverter_likenew/widgets/navigation/soft_navy_header_background.dart';

void main() {
  test('Soft Navy Blue gradient tokens match Option 1 palette', () {
    expect(AppColors.headerGradientTopLight, const Color(0xFFE5EDF8));
    expect(AppColors.headerGradientMidLight, const Color(0xFFF2F6FC));
    expect(AppColors.headerGradientBottomLight, const Color(0xFFFFFFFF));
    expect(
      SoftNavyHeaderBackground.gradientColors(false),
      const [Color(0xFFE5EDF8), Color(0xFFF2F6FC), Color(0xFFFFFFFF)],
    );
  });

  test('Overlay style adapts status bar icons for light and dark headers', () {
    final lightOverlay = SoftNavyHeaderBackground.overlayStyle(false);
    expect(lightOverlay.statusBarColor, Colors.transparent);
    expect(lightOverlay.statusBarIconBrightness, Brightness.dark);

    final darkOverlay = SoftNavyHeaderBackground.overlayStyle(true);
    expect(darkOverlay.statusBarColor, Colors.transparent);
    expect(darkOverlay.statusBarIconBrightness, Brightness.light);
  });

  testWidgets('SoftNavyHeaderBackground caches paint inside RepaintBoundary', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 110,
            child: SoftNavyHeaderBackground(isDark: false),
          ),
        ),
      ),
    );

    final background = find.byType(SoftNavyHeaderBackground);
    expect(background, findsOneWidget);
    expect(
      find.descendant(
        of: background,
        matching: find.byType(RepaintBoundary),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: background,
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'DashboardMobileAppBar adapts foreground for dark mode and stays seamless without bottom divider',
    (tester) async {
      final isScrolled = ValueNotifier<bool>(false);
      addTearDown(isScrolled.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            appBar: DashboardMobileAppBar(
              isDark: true,
              notificationBadge: '0',
              onToggleTheme: () {},
              onToggleNotifications: () {},
              isScrolledListenable: isScrolled,
            ),
          ),
        ),
      );

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.foregroundColor, AppColors.headerForegroundDark);
      expect(appBar.systemOverlayStyle?.statusBarIconBrightness, Brightness.light);
      expect(appBar.bottom, isNull);
      expect(find.byType(SoftNavyHeaderBottomBorder), findsNothing);

      isScrolled.value = true;
      await tester.pumpAndSettle();

      expect(find.byType(SoftNavyHeaderBottomBorder), findsNothing);
    },
  );
}
