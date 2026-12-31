import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/app/theme_provider.dart';
import 'package:system_inverter_likenew/screens/customer_portal_mobile_page.dart';
import 'package:system_inverter_likenew/theme/app_colors.dart';
import 'package:system_inverter_likenew/widgets/navigation/soft_navy_header_background.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Mock secure storage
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
    } else if (methodCall.method == 'deleteAll') {
      mockSecureStorage.clear();
      return null;
    }
    return null;
  });

  testWidgets('CustomerPortalMobilePage renders app banner, profile partner info, search bar, filters and empty state', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': 'khachhangtest',
              'fullName': 'Cong Ty Tnhh Tu Dong Hoa Bien Tany',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({
            'content': [],
            'totalElements': 0,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/banners') {
        return http.Response(
          jsonEncode([
            {
              'id': 'b1',
              'badgeText': 'ƯU ĐÃI DỊCH VỤ',
              'title': 'Bảo trì biến tần định kỳ',
              'subtitle': 'Giảm 25% phí kiểm tra & vệ sinh công nghiệp',
              'buttonText': 'Đặt lịch ngay',
              'actionType': 'BOOKING',
              'isActive': true,
              'displayOrder': 1,
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/account-profile') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'customerName': 'Cong Ty Tnhh Tu Dong Hoa Bien Tany',
              'customerCode': 'KH-6f791dd82cd54f6ea4fd1bfe97860701',
              'contactName': 'Anh Bientan',
              'phone': '0988776655',
              'email': 'admin@autotech.vn',
              'username': 'khachhangtest',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);

    await auth.login(username: 'khachhangtest', password: 'password');

    bool loggedOut = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            onLogout: () async {
              loggedOut = true;
            },
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify synchronized Soft Navy Blue gradient AppBar with centered logo
    expect(find.byKey(const ValueKey('home_hero_header')), findsNothing);
    expect(find.byKey(const ValueKey('home_app_bar')), findsOneWidget);
    final homeAppBar = tester.widget<AppBar>(
      find.byKey(const ValueKey('home_app_bar')),
    );
    expect(homeAppBar.backgroundColor, Colors.transparent);
    expect(homeAppBar.foregroundColor, AppColors.headerForegroundLight);
    expect(homeAppBar.centerTitle, isTrue);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home_app_bar')),
        matching: find.byType(SoftNavyHeaderBackground),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('home_header_logo')), findsOneWidget);

    // Verify greeting below AppBar, 4 icon-only actions below greeting & above banner
    expect(find.byKey(const ValueKey('header_customer_name')), findsOneWidget);
    expect(find.text('Chào Cong Ty Tnhh Tu Dong Hoa Bien Tany,'), findsOneWidget);
    expect(find.text('Chúc bạn một ngày tốt lành'), findsOneWidget);
    expect(find.byKey(const ValueKey('header_customer_subtitle')), findsNothing);
    expect(find.text('Anh Bientan'), findsNothing);
    expect(find.text('0988 776 655'), findsNothing);
    expect(find.byKey(const ValueKey('header_warranty_button')), findsNothing);
    expect(find.byKey(const ValueKey('header_support_button')), findsNothing);
    expect(find.byKey(const ValueKey('header_settings_button')), findsNothing);
    expect(find.byKey(const ValueKey('home_support_cta_banner')), findsNothing);
    expect(find.text('Liên hệ kỹ thuật 24/7'), findsNothing);
    expect(find.text('Cần gửi thêm thiết bị sửa mới?'), findsNothing);

    expect(find.byKey(const ValueKey('home_feature_grid')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_tile_create_order')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_tile_services')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_tile_confirmations')), findsNothing);
    expect(find.byKey(const ValueKey('home_tile_warranty')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_tile_more_features')), findsOneWidget);
    final homeFeatureSvgs = tester
        .widgetList<SvgPicture>(
          find.descendant(
            of: find.byKey(const ValueKey('home_feature_grid')),
            matching: find.byType(SvgPicture),
          ),
        )
        .map((svg) => (svg.bytesLoader as SvgAssetLoader).assetName)
        .toList();
    expect(homeFeatureSvgs, [
      'assets/icons/tao_yeu_cau_sua_chua.svg',
      'assets/icons/dich_vu.svg',
      'assets/icons/chuc_nang_khac.svg',
    ]);
    expect(find.byKey(const ValueKey('home_banner_carousel')), findsOneWidget);

    final greetingRect = tester.getRect(
      find.byKey(const ValueKey('header_customer_name')),
    );
    final actionsRect = tester.getRect(
      find.byKey(const ValueKey('home_feature_grid')),
    );
    final bannerRect = tester.getRect(
      find.byKey(const ValueKey('home_banner_carousel')),
    );
    expect(greetingRect.bottom, lessThan(actionsRect.top));
    expect(actionsRect.bottom, lessThan(bannerRect.top));

    // Verify Plan A modules below Banner on Home screen
    expect(find.byKey(const ValueKey('home_overview_kpi_card')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_kpi_in_progress')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_kpi_pending_confirm')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_kpi_completed')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_action_required_section')), findsNothing);

    await tester.dragUntilVisible(
      find.byKey(const ValueKey('home_active_order_spotlight')),
      find.byType(ListView).first,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home_active_order_spotlight')), findsOneWidget);
    expect(find.text('Đơn mới nhất'), findsOneWidget);
    expect(find.text('Chưa có thiết bị đang sửa chữa'), findsOneWidget);

    await tester.dragUntilVisible(
      find.byKey(const ValueKey('home_workshop_quick_card')),
      find.byType(ListView).first,
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home_workshop_quick_card')), findsOneWidget);
    expect(find.text('Trung tâm kỹ thuật LikeNew'), findsOneWidget);
    expect(find.byKey(const ValueKey('home_workshop_directions_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_workshop_map_btn')), findsOneWidget);

    expect(find.byType(PopupMenuButton<String>), findsNothing);
    expect(find.byKey(const ValueKey('portal_notification_bell')), findsNothing);

    // Verify redesigned Bottom Navigation Bar
    expect(find.byKey(const ValueKey('customer_nav_home')), findsOneWidget);
    expect(find.text('Trang chủ'), findsOneWidget);
    expect(find.byKey(const ValueKey('customer_nav_orders')), findsOneWidget);
    expect(find.text('Đơn hàng'), findsOneWidget);
    expect(find.byKey(const ValueKey('customer_nav_feedback')), findsNothing);
    expect(find.text('Phản hồi'), findsNothing);
    expect(find.byKey(const ValueKey('customer_nav_contact')), findsOneWidget);
    expect(find.text('Liên hệ'), findsOneWidget);
    expect(find.text('Tạo đơn'), findsNothing);
    expect(find.byKey(const ValueKey('customer_nav_notifications')), findsOneWidget);
    expect(find.byKey(const ValueKey('customer_nav_profile')), findsOneWidget);

    // Verify Banner Management carousel replaces old VIP hero & metrics card
    expect(find.text('Bảo trì biến tần định kỳ'), findsOneWidget);
    expect(find.text('Đơn sửa chữa'), findsNothing);
    expect(find.text('Đang thực hiện'), findsNothing);
    expect(find.text('ĐỐI TÁC DOANH NGHIỆP'), findsNothing);
    expect(find.text('Chat Zalo Tiếp Nhận'), findsNothing);

    // Verify search bar and orders list are hidden on Home screen
    expect(find.byType(TextField), findsNothing);
    expect(find.byIcon(LucideIcons.qrCode), findsNothing);
    expect(find.text('Đơn hàng sửa chữa'), findsNothing);
    expect(find.text('Tất cả (0)'), findsNothing);
    expect(find.text('Chưa có đơn sửa chữa nào'), findsNothing);

    // Navigate to Đơn hàng tab (replacing Phản hồi on navbar) -> displays search bar, orders list & filters
    await tester.tap(find.byKey(const ValueKey('customer_nav_orders')));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Cần gửi thêm thiết bị sửa mới?'), findsNothing);

    expect(find.byKey(const ValueKey('page_header_title')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('page_header_title'))).data,
      'Đơn hàng',
    );
    expect(find.byKey(const ValueKey('customer_orders_list_view')), findsOneWidget);
    expect(find.text('Tất cả (0)'), findsOneWidget);
    expect(find.text('Đang xử lý (0)'), findsOneWidget);
    expect(find.text('Sẵn sàng nhận (0)'), findsOneWidget);

    // Verify Empty State inside Đơn hàng tab
    expect(find.text('Chưa có đơn sửa chữa nào'), findsOneWidget);
    expect(find.text('Liên hệ gửi máy mới'), findsOneWidget);

    // Navigate to redesigned Cá nhân page from bottom navbar
    await tester.tap(find.byKey(const ValueKey('customer_nav_profile')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('customer_profile_page')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile_settings_button')), findsOneWidget);
    expect(find.text('Khách hàng'), findsOneWidget);
    expect(find.text('Cong Ty Tnhh Tu Dong Hoa Bien Tany'), findsWidgets);
    expect(find.text('KH-6f791dd82cd54f6ea4fd1bfe97860701'), findsOneWidget);
    expect(find.text('Thông tin cá nhân'), findsOneWidget);
    expect(find.text('Địa chỉ lắp đặt'), findsOneWidget);
    expect(find.text('Lịch sử dịch vụ'), findsOneWidget);
    expect(find.text('Hỗ trợ & khiếu nại'), findsOneWidget);
    expect(find.text('Chính sách & Điều khoản'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('customer_profile_page')),
        matching: find.text('Liên hệ'),
      ),
      findsOneWidget,
    );
    expect(find.text('THÔNG TIN KHÁCH HÀNG'), findsNothing);
    expect(find.text('CÀI ĐẶT ỨNG DỤNG'), findsNothing);
    expect(find.text('BẢO MẬT & TÀI KHOẢN'), findsNothing);

    // Scroll to logout on dedicated profile page and confirm logout
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('profile_logout_row')),
      find.byKey(const ValueKey('customer_profile_page')),
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile_logout_row')));
    await tester.pumpAndSettle();

    // Confirm dialog
    expect(find.text('Đăng xuất tài khoản'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Đăng xuất'));
    await tester.pumpAndSettle();

    expect(loggedOut, isTrue);
  });

  testWidgets('CustomerPortalMobilePage displays order cards and opens detail sheet', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': 'khachhangtest',
              'fullName': 'Cong Ty Tnhh Tu Dong Hoa Bien Tany',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'ord-123',
                'orderCode': 'SC-2026-009',
                'deviceName': 'Schneider ATV310 7.5kW',
                'deviceType': 'Biến tần',
                'serialNumber': 'SN-SCH-99812',
                'description': 'Mất nguồn điều khiển',
                'status': 'PENDING',
                'deviceCount': 2,
                'receivedAt': '2026-10-18T08:30:00',
                'estimatedDone': '2026-10-22T17:00:00',
              }
            ],
            'totalElements': 1,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-123') {
        return http.Response(
          jsonEncode({
            'id': 'ord-123',
            'orderCode': 'SC-2026-009',
            'deviceName': 'Schneider ATV310 7.5kW',
            'deviceType': 'Biến tần',
            'status': 'PENDING',
            'receivedAt': '2026-10-18T08:30:00',
            'assignedTechnicianName': 'Lê Hoàng Nam',
            'devices': [
              {
                'deviceName': 'Schneider ATV310HD11N4E',
                'deviceType': 'Biến tần 3 pha',
                'serialNumber': 'SN-SCH-99812',
                'description': 'Nổ IGBT nhánh U, mất nguồn 24V',
                'status': 'CHECKING',
              }
            ],
            'updates': [
              {
                'title': 'Kiểm tra bo công suất',
                'message': 'Đã thay thế module IGBT và kích thử xung',
                'publishedAt': '2026-10-18T14:20:00',
              }
            ],
            'media': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: 'khachhangtest', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            onLogout: () async {},
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify order card is displayed with Vietnamese status and real DB fields
    expect(find.text('SC-2026-009'), findsOneWidget);
    expect(find.text('Schneider ATV310 7.5kW (Biến tần)'), findsOneWidget);
    expect(find.text('Đã tiếp nhận'), findsOneWidget);
    expect(find.text('PENDING'), findsNothing);
    expect(find.text('2 thiết bị'), findsOneWidget);

    // Tap on the order card to open detail sheet
    await tester.tap(find.text('SC-2026-009'));
    await tester.pumpAndSettle();

    // Verify detail sheet opened with real database data and no mock labels
    expect(find.text('Schneider ATV310HD11N4E (Biến tần 3 pha)'), findsOneWidget);
    expect(find.text('SN-SCH-99812'), findsWidgets);
    expect(find.text('Tình trạng: Nổ IGBT nhánh U, mất nguồn 24V'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Đã thay thế module IGBT và kích thử xung'),
      find.byType(ListView).last,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(find.text('Đã thay thế module IGBT và kích thử xung'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Kỹ thuật viên: Lê Hoàng Nam'),
      find.byType(ListView).last,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kỹ thuật viên: Lê Hoàng Nam'), findsOneWidget);
    expect(find.text('KTV. Nguyễn Văn An'), findsNothing);
    expect(find.text('Đã kiểm thử QC'), findsNothing);
    expect(find.text('Tải 100% OK'), findsNothing);
  });

  testWidgets('CustomerPortalMobilePage loads and displays dynamic support contact info', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': 'khachhangtest',
              'fullName': 'Cong Ty Tnhh Tu Dong Hoa Bien Tany',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({'content': [], 'totalElements': 0}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/support-info') {
        return http.Response(
          jsonEncode({
            'hotlineNumber': '0964 266 771',
            'hotlineLabel': 'Tổng đài kỹ thuật 24/7',
            'workingHours': '07:30 - 18:00',
            'workshopAddress': '123 Đường Công Nghệ Cao, TP.HCM',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: 'khachhangtest', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            onLogout: () async {},
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify dynamic Vietnamese label and single phone contact rendered inside Liên hệ sheet
    await tester.tap(find.byKey(const ValueKey('customer_nav_contact')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Tổng đài kỹ thuật 24/7: 0964 266 771'),
      findsOneWidget,
    );
  });

  testWidgets('CustomerPortalMobilePage loads and displays account profile in VIP card and opens profile dialog', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    String currentEmail = 'tuan@bientan.vn';
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': 'khachhangtest',
              'fullName': 'Công ty TNHH Biến Tần',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({'content': [], 'totalElements': 0}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/account-profile') {
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'userId': '10',
                'username': 'khachhangtest',
                'contactName': 'Nguyễn Văn Tuấn',
                'phone': '0987654321',
                'email': currentEmail,
                'avatarUrl': '',
                'customerId': 'cust-1',
                'customerCode': 'KH-TEST-01',
                'customerName': 'Công ty TNHH Biến Tần',
                'companyAddress': '123 Đường ABC, TP.HCM',
                'companyTaxCode': '0312345678',
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        } else if (request.method == 'PUT') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          currentEmail = body['email']?.toString() ?? currentEmail;
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'Cập nhật thành công',
              'data': {
                'userId': '10',
                'username': 'khachhangtest',
                'contactName': body['contactName'],
                'phone': body['phone'],
                'email': body['email'],
                'avatarUrl': '',
                'customerId': 'cust-1',
                'customerCode': 'KH-TEST-01',
                'customerName': 'Công ty TNHH Biến Tần',
                'companyAddress': '123 Đường ABC, TP.HCM',
                'companyTaxCode': '0312345678',
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: 'khachhangtest', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            onLogout: () async {},
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Open dedicated Cá nhân tab and tap 'Hồ sơ cá nhân'
    await tester.tap(find.byKey(const ValueKey('customer_nav_profile')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('profile_edit_button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('profile_edit_button')));
    await tester.pumpAndSettle();

    // Verify profile dialog opened with moved enterprise details
    expect(find.text('Thông tin tài khoản'), findsOneWidget);
    expect(find.text('ĐỐI TÁC DOANH NGHIỆP'), findsWidgets);
    await tester.ensureVisible(find.text('#KH-TEST-01').last);
    expect(find.text('#KH-TEST-01'), findsWidgets);
    expect(find.text('0312345678'), findsWidgets);
    expect(find.text('123 Đường ABC, TP.HCM'), findsWidgets);
    expect(find.text('Nguyễn Văn Tuấn'), findsWidgets);

    // Contact name and phone editing fields are hidden; shown read-only in info card
    expect(find.text('Tên người liên hệ *'), findsNothing);
    expect(find.text('Số điện thoại liên hệ'), findsNothing);
    expect(find.text('Địa chỉ thư điện tử'), findsNothing);
    expect(find.text('Đã xác minh'), findsNothing);
    expect(find.text('Email'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Nguyễn Văn Tuấn'), findsNothing);
    expect(find.text('Nguyễn Văn Tuấn'), findsWidgets);
    expect(find.text('0987 654 321'), findsWidgets);

    // Edit email only
    final emailField = find.widgetWithText(TextField, 'tuan@bientan.vn');
    expect(emailField, findsOneWidget);
    await tester.enterText(emailField, 'contact@bientan.vn');
    await tester.pumpAndSettle();

    // Save changes
    await tester.tap(find.widgetWithText(ElevatedButton, 'Lưu thay đổi'));
    await tester.pumpAndSettle();

    // Verify SnackBar and preserved read-only contact info when re-opening profile dialog
    expect(find.text('Cập nhật thông tin tài khoản thành công!'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('profile_edit_button')));
    await tester.pumpAndSettle();
    expect(find.text('Nguyễn Văn Tuấn'), findsWidgets);
    expect(find.text('contact@bientan.vn'), findsWidgets);
  });

  testWidgets('CustomerPortalMobilePage displays application logo, distinct status badges, and supports time/device filtering', (tester) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': 'khachhangtest',
              'fullName': 'Cong Ty Tnhh Tu Dong Hoa Bien Tany',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'ord-1',
                'orderCode': 'SC-2026-001',
                'deviceName': 'Biến tần Fuji Mega 15kW',
                'deviceType': 'Biến tần',
                'status': 'PENDING',
                'receivedAt': '2026-11-01T10:00:00',
              },
              {
                'id': 'ord-2',
                'orderCode': 'SC-2026-002',
                'deviceName': 'PLC Siemens S7-1200',
                'deviceType': 'PLC',
                'status': 'IN_PROGRESS',
                'receivedAt': '2026-10-15T09:00:00',
              },
              {
                'id': 'ord-3',
                'orderCode': 'SC-2026-003',
                'deviceName': 'Màn hình HMI Mitsubishi GOT2000',
                'deviceType': 'HMI',
                'status': 'DELIVERED',
                'receivedAt': '2026-09-01T08:00:00',
              },
            ],
            'totalElements': 3,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: 'khachhangtest', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            onLogout: () async {},
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // 1. Verify app logo in AppBar
    final logoFinder = find.byWidgetPredicate(
      (widget) => widget is Image && widget.image is AssetImage && (widget.image as AssetImage).assetName == 'assets/images/app_logo.png',
    );
    expect(logoFinder, findsOneWidget);

    // 2. Verify all 3 orders and their distinct status labels
    expect(find.text('SC-2026-001'), findsOneWidget);
    expect(find.text('SC-2026-002'), findsOneWidget);
    expect(find.text('SC-2026-003'), findsOneWidget);
    expect(find.text('Đã tiếp nhận'), findsOneWidget);
    expect(find.text('Đang tiến hành sửa chữa'), findsOneWidget);
    expect(find.text('Đã bàn giao cho khách'), findsOneWidget);

    // 3. Verify filter tabs counts
    expect(find.text('Tất cả (3)'), findsOneWidget);
    expect(find.text('Đang xử lý (2)'), findsOneWidget); // PENDING + IN_PROGRESS
    expect(find.text('Đã bàn giao (1)'), findsOneWidget);

    // 4. Test device type filtering
    await tester.ensureVisible(find.text('Loại máy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Loại máy'));
    await tester.pumpAndSettle();
    expect(find.text('Lọc theo thiết bị'), findsOneWidget);
    await tester.tap(find.text('PLC').last);
    await tester.pumpAndSettle();

    // Now only PLC order should be visible
    expect(find.text('SC-2026-002'), findsOneWidget);
    expect(find.text('SC-2026-001'), findsNothing);
    expect(find.text('SC-2026-003'), findsNothing);

    // 5. Reset filter
    expect(find.text('Xóa lọc'), findsOneWidget);
    await tester.ensureVisible(find.text('Xóa lọc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa lọc'));
    await tester.pumpAndSettle();

    // All orders restored
    expect(find.text('SC-2026-001'), findsOneWidget);
    expect(find.text('SC-2026-002'), findsOneWidget);
    expect(find.text('SC-2026-003'), findsOneWidget);
  });

  testWidgets('CustomerPortalMobilePage truncates long customer code and copies full code to clipboard', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': 'khachhangtest',
              'fullName': 'Cong Ty Tnhh Dien Cong Nghiep',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({'content': [], 'totalElements': 0}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/account-profile') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'userId': '10',
              'username': 'khachhangtest',
              'contactName': 'Kỹ sư trưởng',
              'phone': '0988776655',
              'customerId': 'cust-10',
              'customerCode': 'KH-0667c50aa720',
              'customerName': 'Cong Ty Tnhh Dien Cong Nghiep',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: 'khachhangtest', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            onLogout: () async {},
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Open dedicated Cá nhân page where customer code is prominently displayed
    await tester.tap(find.byKey(const ValueKey('customer_nav_profile')));
    await tester.pumpAndSettle();

    // Verify customer code (KH-0667c50aa720) is rendered and copyable
    expect(find.text('KH-0667c50aa720'), findsOneWidget);

    // Tap copy button on customer code
    await tester.tap(find.byKey(const ValueKey('profile_copy_customer_code')));
    await tester.pumpAndSettle();

    // Verify copy feedback snackbar shows full customer code
    expect(find.text('Đã sao chép mã khách hàng: #KH-0667c50aa720'), findsOneWidget);
  });

  testWidgets('CustomerPortalMobilePage stepper consistency, delivered completion time, and vertical timeline', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': 'khachhangtest',
              'fullName': 'Cong Ty Tnhh Tu Dong Hoa Bien Tany',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'ord-delivered-1',
                'orderCode': 'SC-2026-999',
                'deviceName': 'Biến tần Delta VFD-C2000',
                'deviceType': 'Biến tần',
                'status': 'DELIVERED',
                'receivedAt': '2026-10-10T08:00:00',
                'completedAt': '2026-10-12T14:00:00',
                'deliveredAt': '2026-10-13T16:30:00',
              },
            ],
            'totalElements': 1,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-delivered-1') {
        return http.Response(
          jsonEncode({
            'id': 'ord-delivered-1',
            'orderCode': 'SC-2026-999',
            'orderTitle': 'Biến tần Delta VFD-C2000',
            'status': 'DELIVERED',
            'receivedAt': '2026-10-10T08:00:00',
            'completedAt': '2026-10-12T14:00:00',
            'deliveredAt': '2026-10-13T16:30:00',
            'receivedByName': 'Nguyễn Thị Thu',
            'assignedTechnicianName': 'Trần Văn Hưng',
            'devices': [],
            'updates': [],
            'media': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: 'khachhangtest', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            onLogout: () async {},
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify 5-step stages on order card
    expect(find.text('Tiếp nhận'), findsWidgets);
    expect(find.text('Kiểm tra'), findsWidgets);
    expect(find.text('Sửa chữa'), findsWidgets);
    expect(find.text('Kiểm tra tải'), findsWidgets);
    expect(find.text('Bàn giao'), findsWidgets);
    expect(find.text('đã bàn giao'), findsOneWidget);

    // Tap order to open detail sheet
    await tester.tap(find.text('SC-2026-999'));
    await tester.pumpAndSettle();

    // Verify detail sheet 5-step stepper and delivery timestamp under 'Bàn giao'
    expect(find.text('Đã bàn giao cho khách'), findsWidgets);
    expect(find.text('16:30 13/10/2026'), findsWidgets);

    // Scroll to see technical timeline and empty media section
    await tester.ensureVisible(find.text('Tiếp nhận thiết bị tại xưởng'));
    await tester.pumpAndSettle();
    expect(find.text('Tiếp nhận thiết bị tại xưởng'), findsOneWidget);
    expect(find.text('Người tiếp nhận: Nguyễn Thị Thu'), findsOneWidget);

    await tester.ensureVisible(find.text('Kỹ thuật viên sẽ cập nhật ảnh sau khi đo kiểm'));
    await tester.pumpAndSettle();
    expect(find.text('Kỹ thuật viên sẽ cập nhật ảnh sau khi đo kiểm'), findsOneWidget);
    expect(find.text('Hình ảnh bo mạch, xung kích IGBT và tem kiểm định tải sẽ xuất hiện tại đây khi nghiệm thu.'), findsOneWidget);
  });

  testWidgets('CustomerPortalMobilePage opens dedicated Notifications page from navbar, supports unread filter, mark-all-read, header Warranty/Support pages, and App Settings', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    bool markedAllRead = false;

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': '0964384499',
              'fullName': 'Anh Long Nha Trang',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'ord-notif-1',
                'orderCode': 'SC-2026-088',
                'deviceName': 'Biến tần Delta VFD-E',
                'deviceType': 'Biến tần',
                'status': 'CHECKING',
                'confirmationStatus': 'PENDING_CUSTOMER',
                'receivedAt': '2026-12-01T08:00:00Z',
              },
              {
                'id': 'ord-notif-2',
                'orderCode': 'SC-2026-089',
                'deviceName': 'PLC Mitsubishi FX3U',
                'deviceType': 'PLC',
                'status': 'COMPLETED',
                'confirmationStatus': 'APPROVED',
                'receivedAt': '2026-11-29T08:00:00Z',
              },
            ],
            'totalElements': 2,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/notifications/unread-count') {
        return http.Response(
          jsonEncode({'data': {'unreadCount': markedAllRead ? 0 : 1}}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/notifications') {
        return http.Response(
          jsonEncode({
            'data': {
              'content': [
                {
                  'id': 'n-1',
                  'title': 'Báo giá đơn SC-2026-088 đã sẵn sàng',
                  'body': 'Vui lòng xem và xác nhận báo giá sửa chữa.',
                  'type': 'QUOTATION_SENT',
                  'refType': 'REPAIR_QUOTATION',
                  'refId': 'q-1',
                  'isRead': markedAllRead,
                  'createdAt': '2026-12-01T09:00:00Z',
                },
                {
                  'id': 'n-2',
                  'title': 'Đã tiếp nhận thiết bị',
                  'body': 'Xưởng đã tiếp nhận biến tần của bạn.',
                  'type': 'ORDER_CREATED',
                  'refType': 'REPAIR_ORDER',
                  'refId': 'ord-9',
                  'isRead': true,
                  'createdAt': '2026-11-30T09:00:00Z',
                },
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/notifications/read-all' && request.method == 'PUT') {
        markedAllRead = true;
        return http.Response(
          jsonEncode({'success': true}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    final themeProvider = ThemeProvider();
    await auth.login(username: '0964384499', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
        ],
        child: Consumer<ThemeProvider>(
          builder: (_, theme, _) => MaterialApp(
            themeMode: theme.themeMode,
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            home: CustomerPortalMobilePage(
              onLogout: () async {},
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Home hero displays greeting with customer name and hides phone badge & top-right header buttons
    expect(find.byKey(const ValueKey('header_customer_name')), findsOneWidget);
    expect(find.text('Chào Anh Long Nha Trang,'), findsOneWidget);
    expect(find.text('0964 384 499'), findsNothing);
    expect(find.byKey(const ValueKey('header_warranty_button')), findsNothing);
    expect(find.byKey(const ValueKey('header_support_button')), findsNothing);
    expect(find.byKey(const ValueKey('header_settings_button')), findsNothing);

    // Unread notification badge is shown on bottom navbar (NOT header)
    expect(find.byKey(const ValueKey('customer_nav_notification_badge')), findsOneWidget);
    expect(find.text('1'), findsWidgets);

    // Tap Warranty tile on Home -> opens dedicated Warranty page showing active warranty devices
    await tester.tap(find.byKey(const ValueKey('home_tile_warranty')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('customer_warranty_page')), findsOneWidget);
    expect(find.text('Bảo hành điện tử'), findsWidgets);
    expect(find.text('Máy của bạn còn bảo hành'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tap "Các tính năng khác" on Home -> opens All Features page containing all app features
    await tester.tap(find.byKey(const ValueKey('home_tile_more_features')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('customer_all_features_page')), findsOneWidget);
    expect(find.text('Tất cả tính năng'), findsOneWidget);
    expect(find.byKey(const ValueKey('all_features_tile_create_order')), findsOneWidget);
    expect(find.byKey(const ValueKey('all_features_tile_services')), findsOneWidget);
    expect(find.byKey(const ValueKey('all_features_tile_orders')), findsOneWidget);
    expect(find.byKey(const ValueKey('all_features_tile_confirmations')), findsOneWidget);
    expect(find.byKey(const ValueKey('all_features_tile_warranty')), findsOneWidget);
    expect(find.byKey(const ValueKey('all_features_tile_chat')), findsOneWidget);
    expect(find.byKey(const ValueKey('all_features_tile_direct_call')), findsOneWidget);
    expect(find.byKey(const ValueKey('all_features_tile_feedback')), findsOneWidget);
    expect(find.byKey(const ValueKey('all_features_tile_workshop')), findsOneWidget);

    // Open Workshop/Support page from All Features
    await tester.tap(find.byKey(const ValueKey('all_features_tile_workshop')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('customer_support_page')), findsOneWidget);
    expect(find.text('Hỗ trợ & Liên hệ'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Open Feedback page from All Features
    await tester.tap(find.byKey(const ValueKey('home_tile_more_features')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('all_features_tile_feedback')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('customer_feedback_page')), findsOneWidget);
    expect(find.text('Phản hồi'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tap Orders tab -> Header shows centered 'Đơn hàng' only
    await tester.tap(find.byKey(const ValueKey('customer_nav_orders')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('page_header_title'))).data,
      'Đơn hàng',
    );
    expect(find.byKey(const ValueKey('header_warranty_button')), findsNothing);

    // Tap Notifications tab in bottom navbar -> Header shows centered 'Thông báo' only
    await tester.tap(find.byKey(const ValueKey('customer_nav_notifications')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('page_header_title'))).data,
      'Thông báo',
    );
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.centerTitle, isTrue);
    expect(appBar.actions, isNull);

    // Dedicated Notifications page shows Confirmation, Orders, and Updates (Order Statuses section hidden)
    expect(find.byKey(const ValueKey('customer_notifications_page')), findsOneWidget);
    expect(find.byKey(const ValueKey('notif_section_confirmations')), findsOneWidget);
    expect(find.byKey(const ValueKey('notif_section_order_statuses')), findsNothing);
    expect(find.byKey(const ValueKey('notifications_filter_status')), findsNothing);
    expect(find.text('SC-2026-088'), findsWidgets);
    expect(find.text('Chờ xác nhận'), findsOneWidget);
    expect(find.text('1 thông báo chưa đọc'), findsOneWidget);

    // Filter to 'Xác nhận đơn hàng' -> shows ONLY confirmations (updates are in their own category)
    await tester.tap(find.byKey(const ValueKey('notifications_filter_confirmation')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notif_section_confirmations')), findsOneWidget);
    expect(find.byKey(const ValueKey('notif_section_updates')), findsNothing);
    expect(find.text('SC-2026-088'), findsOneWidget);

    // Filter to dedicated 'Thông báo cập nhật' category
    await tester.ensureVisible(find.byKey(const ValueKey('notifications_filter_updates')));
    await tester.tap(find.byKey(const ValueKey('notifications_filter_updates')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notif_section_updates')), findsOneWidget);
    expect(find.byKey(const ValueKey('notif_section_confirmations')), findsNothing);
    expect(find.byKey(const ValueKey('notif_section_orders')), findsNothing);
    expect(find.text('Báo giá đơn SC-2026-088 đã sẵn sàng'), findsOneWidget);
    expect(find.text('Đã tiếp nhận thiết bị'), findsOneWidget);

    // Filter to unread only
    await tester.ensureVisible(find.byKey(const ValueKey('notifications_filter_unread')));
    await tester.tap(find.byKey(const ValueKey('notifications_filter_unread')));
    await tester.pumpAndSettle();
    expect(find.text('Báo giá đơn SC-2026-088 đã sẵn sàng'), findsOneWidget);
    expect(find.text('Đã tiếp nhận thiết bị'), findsNothing);

    // Mark all read
    await tester.tap(find.byKey(const ValueKey('notifications_mark_all_read_btn')));
    await tester.pumpAndSettle();
    expect(markedAllRead, isTrue);
    expect(find.byKey(const ValueKey('customer_nav_notification_badge')), findsNothing);
    expect(find.text('Không có thông báo chưa đọc'), findsOneWidget);

    // Return to Home tab -> open All Features -> tap Settings -> jumps to Cá nhân & toggles dark mode
    await tester.tap(find.byKey(const ValueKey('customer_nav_home')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home_tile_more_features')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('all_features_tile_settings')),
      find.byType(ListView).last,
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('all_features_tile_settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('customer_profile_page')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile_settings_sheet')), findsOneWidget);
    expect(find.text('Giao diện ứng dụng'), findsOneWidget);
    expect(themeProvider.themeMode, ThemeMode.system);
    expect(themeProvider.isSystem, isTrue);

    // Switch to Dark mode inside settings bottom sheet
    await tester.tap(find.byKey(const ValueKey('customer_theme_mode_dark')));
    await tester.pumpAndSettle();
    expect(themeProvider.themeMode, ThemeMode.dark);
    expect(themeProvider.isDark, isTrue);

    // Dismiss settings sheet before switching tabs
    Navigator.of(
      tester.element(find.byKey(const ValueKey('profile_settings_sheet'))),
    ).pop();
    await tester.pumpAndSettle();

    // Verify Home "Xác nhận đơn" action card uses high-contrast brandCyan in dark mode
    await tester.tap(find.byKey(const ValueKey('customer_nav_home')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('home_action_required_section')),
      find.byType(ListView).first,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    final confirmCtaText = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('home_action_required_section')),
        matching: find.text('Xác nhận'),
      ),
    );
    expect(confirmCtaText.style?.color, AppColors.brandCyan);

    // Return to Profile -> open settings gear -> switch to Light, then System
    await tester.tap(find.byKey(const ValueKey('customer_nav_profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile_settings_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('customer_theme_mode_light')));
    await tester.pumpAndSettle();
    expect(themeProvider.themeMode, ThemeMode.light);

    await tester.tap(find.byKey(const ValueKey('customer_theme_mode_system')));
    await tester.pumpAndSettle();
    expect(themeProvider.themeMode, ThemeMode.system);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(() => tester.platformDispatcher.clearPlatformBrightnessTestValue());
    await tester.pumpAndSettle();
    expect(
      find.text('Theo cài đặt máy (hiện tại: Nền tối)'),
      findsOneWidget,
    );
  });

  testWidgets('CustomerPortalMobilePage profile email uses backend email and never falls back to username', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': '0964384499',
              'fullName': 'Anh Long Nha Trang',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({'content': [], 'totalElements': 0}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/account-profile') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'userId': '10',
              'username': '0964384499',
              'contactName': 'Anh Long Nha Trang',
              'phone': '0964384499',
              'email': null,
              'avatarUrl': '',
              'customerId': 'cust-1',
              'customerCode': 'KH-001',
              'customerName': 'Anh Long Nha Trang',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: '0964384499', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            onLogout: () async {},
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('customer_nav_profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile_edit_button')));
    await tester.pumpAndSettle();

    // Email TextField must be empty when backend returns null (not username '0964384499')
    expect(find.widgetWithText(TextField, '0964384499'), findsNothing);
    final emailField = tester.widget<TextField>(find.widgetWithText(TextField, 'Email'));
    expect(emailField.controller?.text, isEmpty);
  });

  testWidgets('CustomerPortalMobilePage detail stepper nodes stay horizontally aligned when receivedDate is shown', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': '0964384499',
              'fullName': 'Anh Long Nha Trang',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'ord-align-1',
                'orderCode': 'RO-20261106-005',
                'deviceName': 'Huawei 110ktl-m0',
                'deviceType': 'Biến tần',
                'serialNumber': '6T19B9071495',
                'status': 'CHECKING',
                'deviceCount': 1,
                'receivedAt': '2026-11-06T08:30:00',
              }
            ],
            'totalElements': 1,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-align-1') {
        return http.Response(
          jsonEncode({
            'id': 'ord-align-1',
            'orderCode': 'RO-20261106-005',
            'deviceName': 'Huawei 110ktl-m0',
            'deviceType': 'Biến tần',
            'status': 'CHECKING',
            'receivedAt': '2026-11-06T08:30:00',
            'devices': [],
            'updates': [],
            'media': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: '0964384499', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            onLogout: () async {},
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -350));
    await tester.pumpAndSettle();

    await tester.tap(find.text('RO-20261106-005'));
    await tester.pumpAndSettle();

    expect(find.text('Bước 2/5'), findsOneWidget);

    final stepperColumn = find.ancestor(of: find.text('Bước 2/5'), matching: find.byType(Column)).first;
    expect(find.descendant(of: stepperColumn, matching: find.text('06/11/2026')), findsOneWidget);
    final avatarFinders = find.descendant(of: stepperColumn, matching: find.byType(CircleAvatar));
    expect(avatarFinders, findsNWidgets(5));

    final ys = List.generate(5, (i) => tester.getCenter(avatarFinders.at(i)).dy);
    for (var i = 1; i < ys.length; i++) {
      expect(ys[i], closeTo(ys[0], 0.01));
    }
  });

  testWidgets('Order detail places confirm button above contact and completes approve + payment proof flow', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    String? confirmedAction;
    int? confirmedWarranty;
    bool uploadedProof = false;
    final List<String> clipboardWrites = [];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map?;
        final text = args?['text']?.toString();
        if (text != null) {
          clipboardWrites.add(text);
        }
      }
      return null;
    });

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'fake-jwt-token',
            'refreshToken': 'fake-refresh-token',
            'userInfo': {
              'id': 'u1',
              'username': '0964384499',
              'fullName': 'A. Quang',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/account-profile' ||
          request.url.path == '/api/v1/customer/me') {
        return http.Response(
          jsonEncode({
            'fullName': 'A. Quang',
            'contactName': 'A. Quang',
            'phone': '0964384499',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/support-info') {
        return http.Response(
          jsonEncode({'hotlineNumber': '0964266771'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'ord-confirm-1',
                'orderCode': 'RO-20261106-005',
                'deviceName': 'Huawei 110ktl-m0',
                'deviceType': 'Biến tần',
                'serialNumber': '6T19B9071495',
                'status': 'CHECKED',
                'receivedAt': '2026-11-06T08:30:00',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-confirm-1') {
        return http.Response(
          jsonEncode({
            'id': 'ord-confirm-1',
            'orderCode': 'RO-20261106-005',
            'deviceName': 'Huawei 110ktl-m0',
            'deviceType': 'Biến tần',
            'serialNumber': '6T19B9071495',
            'customerName': 'A. Quang',
            'status': 'CHECKED',
            'receivedAt': '2026-11-06T08:30:00',
            'devices': [],
            'updates': [],
            'media': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-confirm-1/confirmation') {
        return http.Response(
          jsonEncode({
            'data': {
              'orderId': 'ord-confirm-1',
              'confirmationStatus': 'PENDING_CUSTOMER',
              'warrantyMonths': 6,
              'warrantyExtraFee': 0,
              'baseAmount': 4850000,
              'totalAmount': 4850000,
              'diagnosisTags': ['Hỏng công suất vào/ra', 'Cháy relay đóng ngắt'],
              'quoteItems': [
                {'label': 'Thay thế Module Công suất (IGBT x2)', 'amount': 3200000},
                {'label': 'Cụm Relay cao tần + Phục hồi mạch DC', 'amount': 950000},
                {'label': 'Công kỹ thuật & Kiểm tra tải xưởng', 'amount': 700000},
              ],
              'bankName': 'MB Bank (Quân Đội)',
              'bankCode': 'MB',
              'accountNumber': '9964266771',
              'accountHolder': 'CONG TY TNHH KY THUAT CONG NGHE',
              'transferContent': 'RO-20261106-005 - 6T19B9071495',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-confirm-1/confirm') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        confirmedAction = payload['action']?.toString();
        confirmedWarranty = payload['warrantyMonths'] as int?;
        final extra = confirmedWarranty == 12 ? 500000 : 0;
        return http.Response(
          jsonEncode({
            'data': {
              'orderId': 'ord-confirm-1',
              'confirmationStatus': 'APPROVED',
              'warrantyMonths': confirmedWarranty ?? 6,
              'warrantyExtraFee': extra,
              'baseAmount': 4850000,
              'totalAmount': 4850000 + extra,
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-confirm-1/payment-proof') {
        uploadedProof = true;
        return http.Response(
          jsonEncode({
            'data': {
              'orderId': 'ord-confirm-1',
              'confirmationStatus': 'PAYMENT_SUBMITTED',
              'warrantyMonths': 12,
              'warrantyExtraFee': 500000,
              'baseAmount': 4850000,
              'totalAmount': 5350000,
              'paymentProofFileName': 'Bien-lai-MB.png',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final fakePicker = _FakeProofImagePicker();
    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: '0964384499', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            onLogout: () async {},
            imagePicker: fakePicker,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('customer_nav_orders')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('RO-20261106-005'),
      find.byKey(const ValueKey('customer_orders_list_view')),
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('RO-20261106-005'));
    await tester.pumpAndSettle();

    final confirmBtnFinder = find.byKey(const ValueKey('order_confirm_button'));
    final contactBtnFinder = find.byKey(const ValueKey('order_contact_button'));
    expect(confirmBtnFinder, findsOneWidget);
    expect(contactBtnFinder, findsOneWidget);

    // Button "Xác nhận đơn hàng" must be positioned above "Liên hệ kỹ thuật"
    final confirmRect = tester.getRect(confirmBtnFinder);
    final contactRect = tester.getRect(contactBtnFinder);
    expect(confirmRect.bottom, lessThan(contactRect.top));

    await tester.tap(confirmBtnFinder);
    await tester.pumpAndSettle();

    // Screen 1: Báo giá & Xác nhận dịch vụ
    expect(find.text('Báo giá & Xác nhận dịch vụ'), findsOneWidget);
    expect(find.text('Hỏng công suất vào/ra'), findsOneWidget);
    expect(find.byKey(const ValueKey('quote_final_total_text')), findsOneWidget);
    expect(find.text('4.850.000 đ'), findsNWidgets(2)); // subtotal + final total

    // Switch warranty to 1 year (+500.000 đ) and verify live total update
    final warranty12Finder = find.byKey(const ValueKey('warranty_option_12m'));
    await tester.ensureVisible(warranty12Finder);
    await tester.pumpAndSettle();
    await tester.tap(warranty12Finder);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('quote_final_total_text')));
    await tester.pumpAndSettle();
    expect(find.text('5.350.000 đ'), findsOneWidget);

    // Approve & proceed to Screen 2
    await tester.tap(find.byKey(const ValueKey('quote_approve_btn')));
    await tester.pumpAndSettle();

    expect(confirmedAction, 'APPROVE');
    expect(confirmedWarranty, 12);
    expect(find.text('Xác nhận & Thanh toán đơn hàng'), findsOneWidget);
    expect(find.text('5.350.000'), findsOneWidget);
    expect(find.text('MB Bank (Quân Đội)'), findsOneWidget);

    // Copy bank account number
    await tester.ensureVisible(find.byKey(const ValueKey('copy_account_number_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('copy_account_number_btn')));
    await tester.pump();
    expect(clipboardWrites, contains('9964266771'));

    // Attempting submit without selecting proof shows validation error
    await tester.tap(find.byKey(const ValueKey('submit_payment_proof_btn')));
    await tester.pumpAndSettle();
    expect(uploadedProof, isFalse);
    expect(find.textContaining('chứng từ'), findsWidgets);

    // Pick receipt image, verify preview & remove toggle, then pick again and submit
    final pickBtn = find.byKey(const ValueKey('pick_proof_gallery_btn'));
    await tester.ensureVisible(pickBtn);
    await tester.tap(pickBtn);
    await tester.pumpAndSettle();
    expect(find.text('Bien-lai-MB.png'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('remove_proof_btn')));
    await tester.tap(find.byKey(const ValueKey('remove_proof_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Bien-lai-MB.png'), findsNothing);

    await tester.ensureVisible(pickBtn);
    await tester.tap(pickBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('submit_payment_proof_btn')));
    await tester.pumpAndSettle();
    expect(uploadedProof, isTrue);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('Order confirmation modal supports rejecting quotation with reason', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    String? rejectedAction;
    String? rejectedReason;

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'fake-jwt-token',
            'refreshToken': 'fake-refresh-token',
            'userInfo': {
              'id': 'u1',
              'username': '0964384499',
              'fullName': 'A. Quang',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/account-profile' ||
          request.url.path == '/api/v1/customer/me') {
        return http.Response(
          jsonEncode({'fullName': 'A. Quang', 'contactName': 'A. Quang', 'phone': '0964384499'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/support-info') {
        return http.Response(
          jsonEncode({'hotlineNumber': '0964266771'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'ord-rej-1',
                'orderCode': 'RO-20261106-009',
                'deviceName': 'ABB ACS580',
                'status': 'CHECKED',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-rej-1') {
        return http.Response(
          jsonEncode({
            'id': 'ord-rej-1',
            'orderCode': 'RO-20261106-009',
            'deviceName': 'ABB ACS580',
            'status': 'CHECKED',
            'devices': [],
            'updates': [],
            'media': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-rej-1/confirmation') {
        return http.Response(
          jsonEncode({
            'data': {
              'orderId': 'ord-rej-1',
              'confirmationStatus': 'PENDING_CUSTOMER',
              'warrantyMonths': 6,
              'baseAmount': 2100000,
              'totalAmount': 2100000,
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-rej-1/confirm') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        rejectedAction = payload['action']?.toString();
        rejectedReason = payload['rejectionReason']?.toString();
        return http.Response(
          jsonEncode({
            'data': {
              'orderId': 'ord-rej-1',
              'confirmationStatus': 'REJECTED',
              'rejectionReason': rejectedReason,
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: '0964384499', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(onLogout: () async {}),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('customer_nav_orders')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('RO-20261106-009'),
      find.byKey(const ValueKey('customer_orders_list_view')),
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('RO-20261106-009'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('order_confirm_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('quote_reject_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Từ chối báo giá sửa chữa?'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Chi phí chưa phù hợp');
    await tester.tap(find.text('Xác nhận từ chối'));
    await tester.pumpAndSettle();

    expect(rejectedAction, 'REJECT');
    expect(rejectedReason, 'Chi phí chưa phù hợp');
  });

  testWidgets('CustomerPortalMobilePage shows pending confirmation warning only on unconfirmed active orders', (tester) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '10',
              'username': '0964384499',
              'fullName': 'Cong Ty Test',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'ord-pending-1',
                'orderCode': 'RO-WARN-001',
                'deviceName': 'Biến tần Delta VFD',
                'status': 'CHECKING',
                'confirmationStatus': 'PENDING_CUSTOMER',
              },
              {
                'id': 'ord-approved-1',
                'orderCode': 'RO-OK-002',
                'deviceName': 'Biến tần Yaskawa A1000',
                'status': 'IN_PROGRESS',
                'confirmationStatus': 'APPROVED',
              },
              {
                'id': 'ord-delivered-1',
                'orderCode': 'RO-DEL-003',
                'deviceName': 'PLC Siemens S7',
                'status': 'DELIVERED',
                'confirmationStatus': 'PENDING_CUSTOMER',
              },
            ],
            'totalElements': 3,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: '0964384499', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(onLogout: () async {}),
        ),
      ),
    );

    await tester.pumpAndSettle();
    // Full order list warning badge is hidden on Home, while Plan A Action Required + Active Order Spotlight are shown
    expect(find.text('Cảnh báo: Chờ xác nhận'), findsNothing);
    expect(find.byKey(const ValueKey('home_overview_kpi_card')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_action_required_section')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home_action_required_section')),
        matching: find.text('Xác nhận đơn'),
      ),
      findsOneWidget,
    );
    expect(find.text('Xác nhận đơn RO-WARN-001'), findsOneWidget);
    expect(find.byKey(const ValueKey('home_active_order_spotlight')), findsOneWidget);
    // Navigate to Đơn hàng tab to inspect order warning badge
    await tester.tap(find.byKey(const ValueKey('customer_nav_orders')));
    await tester.pumpAndSettle();
    expect(find.text('Cảnh báo: Chờ xác nhận'), findsOneWidget);
  });

  testWidgets('Center Liên hệ navbar opens 2 options (Chat & Liên hệ trực tiếp) and supports in-app chat', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final List<Map<String, dynamic>> sentMessages = [];
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': 'cust-user-1',
              'username': 'khachhangchat',
              'fullName': 'Cong Ty ABC',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({'content': [], 'totalElements': 0}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/support-chat') {
        return http.Response(
          jsonEncode({
            'id': 'conv-support-1',
            'type': 'GROUP',
            'name': 'Hỗ trợ • Cong Ty ABC',
            'members': [],
            'unreadCount': 0,
            'createdAt': '2026-12-02T08:00:00Z',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/support-chat/messages' &&
          request.method == 'GET') {
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'msg-1',
                'conversationId': 'conv-support-1',
                'sender': {
                  'id': 'staff-1',
                  'fullName': 'KTV Minh',
                  'avatarUrl': null,
                },
                'content': 'Chào anh, kỹ thuật LikeNew có thể hỗ trợ gì ạ?',
                'mediaUrl': null,
                'messageType': 'TEXT',
                'sentAt': '2026-12-02T08:01:00Z',
                'readByUserIds': ['staff-1'],
              },
            ],
            'last': true,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/support-chat/messages' &&
          request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        sentMessages.add(body);
        return http.Response(
          jsonEncode({
            'id': 'msg-2',
            'conversationId': 'conv-support-1',
            'sender': {
              'id': 'cust-user-1',
              'fullName': 'Cong Ty ABC',
              'avatarUrl': null,
            },
            'content': body['content'],
            'mediaUrl': null,
            'messageType': 'TEXT',
            'sentAt': '2026-12-02T08:02:00Z',
            'readByUserIds': ['cust-user-1'],
          }),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/support-chat/read') {
        return http.Response(
          jsonEncode({'success': true}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: 'khachhangchat', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(onLogout: () async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap center "Liên hệ" button
    await tester.tap(find.byKey(const ValueKey('customer_nav_contact')));
    await tester.pumpAndSettle();

    // Verify bottom sheet displays both "Chat" and "Liên hệ trực tiếp"
    expect(
      find.byKey(const ValueKey('customer_contact_options_sheet')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('contact_option_chat')), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('contact_option_direct_call')),
      findsOneWidget,
    );
    expect(find.text('Liên hệ trực tiếp'), findsOneWidget);

    // Tap "Chat" to open Chat hỗ trợ Hub first
    await tester.tap(find.byKey(const ValueKey('contact_option_chat')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('customer_support_chat_hub_page')),
      findsOneWidget,
    );
    expect(find.text('Chat hỗ trợ'), findsOneWidget);
    expect(find.text('Tạo cuộc trò chuyện mới'), findsOneWidget);
    expect(find.text('Lịch sử trò chuyện'), findsOneWidget);

    // Tap "Chat ngay" CTA on the Hero Banner to enter the chat room
    await tester.tap(find.byKey(const ValueKey('support_hub_chat_now_button')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('customer_support_chat_page')),
      findsOneWidget,
    );
    expect(find.text('Hỗ trợ Inverter Like New'), findsOneWidget);
    expect(find.text('Trực tuyến'), findsOneWidget);
    expect(
      find.text('Chào anh, kỹ thuật LikeNew có thể hỗ trợ gì ạ?'),
      findsOneWidget,
    );

    // Send a message from the customer
    await tester.enterText(
      find.byKey(const ValueKey('support_chat_input')),
      'Kiểm tra giúp mình biến tần ATV310 nhé',
    );
    await tester.tap(find.byKey(const ValueKey('support_chat_send_button')));
    await tester.pumpAndSettle();

    expect(sentMessages.length, 1);
    expect(sentMessages.first['content'], 'Kiểm tra giúp mình biến tần ATV310 nhé');
    expect(
      find.text('Kiểm tra giúp mình biến tần ATV310 nhé'),
      findsOneWidget,
    );
  });

  testWidgets('CustomerPortalMobilePage opens Đặt dịch vụ page with 4 services and submits booking request', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    Map<String, dynamic>? submittedPayload;

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': 'cust-user-2',
              'username': 'khachhangdv',
              'fullName': 'Cong Ty Solar & Inverter',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({'content': [], 'totalElements': 0}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/account-profile') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'customerName': 'Cong Ty Solar & Inverter',
              'companyAddress': 'KCN VSIP II, Bình Dương',
              'phone': '0912345678',
              'username': 'khachhangdv',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/service-requests' &&
          request.method == 'POST') {
        submittedPayload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 'req-dv-1',
            'requestCode': 'REQ-DV-2026-01',
          }),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: 'khachhangdv', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(onLogout: () async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Home has "Dịch vụ" instead of "Xác nhận đơn"
    expect(find.byKey(const ValueKey('home_tile_services')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_tile_confirmations')), findsNothing);

    // Open "Đặt dịch vụ" page from Home
    await tester.tap(find.byKey(const ValueKey('home_tile_services')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('customer_service_booking_page')),
      findsOneWidget,
    );
    expect(find.text('Đặt dịch vụ'), findsOneWidget);

    // Verify all 4 requested services are displayed
    expect(find.text('Sửa chữa biến tần chuyên sâu'), findsOneWidget);
    expect(
      find.text('Lắp đặt hệ thống năng lượng mặt trời'),
      findsOneWidget,
    );
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('service_card_onsite_maintenance')),
      find.byType(ListView).first,
      const Offset(0, -220),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dịch vụ bảo dưỡng tận nơi'), findsOneWidget);

    await tester.dragUntilVisible(
      find.byKey(const ValueKey('service_card_solar_om')),
      find.byType(ListView).first,
      const Offset(0, -220),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Vận hành bảo trì hệ thống năng lượng mặt trời'),
      findsOneWidget,
    );

    // Scroll back up and book "Lắp đặt hệ thống năng lượng mặt trời"
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('service_card_solar_install_book_btn')),
      find.byType(ListView).first,
      const Offset(0, 260),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('service_card_solar_install_book_btn')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('service_booking_sheet')), findsOneWidget);
    expect(
      find.widgetWithText(TextField, 'KCN VSIP II, Bình Dương'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('service_booking_scope_input')),
      'Hệ thống áp mái 100kWp',
    );
    await tester.enterText(
      find.byKey(const ValueKey('service_booking_notes_input')),
      'Cần khảo sát mái tôn nhà xưởng trong tuần này',
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('service_booking_submit_btn')),
    );
    await tester.tap(find.byKey(const ValueKey('service_booking_submit_btn')));
    await tester.pumpAndSettle();

    expect(submittedPayload, isNotNull);
    expect(submittedPayload!['serviceCode'], 'solar_install');
    expect(
      submittedPayload!['serviceTitle'],
      'Lắp đặt hệ thống năng lượng mặt trời',
    );
    expect(submittedPayload!['equipmentScope'], 'Hệ thống áp mái 100kWp');
    expect(submittedPayload!['serviceAddress'], 'KCN VSIP II, Bình Dương');
    expect(
      submittedPayload!['notes'],
      'Cần khảo sát mái tôn nhà xưởng trong tuần này',
    );
    expect(submittedPayload!['preferredSchedule'], isNotEmpty);

    expect(
      find.byKey(const ValueKey('service_booking_success_dialog')),
      findsOneWidget,
    );
    expect(find.text('REQ-DV-2026-01'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Đóng'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Open All Features -> both "Xác nhận đơn hàng" & "Đặt dịch vụ" exist, and tapping "Đặt dịch vụ" opens booking page
    await tester.tap(find.byKey(const ValueKey('home_tile_more_features')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('all_features_tile_confirmations')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('all_features_tile_services')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('all_features_tile_services')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('customer_service_booking_page')),
      findsOneWidget,
    );
  });

  testWidgets('CustomerPortalMobilePage allows rating completed and delivered orders on card and detail sheet', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final List<Map<String, dynamic>> submittedRatings = [];

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': 'cust-rate-1',
              'username': 'khachhangrate',
              'fullName': 'Cong Ty Danh Gia',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'ord-comp-1',
                'orderCode': 'SC-DONE-01',
                'deviceName': 'Biến tần Yaskawa A1000 15kW',
                'deviceType': 'Biến tần',
                'status': 'COMPLETED',
                'receivedAt': '2026-11-20T08:00:00Z',
                'completedAt': '2026-11-22T15:00:00Z',
              },
              {
                'id': 'ord-del-2',
                'orderCode': 'SC-DEL-02',
                'deviceName': 'Biến tần Fuji Mega 22kW',
                'deviceType': 'Biến tần',
                'status': 'DELIVERED',
                'receivedAt': '2026-11-10T08:00:00Z',
                'completedAt': '2026-11-12T15:00:00Z',
                'deliveredAt': '2026-11-13T10:00:00Z',
              },
              {
                'id': 'ord-prog-3',
                'orderCode': 'SC-WIP-03',
                'deviceName': 'PLC Siemens S7-1200',
                'deviceType': 'PLC',
                'status': 'IN_PROGRESS',
                'receivedAt': '2026-12-01T08:00:00Z',
              },
            ],
            'totalElements': 3,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-del-2') {
        return http.Response(
          jsonEncode({
            'id': 'ord-del-2',
            'orderCode': 'SC-DEL-02',
            'orderTitle': 'Biến tần Fuji Mega 22kW',
            'status': 'DELIVERED',
            'receivedAt': '2026-11-10T08:00:00Z',
            'completedAt': '2026-11-12T15:00:00Z',
            'deliveredAt': '2026-11-13T10:00:00Z',
            'devices': [],
            'updates': [],
            'media': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders/ord-prog-3') {
        return http.Response(
          jsonEncode({
            'id': 'ord-prog-3',
            'orderCode': 'SC-WIP-03',
            'orderTitle': 'PLC Siemens S7-1200',
            'status': 'IN_PROGRESS',
            'receivedAt': '2026-12-01T08:00:00Z',
            'devices': [],
            'updates': [],
            'media': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/feedbacks' &&
          request.method == 'GET') {
        return http.Response(
          jsonEncode({'content': submittedRatings}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/feedbacks' &&
          request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final created = {
          'id': 'fb-${submittedRatings.length + 1}',
          ...body,
          'status': 'PENDING',
          'statusName': 'Chờ tiếp nhận',
        };
        submittedRatings.add(created);
        return http.Response(
          jsonEncode(created),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: 'khachhangrate', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(onLogout: () async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Home spotlight for latest COMPLETED order shows quick "Đánh giá đơn" button
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('home_spotlight_rate_btn')),
      find.byType(ListView).first,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home_spotlight_rate_btn')), findsOneWidget);

    // Go to Đơn hàng tab
    await tester.tap(find.byKey(const ValueKey('customer_nav_orders')));
    await tester.pumpAndSettle();

    // COMPLETED order shows "Đánh giá đơn hàng" button, IN_PROGRESS does NOT
    expect(
      find.byKey(const ValueKey('order_rate_button_SC-DONE-01')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('order_rate_button_SC-WIP-03')),
      findsNothing,
    );

    // Tap "Đánh giá đơn hàng" on SC-DONE-01
    await tester.ensureVisible(
      find.byKey(const ValueKey('order_rate_button_SC-DONE-01')),
    );
    await tester.tap(find.byKey(const ValueKey('order_rate_button_SC-DONE-01')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('customer_order_rating_sheet')),
      findsOneWidget,
    );

    // Select 4 stars, tap a quick tag, and add a comment
    await tester.tap(find.byKey(const ValueKey('order_rating_star_4')));
    await tester.pumpAndSettle();
    expect(find.text('Hài lòng, chất lượng tốt'), findsOneWidget);

    await tester.tap(find.text('Kỹ thuật nhiệt tình'));
    await tester.enterText(
      find.byKey(const ValueKey('order_rating_comment_input')),
      'Sửa nhanh, chạy tải rất ổn định',
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('order_rating_submit_btn')),
    );
    await tester.tap(find.byKey(const ValueKey('order_rating_submit_btn')));
    await tester.pumpAndSettle();

    // Verify API payload and live badge update on card
    expect(submittedRatings.length, 1);
    expect(submittedRatings.first['orderCode'], 'SC-DONE-01');
    expect(submittedRatings.first['rating'], 4);
    expect(submittedRatings.first['type'], 'SERVICE_QUALITY');
    expect(submittedRatings.first['content'], 'Sửa nhanh, chạy tải rất ổn định');
    expect(
      submittedRatings.first['tags'],
      contains('Kỹ thuật nhiệt tình'),
    );

    expect(
      find.byKey(const ValueKey('order_rate_button_SC-DONE-01')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('order_rated_badge_SC-DONE-01')),
      findsOneWidget,
    );
    expect(find.text('Đã đánh giá • 4/5 sao — Xem đánh giá'), findsOneWidget);

    // Open Order Detail for DELIVERED order SC-DEL-02 -> rate from inside detail sheet
    await tester.dragUntilVisible(
      find.text('SC-DEL-02'),
      find.byKey(const ValueKey('customer_orders_list_view')),
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('SC-DEL-02'));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.byKey(const ValueKey('order_detail_rate_button')),
      find.byType(ListView).last,
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('order_detail_rate_button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('order_detail_rate_button')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('customer_order_rating_sheet')),
      findsOneWidget,
    );

    // Quick 1-tap 5-star submit without typing comment
    await tester.ensureVisible(
      find.byKey(const ValueKey('order_rating_submit_btn')),
    );
    await tester.tap(find.byKey(const ValueKey('order_rating_submit_btn')));
    await tester.pumpAndSettle();

    expect(submittedRatings.length, 2);
    expect(submittedRatings.last['orderCode'], 'SC-DEL-02');
    expect(submittedRatings.last['rating'], 5);
    expect(
      find.byKey(const ValueKey('order_detail_rated_card')),
      findsOneWidget,
    );
    expect(find.text('5/5 sao'), findsOneWidget);
  });

  testWidgets('Guest Explore mode skips auth endpoints, gates features, and shows Login/Register on Profile', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    final requestedPaths = <String>[];
    final mockClient = MockClient((request) async {
      requestedPaths.add(request.url.path);
      if (request.url.path == '/api/v1/banners') {
        return http.Response(
          jsonEncode([]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/portal/repair-workflow/steps') {
        return http.Response(
          jsonEncode([]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/portal/support-config') {
        return http.Response(
          jsonEncode({'hotline': '0911688799'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response(jsonEncode({'message': 'Unauthorized'}), 401);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(
            isGuest: true,
            onLogout: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Must not call any authenticated /api/v1/customer/* endpoints in guest mode
    expect(
      requestedPaths.where((p) => p.startsWith('/api/v1/customer/')),
      isEmpty,
    );
    expect(find.text('Dịch vụ nổi bật'), findsOneWidget);

    // Tapping a featured service opens Chi tiết dịch vụ publicly without login;
    // tapping "Đặt lịch ngay" inside prompts the login/register modal.
    await tester.tap(find.byKey(const ValueKey('home_tile_create_order')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('customer_service_detail_page')),
      findsOneWidget,
    );
    expect(find.text('Chi tiết dịch vụ'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('service_detail_book_btn')),
    );
    await tester.tap(find.byKey(const ValueKey('service_detail_book_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('guest_login_required_sheet')), findsOneWidget);
    expect(find.text('Yêu cầu đăng nhập'), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const ValueKey('guest_login_required_sheet')))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('service_detail_back_btn')));
    await tester.pumpAndSettle();

    // Tapping Orders tab shows guest login gate
    await tester.tap(find.byKey(const ValueKey('customer_nav_orders')));
    await tester.pumpAndSettle();
    expect(find.text('Theo dõi đơn hàng sửa chữa'), findsOneWidget);

    // Tapping Services tab shows services catalog publicly without login
    await tester.tap(find.byKey(const ValueKey('customer_nav_services')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('customer_service_booking_page')),
      findsOneWidget,
    );
    expect(find.text('Chọn dịch vụ kỹ thuật'), findsOneWidget);

    // Tapping Profile tab shows Login and Register buttons
    await tester.tap(find.byKey(const ValueKey('customer_nav_profile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile_guest_hero_card')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile_login_button')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile_register_button')), findsOneWidget);
  });

  testWidgets('Customer can update companyName from Profile edit dialog', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    Map<String, dynamic>? lastSubmittedProfile;
    String currentCompanyName = 'Nguyễn Văn A';

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'test-token',
            'refreshToken': 'test-refresh-token',
            'userInfo': {
              'id': '20',
              'username': 'khach_a',
              'fullName': 'Nguyễn Văn A',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/account-profile' &&
          request.method == 'GET') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'customerName': currentCompanyName,
              'customerCode': 'KH-INDIV-01',
              'contactName': 'Nguyễn Văn A',
              'phone': '0912345678',
              'email': '',
              'username': 'khach_a',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/account-profile' &&
          request.method == 'PUT') {
        lastSubmittedProfile = jsonDecode(request.body) as Map<String, dynamic>;
        currentCompanyName =
            (lastSubmittedProfile!['companyName']?.toString().trim().isNotEmpty == true)
                ? lastSubmittedProfile!['companyName'].toString().trim()
                : 'Nguyễn Văn A';
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'customerName': currentCompanyName,
              'customerCode': 'KH-INDIV-01',
              'contactName': 'Nguyễn Văn A',
              'phone': '0912345678',
              'email': lastSubmittedProfile!['email'] ?? '',
              'username': 'khach_a',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/customer/orders') {
        return http.Response(
          jsonEncode({'content': [], 'totalElements': 0}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response(jsonEncode([]), 200);
    });

    final apiClient = ApiClient(client: mockClient, baseUrl: 'https://test.api');
    final auth = AuthProvider(apiClient: apiClient);
    await auth.login(username: 'khach_a', password: 'Password123');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ],
        child: MaterialApp(
          home: CustomerPortalMobilePage(onLogout: () async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('customer_nav_profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile_edit_button')));
    await tester.pumpAndSettle();

    final companyField = find.byKey(const ValueKey('profile_company_name_input'));
    expect(companyField, findsOneWidget);
    await tester.enterText(companyField, 'Công ty TNHH Tự Động Hóa Mới');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Lưu thay đổi'));
    await tester.pumpAndSettle();

    expect(lastSubmittedProfile?['companyName'], 'Công ty TNHH Tự Động Hóa Mới');
    expect(find.text('Công ty TNHH Tự Động Hóa Mới'), findsWidgets);
  });
}

class _MemoryXFile extends XFile {
  _MemoryXFile(this._data, {required String fileName})
      : _fileName = fileName,
        super.fromData(_data, name: fileName, mimeType: 'image/png');

  final Uint8List _data;
  final String _fileName;

  @override
  String get name => _fileName;

  @override
  Future<Uint8List> readAsBytes() async => _data;
}

class _FakeProofImagePicker extends ImagePicker {
  static final Uint8List _valid1x1Png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    return _MemoryXFile(_valid1x1Png, fileName: 'Bien-lai-MB.png');
  }
}
