import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/app/app.dart';
import 'package:system_inverter_likenew/app/theme_provider.dart';
import 'package:system_inverter_likenew/models/app_permission.dart';
import 'package:system_inverter_likenew/screens/attendance_only_page.dart';
import 'package:system_inverter_likenew/screens/attendance_screen.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/utils/network_provider.dart';
import 'package:system_inverter_likenew/utils/pending_sync_provider.dart';
import 'package:system_inverter_likenew/widgets/offline_banner.dart';

const _offlineNoticeText =
    'Thiết bị đang mất kết nối internet. Vui lòng kiểm tra mạng và thử lại.';

class _AttendanceAuthProvider extends AuthProvider {
  @override
  bool get isAuthenticated => true;

  @override
  bool get isAttendanceAccount => true;

  @override
  bool can(AppPermission permission) => true;
}

void main() {
  testWidgets(
    'MyApp does not mount OfflineBanner on non-attendance screens when offline',
    (tester) async {
      final networkProvider = NetworkProvider(
        autoPoll: false,
        checker: () async => false,
      );
      await networkProvider.checkNow();
      expect(networkProvider.isOffline, isTrue);

      final authProvider = AuthProvider();
      final themeProvider = ThemeProvider();
      final pendingSyncProvider = PendingSyncProvider();

      addTearDown(() {
        networkProvider.dispose();
        authProvider.dispose();
        themeProvider.dispose();
        pendingSyncProvider.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<NetworkProvider>.value(
              value: networkProvider,
            ),
            ChangeNotifierProvider<PendingSyncProvider>.value(
              value: pendingSyncProvider,
            ),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: const MyApp(),
        ),
      );
      await tester.pump(const Duration(seconds: 2));

      expect(find.byType(OfflineBanner), findsNothing);
      expect(find.text(_offlineNoticeText), findsNothing);

      // Unmount MyApp so LoginPage animation timers settle cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets(
    'AttendanceOnlyPage shows offline disconnect banner only while offline',
    (tester) async {
      var online = false;
      final networkProvider = NetworkProvider(
        autoPoll: false,
        checker: () async => online,
      );
      await networkProvider.checkNow();
      expect(networkProvider.isOffline, isTrue);

      final authProvider = _AttendanceAuthProvider();
      final pendingSyncProvider = PendingSyncProvider();

      addTearDown(() {
        networkProvider.dispose();
        authProvider.dispose();
        pendingSyncProvider.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<NetworkProvider>.value(
              value: networkProvider,
            ),
            ChangeNotifierProvider<PendingSyncProvider>.value(
              value: pendingSyncProvider,
            ),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: MaterialApp(
            home: AttendanceOnlyPage(
              onStartScan: () {},
              onLogout: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(OfflineBanner), findsOneWidget);
      expect(find.text(_offlineNoticeText), findsOneWidget);

      online = true;
      await networkProvider.checkNow();
      await tester.pumpAndSettle();

      expect(find.text(_offlineNoticeText), findsNothing);
    },
  );

  testWidgets(
    'AttendanceScreen shows offline disconnect banner when offline',
    (tester) async {
      final networkProvider = NetworkProvider(
        autoPoll: false,
        checker: () async => false,
      );
      await networkProvider.checkNow();
      expect(networkProvider.isOffline, isTrue);

      addTearDown(networkProvider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<NetworkProvider>.value(
          value: networkProvider,
          child: const MaterialApp(
            home: AttendanceScreen(
              allowEnrollment: false,
              selfCheckOnly: true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(OfflineBanner), findsOneWidget);
      expect(find.text(_offlineNoticeText), findsOneWidget);

      // Unmount cleanly so timers inside AttendanceScreen dispose properly.
      await tester.pumpWidget(
        ChangeNotifierProvider<NetworkProvider>.value(
          value: networkProvider,
          child: const MaterialApp(home: SizedBox.shrink()),
        ),
      );
      await tester.pump(const Duration(seconds: 25));
      await tester.pumpAndSettle();
    },
  );
}
