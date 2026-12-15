import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/models/app_notification.dart';
import 'package:system_inverter_likenew/models/app_permission.dart';
import 'package:system_inverter_likenew/models/attendance.dart';
import 'package:system_inverter_likenew/navigation/main_tabs.dart';
import 'package:system_inverter_likenew/navigation/notification_navigation_resolver.dart';
import 'package:system_inverter_likenew/theme/app_theme.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/utils/backend_data_provider.dart';
import 'package:system_inverter_likenew/utils/notification_provider.dart';
import 'package:system_inverter_likenew/widgets/field_work_requests.dart';

class _Admin extends AuthProvider {
  _Admin(ApiClient api) : super(apiClient: api);
  @override
  bool get isAdminOrAbove => true;
  @override
  bool can(AppPermission permission) => true;
}

void main() {
  setUp(() {
    FieldWorkRequests.resetSessionViewedCache();
  });

  test('parses approval status and version without treating pending as approved', () {
    final day = FieldWorkDay.fromJson({
      'id': 'request',
      'employeeId': 'employee',
      'workDate': '2026-10-15',
      'note': 'ABC',
      'status': 'PENDING',
      'version': 3,
    });
    expect(day.status, 'PENDING');
    expect(day.version, 3);
  });

  test('field work notification opens the dashboard approval list', () {
    final auth = _Admin(ApiClient());
    addTearDown(auth.dispose);
    final target = resolveNotificationNavigation(
      const AppNotification(
        id: 'n',
        recipientId: 'admin',
        type: 'FIELD_WORK_PENDING',
        refType: 'FIELD_WORK',
        title: 'Pending',
        body: 'ABC',
        isRead: false,
      ),
      auth: auth,
    );
    expect(target?.tabIndex, MainTabs.dashboard);
  });

  testWidgets(
    'administrator accepts a pending request using its displayed version',
    (tester) async {
      var pending = true;
      Map<String, dynamic>? decision;
      final api = ApiClient(
        baseUrl: 'https://example.test',
        client: MockClient((request) async {
          if (request.method == 'PUT') {
            expect(request.url.path, '/api/attendance/field-work/request/review');
            decision = jsonDecode(request.body) as Map<String, dynamic>;
            pending = false;
            return http.Response('{"data":{}}', 200);
          }
          return http.Response(
            jsonEncode({
              'data': pending
                  ? [
                      {
                        'id': 'request',
                        'employeeId': 'employee',
                        'employeeName': 'Employee A',
                        'workDate': '2026-10-15',
                        'note': 'ABC',
                        'status': 'PENDING',
                        'version': 3,
                      },
                    ]
                  : [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => _Admin(api)),
            ChangeNotifierProvider(create: (_) => BackendDataProvider(api: api)),
            ChangeNotifierProvider(create: (_) => NotificationProvider(api: api)),
          ],
          child: const MaterialApp(
            home: Scaffold(body: SingleChildScrollView(child: FieldWorkRequests())),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('ABC'), findsOneWidget);
      expect(find.text('Chờ duyệt'), findsOneWidget);
      expect(find.byKey(const ValueKey('field-work-new-badge-request')), findsOneWidget);

      // Select the prominent Accept button, then confirm in the dialog.
      await tester.tap(find.byKey(const ValueKey('field-work-approve-request')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
      await tester.pumpAndSettle();

      expect(decision, {'approve': true, 'version': 3});
      expect(find.text('ABC'), findsNothing);
      expect(find.text('Đã chấp nhận yêu cầu đi công trình'), findsOneWidget);
      expect(
        find.textContaining('setState() callback argument returned a Future'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'truncates long notes with expand toggle, separates new vs viewed items, and supports reject',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final longNote =
          'Khảo sát hiện trường tại nhà máy điện mặt trời Bình Thuận, kiểm tra tủ biến tần Growatt 50kW, đo cách điện dây DC và lập biên bản bàn giao kỹ thuật cho khách hàng.';
      final items = <Map<String, dynamic>>[
        {
          'id': 'req-long',
          'employeeId': 'emp-1',
          'employeeName': 'Nguyễn Văn An',
          'workDate': '2026-12-14',
          'note': longNote,
          'status': 'PENDING',
          'version': 1,
          'createdAt': '2026-12-14T08:15:00Z',
        },
        {
          'id': 'req-short',
          'employeeId': 'emp-2',
          'employeeName': 'Trần Thị Bình',
          'workDate': '2026-12-14',
          'note': 'Bảo trì tủ inverter tại Quận 7',
          'status': 'PENDING',
          'version': 2,
          'createdAt': '2026-12-14T09:00:00Z',
        },
      ];
      Map<String, dynamic>? rejectedPayload;

      final api = ApiClient(
        baseUrl: 'https://example.test',
        client: MockClient((request) async {
          if (request.method == 'PUT') {
            rejectedPayload = jsonDecode(request.body) as Map<String, dynamic>;
            items.removeWhere((e) => e['id'] == 'req-short');
            return http.Response('{"data":{}}', 200);
          }
          return http.Response(
            jsonEncode({'data': items}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => _Admin(api)),
            ChangeNotifierProvider(create: (_) => BackendDataProvider(api: api)),
            ChangeNotifierProvider(create: (_) => NotificationProvider(api: api)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: SingleChildScrollView(child: FieldWorkRequests()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Both requests start as "Mới" with unread indicators and header count "2 mới"
      expect(find.text('2 mới'), findsOneWidget);
      expect(find.byKey(const ValueKey('field-work-new-badge-req-long')), findsOneWidget);
      expect(find.byKey(const ValueKey('field-work-unread-bar-req-long')), findsOneWidget);

      // Long note starts truncated with "Xem thêm" toggle
      final toggleBtn = find.byKey(const ValueKey('field-work-toggle-note-req-long'));
      expect(toggleBtn, findsOneWidget);
      expect(find.text('Xem thêm'), findsOneWidget);

      // Expanding the note marks that request as "Đã xem" and decrements new count
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();
      expect(find.text('Thu gọn'), findsOneWidget);
      expect(find.byKey(const ValueKey('field-work-seen-badge-req-long')), findsOneWidget);
      expect(find.byKey(const ValueKey('field-work-unread-bar-req-long')), findsNothing);
      expect(find.text('1 mới'), findsOneWidget);

      // Rejecting the second request sends approve: false
      await tester.ensureVisible(
        find.byKey(const ValueKey('field-work-reject-req-short')),
      );
      await tester.tap(find.byKey(const ValueKey('field-work-reject-req-short')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
      await tester.pumpAndSettle();

      expect(rejectedPayload, {'approve': false, 'version': 2});
      expect(find.text('Đã từ chối yêu cầu đi công trình'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final isDark in [false, true]) {
    testWidgets(
      'FieldWorkRequests renders cleanly on narrow 320px screen (${isDark ? 'dark' : 'light'})',
      (tester) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final api = ApiClient(
          baseUrl: 'https://example.test',
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'data': [
                  {
                    'id': 'narrow-1',
                    'employeeId': 'emp-1',
                    'employeeName': 'Nguyễn Hoàng Quốc Bảo',
                    'workDate': '2026-12-14',
                    'note':
                        'Đi công trình kiểm tra biến tần công suất lớn tại khu công nghiệp Sóng Thần Bình Dương cùng đội kỹ thuật.',
                    'status': 'PENDING',
                    'version': 1,
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            ),
          ),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>(create: (_) => _Admin(api)),
              ChangeNotifierProvider(
                create: (_) => BackendDataProvider(api: api),
              ),
              ChangeNotifierProvider(
                create: (_) => NotificationProvider(api: api),
              ),
            ],
            child: MaterialApp(
              theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: const Scaffold(
                body: SingleChildScrollView(child: FieldWorkRequests()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Duyệt đi công trình'), findsOneWidget);
        expect(find.text('Chấp nhận'), findsOneWidget);
        expect(find.text('Từ chối'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
