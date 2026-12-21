import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/models/user.dart';
import 'package:system_inverter_likenew/screens/repair_orders_page.dart';
import 'package:system_inverter_likenew/theme/app_theme.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/utils/backend_data_provider.dart';
import 'package:system_inverter_likenew/widgets/repair_orders/order_manager_widgets.dart';

class _TestAdminAuth extends AuthProvider {
  @override
  UserRole get role => UserRole.admin;
}

void main() {
  ApiClient buildMockApi() {
    return ApiClient(
      baseUrl: 'https://test.local',
      client: MockClient((request) async {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'totalElements': 3,
              'last': true,
              'content': [
                {
                  'id': 'ord-1',
                  'orderCode': '#ILN-202612001',
                  'deviceName': 'Growatt 5kW',
                  'serialNumber': 'SN-GRW-001',
                  'customerName': 'Nguyễn Văn A',
                  'customerPhone': '0909123456',
                  'status': 'PENDING',
                  'underWarranty': false,
                  'createdAt': '2026-12-12T09:30:00Z',
                },
                {
                  'id': 'ord-2',
                  'orderCode': '#ILN-202611997',
                  'deviceName': 'Sungrow 6kW',
                  'serialNumber': 'SN-SGR-002',
                  'customerName': 'Trần Thị B',
                  'customerPhone': '0912345678',
                  'status': 'IN_PROGRESS',
                  'underWarranty': true,
                  'createdAt': '2026-12-11T14:00:00Z',
                  'assignees': [
                    {'id': 't1', 'fullName': 'Nguyễn Hoàng Anh'},
                  ],
                },
                {
                  'id': 'ord-3',
                  'orderCode': '#ILN-202611995',
                  'deviceName': 'Sofar 10kW',
                  'serialNumber': 'SN-SFR-003',
                  'customerName': 'Lê Văn Minh',
                  'customerPhone': '0987654321',
                  'status': 'COMPLETED',
                  'underWarranty': false,
                  'createdAt': '2026-12-10T16:30:00Z',
                  'assignees': [
                    {'id': 't2', 'fullName': 'Trần Văn Đức'},
                  ],
                },
              ],
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
  }

  testWidgets(
    'RepairOrdersPage renders Stitch 4-card KPI summary, action cards, and quick filters',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = buildMockApi();
      final backend = BackendDataProvider(api: api);
      final auth = _TestAdminAuth();
      addTearDown(backend.dispose);
      addTearDown(auth.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider.value(value: backend),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: RepairOrdersPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Heading & 4 KPI summary cards
      final summary = find.byType(OrderSummarySection);
      expect(find.text('Đơn hàng & Quản lý biến tần'), findsOneWidget);
      expect(find.text('3 đơn tổng cộng'), findsOneWidget);
      expect(summary, findsOneWidget);
      expect(
        find.descendant(of: summary, matching: find.text('Tổng đơn hàng')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: summary, matching: find.text('Chờ xử lý')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: summary, matching: find.text('Đang thực hiện')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: summary, matching: find.text('Hoàn thành')),
        findsOneWidget,
      );

      // 2. Stitch 4-row cards with contextual pill actions
      expect(find.byType(OrderManagerCard), findsWidgets);
      expect(find.text('#ILN-202612001'), findsOneWidget);
      expect(find.text('Nguyễn Văn A'), findsOneWidget);
      expect(find.text('Chưa phân công kỹ thuật viên'), findsOneWidget);
      expect(find.text('Xử lý đơn'), findsOneWidget);

      // 3. Tapping "Đang thực hiện" KPI card filters to in-progress order
      await tester.tap(find.byKey(const ValueKey('order-summary-in-progress')));
      await tester.pumpAndSettle();
      expect(find.text('#ILN-202611997'), findsOneWidget);
      expect(find.text('Gọi khách hàng'), findsOneWidget);
      expect(find.text('#ILN-202612001'), findsNothing);

      // 4. Reset via "Xóa lọc" chip
      await tester.ensureVisible(find.text('Xóa lọc'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa lọc'));
      await tester.pumpAndSettle();
      expect(find.text('#ILN-202612001'), findsOneWidget);

      // 5. Filter by technician sheet ("Chưa phân công")
      await tester.ensureVisible(find.text('Nhân viên'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nhân viên'));
      await tester.pumpAndSettle();
      expect(find.text('Lọc theo nhân viên'), findsOneWidget);
      await tester.tap(find.text('Chưa phân công'));
      await tester.pumpAndSettle();
      expect(find.text('#ILN-202612001'), findsOneWidget);
      expect(find.text('#ILN-202611997'), findsNothing);

      expect(tester.takeException(), isNull);
    },
  );

  for (final isDark in [false, true]) {
    testWidgets(
      'RepairOrdersPage fits narrow 320px width without overflow (${isDark ? 'dark' : 'light'})',
      (tester) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final api = buildMockApi();
        final backend = BackendDataProvider(api: api);
        final auth = _TestAdminAuth();
        addTearDown(backend.dispose);
        addTearDown(auth.dispose);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider.value(value: backend),
            ],
            child: MaterialApp(
              theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: const Scaffold(body: RepairOrdersPage()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(OrderSummarySection), findsOneWidget);
        expect(find.byType(OrderManagerCard), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
