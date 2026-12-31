import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/app/theme_provider.dart';
import 'package:system_inverter_likenew/screens/customer_portal_mobile_page.dart';
import 'package:system_inverter_likenew/theme/app_theme.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/utils/chat_provider.dart';
import 'package:system_inverter_likenew/utils/network_provider.dart';
import 'package:system_inverter_likenew/utils/notification_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Map<String, String> mockSecureStorage = {};
  const secureStorageChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(secureStorageChannel, (MethodCall call) async {
    if (call.method == 'write') {
      mockSecureStorage[call.arguments['key'] as String] =
          call.arguments['value'] as String;
      return null;
    } else if (call.method == 'read') {
      return mockSecureStorage[call.arguments['key'] as String];
    } else if (call.method == 'delete') {
      mockSecureStorage.remove(call.arguments['key'] as String);
      return null;
    } else if (call.method == 'deleteAll') {
      mockSecureStorage.clear();
      return null;
    }
    return null;
  });

  test('resolution-aware @1x, @2x, @3x About Us building PNGs exist', () {
    for (final file in const [
      'assets/images/home_about_building.png',
      'assets/images/2.0x/home_about_building.png',
      'assets/images/3.0x/home_about_building.png',
    ]) {
      expect(
        File(file).existsSync(),
        isTrue,
        reason: 'Missing home asset: $file',
      );
    }
  });

  testWidgets(
    'Redesigned Home screen matches mockup layout while keeping bottom navbar intact',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final apiClient = ApiClient(
        baseUrl: 'https://test.api',
        client: MockClient((request) async {
          if (request.url.path == '/api/v1/banners') {
            return http.Response(jsonEncode([]), 200);
          }
          if (request.url.path == '/api/v1/portal/repair-workflow/steps') {
            return http.Response(jsonEncode([]), 200);
          }
          return http.Response(jsonEncode({}), 200);
        }),
      );
      final auth = AuthProvider(apiClient: apiClient);
      final notifications = NotificationProvider(api: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: notifications),
            ChangeNotifierProvider(
              create: (_) => ChatProvider(
                api: apiClient,
                notificationProvider: notifications,
              ),
            ),
            ChangeNotifierProvider(create: (_) => NetworkProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: CustomerPortalMobilePage(
              isGuest: true,
              onLogout: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Header: left brand lockup (using app theme primary color) + right notification bell
      expect(find.byKey(const ValueKey('home_app_bar')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_header_logo')), findsOneWidget);
      final inverterText = tester.widget<Text>(find.text('Inverter'));
      final likeNewText = tester.widget<Text>(find.text('Like New'));
      expect(inverterText.style?.color, AppTheme.lightTheme.colorScheme.primary);
      expect(likeNewText.style?.color, AppTheme.lightTheme.colorScheme.primary);
      expect(
        find.byKey(const ValueKey('home_header_notification_button')),
        findsOneWidget,
      );

      // 2. Top Slider Banner Carousel (sits directly at top above Dịch vụ nổi bật)
      expect(find.byKey(const ValueKey('home_banner_carousel')), findsOneWidget);
      final carouselRect = tester.getRect(
        find.byKey(const ValueKey('home_banner_carousel')),
      );
      final servicesHeaderRect = tester.getRect(find.text('Dịch vụ nổi bật'));
      expect(carouselRect.bottom, lessThan(servicesHeaderRect.top));

      // 3. Dịch vụ nổi bật (2x2 soft rounded cards)
      expect(find.text('Dịch vụ nổi bật'), findsOneWidget);
      expect(find.text('Xem tất cả'), findsOneWidget);
      expect(find.byKey(const ValueKey('home_feature_grid')), findsOneWidget);
      expect(find.text('Sửa chữa\nbiến tần'), findsOneWidget);
      expect(find.text('Bảo trì định kỳ'), findsOneWidget);
      expect(find.text('Bảo hành điện tử'), findsOneWidget);
      expect(find.text('Bảo vệ thiết bị'), findsOneWidget);

      // 4. Giới thiệu về chúng tôi
      expect(find.text('Giới thiệu về chúng tôi'), findsOneWidget);
      expect(find.byKey(const ValueKey('home_about_card')), findsOneWidget);

      // 5. Bottom navbar has Dịch vụ instead of Thông báo
      expect(find.byKey(const ValueKey('customer_nav_home')), findsOneWidget);
      expect(find.byKey(const ValueKey('customer_nav_orders')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('customer_nav_contact')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('customer_nav_services')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('customer_nav_notifications')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('customer_nav_profile')),
        findsOneWidget,
      );

      // 6. Scrolling down and tapping Giới thiệu về chúng tôi opens About Us & Workshop sheet
      await tester.drag(
        find.byKey(const ValueKey('customer_home_list_view')),
        const Offset(0, -240),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home_about_card')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home_about_sheet')), findsOneWidget);
      expect(find.text('Giới thiệu về Inverter Like New'), findsOneWidget);
    },
  );

  testWidgets(
    'When dynamic slider banners exist, AppBannerCarousel renders at the top above Dịch vụ nổi bật',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final apiClient = ApiClient(
        baseUrl: 'https://test.api',
        client: MockClient((request) async {
          if (request.url.path == '/api/v1/banners') {
            return http.Response(
              jsonEncode([
                {
                  'id': 'b-1',
                  'title': 'Ưu đãi bảo trì biến tần',
                  'subtitle': 'Giảm 20% tháng này',
                  'active': true,
                },
                {
                  'id': 'b-2',
                  'title': 'Kiểm tra miễn phí',
                  'subtitle': 'Hỗ trợ kỹ thuật 24/7',
                  'active': true,
                },
              ]),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/portal/repair-workflow/steps') {
            return http.Response(jsonEncode([]), 200);
          }
          return http.Response(jsonEncode({}), 200);
        }),
      );
      final auth = AuthProvider(apiClient: apiClient);
      final notifications = NotificationProvider(api: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: notifications),
            ChangeNotifierProvider(
              create: (_) => ChatProvider(
                api: apiClient,
                notificationProvider: notifications,
              ),
            ),
            ChangeNotifierProvider(create: (_) => NetworkProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: CustomerPortalMobilePage(
              isGuest: true,
              onLogout: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Slider carousel occupies the top banner slot above Dịch vụ nổi bật
      expect(find.byKey(const ValueKey('home_banner_carousel')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_hero_banner')), findsNothing);
      expect(find.text('Ưu đãi bảo trì biến tần'), findsOneWidget);

      final carouselRect = tester.getRect(
        find.byKey(const ValueKey('home_banner_carousel')),
      );
      final servicesHeaderRect = tester.getRect(find.text('Dịch vụ nổi bật'));
      expect(carouselRect.bottom, lessThan(servicesHeaderRect.top));
    },
  );

  testWidgets(
    'Guest accessing auth-required features consistently triggers Login/Register modal',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final apiClient = ApiClient(
        baseUrl: 'https://test.api',
        client: MockClient((request) async {
          if (request.url.path == '/api/v1/banners') {
            return http.Response(jsonEncode([]), 200);
          }
          if (request.url.path == '/api/v1/portal/repair-workflow/steps') {
            return http.Response(jsonEncode([]), 200);
          }
          return http.Response(jsonEncode({}), 200);
        }),
      );
      final auth = AuthProvider(apiClient: apiClient);
      final notifications = NotificationProvider(api: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: notifications),
            ChangeNotifierProvider(
              create: (_) => ChatProvider(
                api: apiClient,
                notificationProvider: notifications,
              ),
            ),
            ChangeNotifierProvider(create: (_) => NetworkProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: CustomerPortalMobilePage(
              isGuest: true,
              onLogout: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> expectAndDismissGuestModal() async {
        expect(
          find.byKey(const ValueKey('guest_login_required_sheet')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('guest_sheet_login_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('guest_sheet_register_btn')),
          findsOneWidget,
        );
        Navigator.of(
          tester.element(find.byKey(const ValueKey('guest_login_required_sheet'))),
        ).pop();
        await tester.pumpAndSettle();
      }

      // 1. Home header notification bell
      await tester.tap(
        find.byKey(const ValueKey('home_header_notification_button')),
      );
      await tester.pumpAndSettle();
      await expectAndDismissGuestModal();

      // 2. Service catalog tiles (Sửa chữa, Bảo trì, Bảo vệ thiết bị) open
      //    Chi tiết dịch vụ publicly without login; tapping "Đặt lịch ngay"
      //    triggers login/register modal. Tapping "Bảo hành điện tử" requires
      //    login directly because it displays the customer's active warranty devices.
      for (final tileKey in const [
        ValueKey('home_tile_create_order'),
        ValueKey('home_tile_services'),
        ValueKey('home_tile_protection'),
      ]) {
        await tester.tap(find.byKey(tileKey));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('customer_service_detail_page')),
          findsOneWidget,
        );
        expect(find.text('Chi tiết dịch vụ'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('guest_login_required_sheet')),
          findsNothing,
        );

        await tester.ensureVisible(
          find.byKey(const ValueKey('service_detail_book_btn')),
        );
        await tester.tap(find.byKey(const ValueKey('service_detail_book_btn')));
        await tester.pumpAndSettle();
        await expectAndDismissGuestModal();

        await tester.tap(find.byKey(const ValueKey('service_detail_back_btn')));
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byKey(const ValueKey('home_tile_warranty')));
      await tester.pumpAndSettle();
      await expectAndDismissGuestModal();

      // 3. Switch to Profile tab -> Thông tin cá nhân, Địa chỉ lắp đặt, Lịch sử dịch vụ
      await tester.tap(find.byKey(const ValueKey('customer_nav_profile')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('profile_edit_button')));
      await tester.pumpAndSettle();
      await expectAndDismissGuestModal();

      await tester.tap(find.byKey(const ValueKey('profile_address_row')));
      await tester.pumpAndSettle();
      await expectAndDismissGuestModal();

      await tester.tap(find.byKey(const ValueKey('profile_warranty_card')));
      await tester.pumpAndSettle();
      await expectAndDismissGuestModal();
    },
  );

  testWidgets(
    'About Us card and detail sheet render dynamic content from /api/v1/portal/support-info',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final apiClient = ApiClient(
        baseUrl: 'https://test.api',
        client: MockClient((request) async {
          if (request.url.path == '/api/v1/banners') {
            return http.Response(jsonEncode([]), 200);
          }
          if (request.url.path == '/api/v1/portal/repair-workflow/steps') {
            return http.Response(jsonEncode([]), 200);
          }
          if (request.url.path == '/api/v1/portal/support-info') {
            return http.Response(
              jsonEncode({
                'data': {
                  'workshopAddress': '99 Xa Lộ Hà Nội, TP. Thủ Đức',
                  'workingHours': '07:30 - 18:30 (T2 - T7)',
                  'aboutVisible': true,
                  'aboutSectionTitle': 'Về chúng tôi',
                  'aboutCardTitle': 'LikeNew Engineering',
                  'aboutSheetTitle': 'Hồ sơ năng lực LikeNew',
                  'aboutDescription':
                      'Chuyên gia sửa chữa biến tần năng lượng mặt trời toàn quốc.',
                  'aboutHighlights': [
                    'Đo kiểm bằng thiết bị chuẩn hãng',
                    'Bảo hành minh bạch điện tử',
                  ],
                  'aboutWorkshopName': 'Trung tâm Kỹ thuật Thủ Đức',
                  'aboutWebsiteUrl': 'https://likenew.vn',
                  'aboutEmail': 'contact@likenew.vn',
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(jsonEncode({}), 200);
        }),
      );
      final auth = AuthProvider(apiClient: apiClient);
      final notifications = NotificationProvider(api: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: notifications),
            ChangeNotifierProvider(
              create: (_) => ChatProvider(
                api: apiClient,
                notificationProvider: notifications,
              ),
            ),
            ChangeNotifierProvider(create: (_) => NetworkProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: CustomerPortalMobilePage(
              isGuest: true,
              onLogout: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Về chúng tôi'), findsOneWidget);
      expect(find.text('LikeNew Engineering'), findsOneWidget);
      expect(find.text('99 Xa Lộ Hà Nội, TP. Thủ Đức'), findsOneWidget);

      await tester.drag(
        find.byKey(const ValueKey('customer_home_list_view')),
        const Offset(0, -240),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home_about_card')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('home_about_sheet')), findsOneWidget);
      expect(find.text('Hồ sơ năng lực LikeNew'), findsOneWidget);
      expect(
        find.text(
          'Chuyên gia sửa chữa biến tần năng lượng mặt trời toàn quốc.',
        ),
        findsOneWidget,
      );
      expect(find.text('Đo kiểm bằng thiết bị chuẩn hãng'), findsOneWidget);
      expect(find.text('Bảo hành minh bạch điện tử'), findsOneWidget);
      expect(find.text('Trung tâm Kỹ thuật Thủ Đức'), findsOneWidget);
      expect(find.text('https://likenew.vn'), findsOneWidget);
      expect(find.text('contact@likenew.vn'), findsOneWidget);
    },
  );

  testWidgets(
    'About Us section hides on Home screen when aboutVisible is false',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final apiClient = ApiClient(
        baseUrl: 'https://test.api',
        client: MockClient((request) async {
          if (request.url.path == '/api/v1/banners') {
            return http.Response(jsonEncode([]), 200);
          }
          if (request.url.path == '/api/v1/portal/repair-workflow/steps') {
            return http.Response(jsonEncode([]), 200);
          }
          if (request.url.path == '/api/v1/portal/support-info') {
            return http.Response(
              jsonEncode({
                'data': {
                  'aboutVisible': false,
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(jsonEncode({}), 200);
        }),
      );
      final auth = AuthProvider(apiClient: apiClient);
      final notifications = NotificationProvider(api: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: notifications),
            ChangeNotifierProvider(
              create: (_) => ChatProvider(
                api: apiClient,
                notificationProvider: notifications,
              ),
            ),
            ChangeNotifierProvider(create: (_) => NetworkProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: CustomerPortalMobilePage(
              isGuest: true,
              onLogout: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('home_about_card')), findsNothing);
      expect(find.byKey(const ValueKey('home_about_learn_more')), findsNothing);
    },
  );

  testWidgets(
    'Electronic Warranty page lists active warranty devices from /api/v1/customer/warranties',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final apiClient = ApiClient(
        baseUrl: 'https://test.api',
        client: MockClient((request) async {
          if (request.url.path == '/api/v1/auth/login') {
            return http.Response(
              jsonEncode({
                'data': {
                  'accessToken': 'tok-w',
                  'refreshToken': 'ref-w',
                  'userInfo': {
                    'id': 'u-w',
                    'username': 'khach_bh',
                    'fullName': 'Anh Minh',
                    'role': 'CUSTOMER',
                  },
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/customer/warranties') {
            return http.Response(
              jsonEncode({
                'data': [
                  {
                    'deviceId': 'dev-1',
                    'orderId': 'ord-1',
                    'orderCode': 'RO-20261201-001',
                    'warrantyCode': 'BH-RO-20261201-001',
                    'deviceName': 'Biến tần Yaskawa A1000 15kW',
                    'deviceType': 'A1000',
                    'serialNumber': 'SN-YK-001',
                    'status': 'DELIVERED',
                    'statusLabel': 'Đã bàn giao',
                    'warrantyStartDate': '2026-12-01',
                    'warrantyExpiry': '2027-06-01',
                    'daysRemaining': 159,
                    'warrantyMonths': 6,
                    'warrantyPackageLabel': 'Bảo hành 6 tháng',
                  },
                  {
                    'deviceId': 'dev-2',
                    'orderId': 'ord-2',
                    'orderCode': 'RO-20261110-002',
                    'warrantyCode': 'BH-RO-20261110-002',
                    'deviceName': 'Biến tần ABB ACS580 22kW',
                    'deviceType': 'ACS580',
                    'serialNumber': 'SN-ABB-002',
                    'status': 'DELIVERED',
                    'statusLabel': 'Đã bàn giao',
                    'warrantyStartDate': '2026-07-10',
                    'warrantyExpiry': '2027-01-10',
                    'daysRemaining': 17,
                    'warrantyMonths': 6,
                    'warrantyPackageLabel': 'Bảo hành 6 tháng',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/customer/orders') {
            return http.Response(
              jsonEncode({'data': {'content': []}}),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/banners' ||
              request.url.path == '/api/v1/portal/repair-workflow/steps') {
            return http.Response(jsonEncode([]), 200);
          }
          return http.Response(jsonEncode({}), 200);
        }),
      );
      final auth = AuthProvider(apiClient: apiClient);
      await auth.login(username: 'khach_bh', password: '123456');
      final notifications = NotificationProvider(api: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: notifications),
            ChangeNotifierProvider(
              create: (_) => ChatProvider(
                api: apiClient,
                notificationProvider: notifications,
              ),
            ),
            ChangeNotifierProvider(create: (_) => NetworkProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: CustomerPortalMobilePage(onLogout: () async {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('home_tile_warranty')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('customer_warranty_page')), findsOneWidget);
      expect(find.text('Bảo hành điện tử'), findsOneWidget);
      expect(find.text('Máy của bạn còn bảo hành'), findsOneWidget);
      expect(find.text('2 máy còn bảo hành'), findsOneWidget);
      expect(find.text('1 máy sắp hết hạn (≤30 ngày)'), findsOneWidget);
      expect(find.text('Biến tần Yaskawa A1000 15kW'), findsOneWidget);
      expect(find.text('Biến tần ABB ACS580 22kW'), findsOneWidget);
      expect(find.text('Còn 159 ngày'), findsOneWidget);
      expect(find.text('Sắp hết hạn • Còn 17 ngày'), findsOneWidget);
      expect(find.text('S/N: SN-YK-001'), findsOneWidget);
    },
  );
}
