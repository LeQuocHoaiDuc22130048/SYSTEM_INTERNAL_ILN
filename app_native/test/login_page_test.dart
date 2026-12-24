import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/app/app_routes.dart';
import 'package:system_inverter_likenew/screens/login_page.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/utils/backend_data_provider.dart';
import 'package:system_inverter_likenew/utils/network_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Map<String, String> mockSecureStorage = {};
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
    if (methodCall.method == 'write') {
      final String key = methodCall.arguments['key'];
      final String value = methodCall.arguments['value'];
      mockSecureStorage[key] = value;
      return null;
    } else if (methodCall.method == 'read') {
      final String key = methodCall.arguments['key'];
      return mockSecureStorage[key];
    } else if (methodCall.method == 'delete') {
      final String key = methodCall.arguments['key'];
      mockSecureStorage.remove(key);
      return null;
    } else if (methodCall.method == 'readAll') {
      return mockSecureStorage;
    } else if (methodCall.method == 'deleteAll') {
      mockSecureStorage.clear();
      return null;
    } else if (methodCall.method == 'containsKey') {
      final String key = methodCall.arguments['key'];
      return mockSecureStorage.containsKey(key);
    }
    return null;
  });

  AuthProvider createUnauthProvider() {
    return AuthProvider(
      apiClient: ApiClient(
        client: MockClient((request) async {
          return http.Response(jsonEncode({'message': 'Unauthenticated'}), 401);
        }),
      ),
    );
  }

  Widget createLoginPageWidget({
    required AuthProvider auth,
    String? initialAuthMode,
    bool allowBackToExplore = false,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider(create: (_) => BackendDataProvider(api: auth.api)),
        ChangeNotifierProvider(create: (_) => NetworkProvider()),
      ],
      child: MaterialApp(
        home: LoginPage(
          initialAuthMode: initialAuthMode,
          allowBackToExplore: allowBackToExplore,
        ),
        routes: {
          AppRoutes.home: (_) => const Scaffold(body: Text('TRANG CHỦ SCREEN')),
          AppRoutes.dashboard: (_) => const Scaffold(body: Text('DASHBOARD SCREEN')),
          AppRoutes.explore: (_) => const Scaffold(body: Text('KHÁM PHÁ SCREEN')),
        },
      ),
    );
  }

  test('resolution-aware @1x, @2x, @3x login hero PNGs exist', () {
    for (final file in const [
      'assets/images/login_hero_bg.png',
      'assets/images/2.0x/login_hero_bg.png',
      'assets/images/3.0x/login_hero_bg.png',
      'assets/images/app_logo.png',
      'assets/icons/google.svg',
    ]) {
      expect(
        File(file).existsSync(),
        isTrue,
        reason: 'Missing login asset: $file',
      );
    }
  });

  testWidgets('Default LoginPage renders redesigned welcome screen matching mockup', (
    tester,
  ) async {
    mockSecureStorage.clear();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = createUnauthProvider();

    await tester.pumpWidget(createLoginPageWidget(auth: auth));
    await tester.pump();

    // Background gradient layer + hero skyline/solar illustration
    final bgDecorated = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byKey(LoginPage.backgroundLayerKey),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      (bgDecorated.decoration as BoxDecoration).gradient,
      isA<LinearGradient>(),
    );

    final heroImage = tester.widget<Image>(find.byKey(LoginPage.heroSceneKey));
    expect((heroImage.image as AssetImage).assetName, LoginAssets.heroScene);

    // Copy & CTAs matching the mockup
    expect(find.text('Inverter'), findsOneWidget);
    expect(find.text('Chào mừng đến với'), findsOneWidget);
    expect(find.text('Inverter Like New'), findsOneWidget);
    expect(
      find.text('Nền tảng dịch vụ và quản lý thiết bị biến tần.'),
      findsOneWidget,
    );
    expect(find.byKey(LoginPage.welcomeLoginButtonKey), findsOneWidget);
    expect(find.byKey(LoginPage.welcomeRegisterButtonKey), findsOneWidget);
    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(find.text('Đăng ký tài khoản khách hàng'), findsOneWidget);
  });

  testWidgets('Tapping Đăng nhập opens login form and back button returns to welcome', (
    tester,
  ) async {
    mockSecureStorage.clear();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = createUnauthProvider();

    await tester.pumpWidget(createLoginPageWidget(auth: auth));
    await tester.pump();

    await tester.tap(find.byKey(LoginPage.welcomeLoginButtonKey));
    await tester.pumpAndSettle();

    expect(find.text('Vui lòng nhập thông tin tài khoản'), findsOneWidget);
    expect(find.text('Tên đăng nhập'), findsOneWidget);
    expect(find.text('Mật khẩu'), findsOneWidget);
    expect(find.text('Quên mật khẩu?'), findsOneWidget);
    expect(find.text('Hoặc đăng nhập với'), findsOneWidget);
    expect(find.byKey(const Key('btn-google-auth')), findsOneWidget);
    expect(find.byKey(const Key('btn-auth-submit')), findsOneWidget);

    // Return to welcome view
    await tester.tap(find.byKey(LoginPage.authBackButtonKey));
    await tester.pumpAndSettle();

    expect(find.byKey(LoginPage.welcomeLoginButtonKey), findsOneWidget);
    expect(find.text('Chào mừng đến với'), findsOneWidget);
  });

  testWidgets('Tapping Đăng ký tài khoản khách hàng opens customer registration form', (
    tester,
  ) async {
    mockSecureStorage.clear();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = createUnauthProvider();

    await tester.pumpWidget(createLoginPageWidget(auth: auth));
    await tester.pump();

    await tester.tap(find.byKey(LoginPage.welcomeRegisterButtonKey));
    await tester.pumpAndSettle();

    expect(find.text('Đăng ký tài khoản khách hàng'), findsOneWidget);
    expect(find.text('Họ và tên'), findsOneWidget);
    expect(find.text('Số điện thoại'), findsOneWidget);
    expect(find.text('Địa chỉ'), findsOneWidget);
    expect(find.text('Tên đăng nhập'), findsOneWidget);
    expect(find.text('Mật khẩu'), findsOneWidget);
  });

  testWidgets('Closing LoginPage opened directly without back stack navigates to explore', (
    tester,
  ) async {
    mockSecureStorage.clear();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = createUnauthProvider();

    await tester.pumpWidget(
      createLoginPageWidget(auth: auth, initialAuthMode: 'login'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final closeBtnFinder = find.byKey(const Key('btn-auth-close'));
    expect(closeBtnFinder, findsOneWidget);
    await tester.tap(closeBtnFinder);
    await tester.pumpAndSettle();

    expect(find.text('KHÁM PHÁ SCREEN'), findsOneWidget);
  });

  testWidgets('Opening LoginPage in register mode shows customer registration fields', (
    tester,
  ) async {
    mockSecureStorage.clear();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = createUnauthProvider();

    await tester.pumpWidget(
      createLoginPageWidget(
        auth: auth,
        initialAuthMode: 'register',
        allowBackToExplore: true,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Họ và tên'), findsOneWidget);
    expect(find.text('Tên công ty (Doanh nghiệp)'), findsNothing);
    expect(find.text('Số điện thoại'), findsOneWidget);
    expect(find.text('Địa chỉ'), findsOneWidget);
    expect(find.text('Tên đăng nhập'), findsOneWidget);
    expect(find.text('Mật khẩu'), findsOneWidget);
  });

  testWidgets('Successful login navigates to Home Screen first', (tester) async {
    mockSecureStorage.clear();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      apiClient: ApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/api/v1/auth/login') {
            return http.Response(
              jsonEncode({
                'accessToken': 'test-token',
                'refreshToken': 'test-refresh-token',
                'userInfo': {
                  'id': '1',
                  'username': 'duc',
                  'fullName': 'Hoai Duc',
                  'role': 'EMPLOYEE',
                  'status': 'ACTIVE',
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/employees/me') {
            return http.Response(
              jsonEncode({
                'id': '1',
                'username': 'duc',
                'fullName': 'Hoai Duc',
                'role': 'EMPLOYEE',
                'status': 'ACTIVE',
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(jsonEncode({'data': []}), 200);
        }),
      ),
    );

    await tester.pumpWidget(
      createLoginPageWidget(auth: auth, initialAuthMode: 'login'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final textFields = find.byType(TextField);
    expect(textFields, findsNWidgets(2));
    await tester.enterText(textFields.at(0), 'duc');
    await tester.enterText(textFields.at(1), 'Password123');
    await tester.pump();

    await tester.tap(find.byKey(const Key('btn-auth-submit')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('TRANG CHỦ SCREEN'), findsOneWidget);
    expect(find.text('DASHBOARD SCREEN'), findsNothing);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('LoginPage adapts cleanly across phone, square, and iPad sizes', (
    tester,
  ) async {
    mockSecureStorage.clear();
    const viewports = <String, Size>{
      'iPhone tall': Size(390, 844),
      'iPhone SE': Size(375, 667),
      'Android square': Size(400, 440),
      'iPad portrait': Size(768, 1024),
      'iPad landscape': Size(1024, 768),
      'Compact split-screen': Size(360, 320),
    };

    for (final mode in const <String?>[null, 'login', 'register']) {
      for (final entry in viewports.entries) {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;

        final auth = createUnauthProvider();
        await tester.pumpWidget(
          createLoginPageWidget(auth: auth, initialAuthMode: mode),
        );
        await tester.pump();

        expect(
          tester.takeException(),
          isNull,
          reason:
              'Unexpected overflow on mode=$mode / ${entry.key} (${entry.value})',
        );
      }
    }

    addTearDown(tester.view.reset);
  });
}
