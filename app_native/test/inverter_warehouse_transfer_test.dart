import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/models/app_notification.dart';
import 'package:system_inverter_likenew/models/inverter.dart';
import 'package:system_inverter_likenew/models/repair_order.dart';
import 'package:system_inverter_likenew/models/user.dart';
import 'package:system_inverter_likenew/navigation/main_tabs.dart';
import 'package:system_inverter_likenew/navigation/notification_navigation_resolver.dart';
import 'package:system_inverter_likenew/screens/warehouse_page.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/utils/backend_data_provider.dart';
import 'package:system_inverter_likenew/widgets/repair_orders/inverter_transfer_request_sheet.dart';
import 'package:system_inverter_likenew/widgets/warehouse/inverter_detail_sheet.dart';
import 'package:system_inverter_likenew/widgets/warehouse/inverter_form_sheet.dart';

class _TestAuthProvider extends AuthProvider {
  final User _user;

  _TestAuthProvider({required super.apiClient, required User user})
    : _user = user;

  @override
  User? get currentUser => _user;

  @override
  UserRole get role => _user.role;
}

User _makeUser({required String id, required UserRole role, required String name}) {
  return User(
    id: id,
    username: name.toLowerCase(),
    name: name,
    email: '$id@test.local',
    employeeId: 'EMP-$id',
    role: role,
    status: UserStatus.active,
  );
}

void main() {
  test(
    'NotificationNavigationResolver routes INVERTER_TRANSFER notifications to warehouse tab',
    () {
      final api = ApiClient(
        baseUrl: 'https://test.local',
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      final auth = _TestAuthProvider(
        apiClient: api,
        user: _makeUser(id: 'admin-1', role: UserRole.admin, name: 'Admin'),
      );

      final notif = AppNotification(
        id: 'n-1',
        recipientId: 'admin-1',
        type: 'INVERTER_TRANSFER_REQUESTED',
        title: 'Yêu cầu chuyển kho',
        body: 'Nhân viên gửi yêu cầu chuyển biến tần qua kho',
        refType: 'INVERTER_TRANSFER',
        refId: 'req-1',
        isRead: false,
        createdAt: DateTime.now(),
      );

      final target = resolveNotificationNavigation(notif, auth: auth);
      expect(target, isNotNull);
      expect(target!.tabIndex, MainTabs.warehouse);
    },
  );

  testWidgets(
    'WarehousePage displays inverters, pending transfer chip, and allows Admin approval',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool approved = false;
      final api = ApiClient(
        baseUrl: 'https://test.local',
        client: MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path ==
                  '/api/v1/inverters/transfer-requests/req-1/approve') {
            approved = true;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 'req-1',
                  'repairOrderId': 'order-1',
                  'orderCode': 'SC-2026-0088',
                  'inverterName': 'Biến tần Fuji 15kW',
                  'serialNumber': 'SN-FUJI-88',
                  'conditionStatus': 'REPAIRED',
                  'targetLocation': 'KHO-BT1',
                  'status': 'APPROVED',
                  'requestedBy': 'u-2',
                  'requestedByName': 'Kỹ thuật A',
                  'requestedAt': '2026-12-21T08:00:00Z',
                  'createdInverterId': 'inv-new',
                  'createdInverterQrCode': 'SN-FUJI-88',
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }

          if (request.url.path == '/api/v1/inverters') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'content': [
                    {
                      'id': 'inv-1',
                      'qrCode': 'INV-12345678',
                      'name': 'Biến tần Delta VFD-E 7.5kW',
                      'brand': 'Delta',
                      'model': 'VFD075E43A',
                      'powerRating': '7.5kW',
                      'status': 'AVAILABLE',
                      'conditionStatus': 'LIKENEW',
                      'location': 'KHO-BT1',
                    },
                  ],
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }

          if (request.url.path == '/api/v1/inverters/transfer-requests') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'content': [
                    {
                      'id': 'req-1',
                      'repairOrderId': 'order-1',
                      'orderCode': 'SC-2026-0088',
                      'inverterName': 'Biến tần Fuji 15kW',
                      'serialNumber': 'SN-FUJI-88',
                      'conditionStatus': 'REPAIRED',
                      'targetLocation': 'KHO-BT1',
                      'reason': 'Khách thanh lý chuyển kho',
                      'status': approved ? 'APPROVED' : 'PENDING',
                      'requestedBy': 'u-2',
                      'requestedByName': 'Kỹ thuật A',
                      'requestedAt': '2026-12-21T08:00:00Z',
                      if (approved) 'createdInverterQrCode': 'SN-FUJI-88',
                    },
                  ],
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }

          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final auth = _TestAuthProvider(
        apiClient: api,
        user: _makeUser(id: 'admin-1', role: UserRole.admin, name: 'Admin'),
      );
      final backend = BackendDataProvider(api: api);
      addTearDown(auth.dispose);
      addTearDown(backend.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider.value(value: backend),
          ],
          child: const MaterialApp(home: WarehousePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Biến tần Delta VFD-E 7.5kW'), findsOneWidget);
      expect(find.text('Duyệt chuyển kho (1)'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('chip-inverter-transfers')),
      );
      await tester.tap(find.byKey(const ValueKey('chip-inverter-transfers')));
      await tester.pumpAndSettle();

      expect(find.textContaining('SC-2026-0088'), findsOneWidget);
      expect(find.text('Chấp nhận chuyển kho'), findsOneWidget);

      await tester.tap(find.text('Chấp nhận chuyển kho'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Chấp nhận nhập kho'));
      await tester.pumpAndSettle();

      expect(approved, isTrue);
    },
  );

  testWidgets(
    'OrderInverterTransferCard lets staff submit transfer request and shows pending status',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool createdReq = false;
      final api = ApiClient(
        baseUrl: 'https://test.local',
        client: MockClient((request) async {
          if (request.method == 'GET' &&
              request.url.path ==
                  '/api/v1/inverters/transfer-requests/by-order/ord-1') {
            return http.Response(
              jsonEncode({'success': true, 'data': null}),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.method == 'POST' &&
              request.url.path == '/api/v1/inverters/transfer-requests') {
            createdReq = true;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 'req-99',
                  'repairOrderId': 'ord-1',
                  'orderCode': 'SC-2026-0099',
                  'inverterName': 'Biến tần Yaskawa A1000',
                  'serialNumber': 'SN-YAS-100',
                  'conditionStatus': 'REPAIRED',
                  'status': 'PENDING',
                  'requestedBy': 'staff-1',
                  'requestedByName': 'Nhân viên B',
                  'requestedAt': '2026-12-21T09:00:00Z',
                },
              }),
              201,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final auth = _TestAuthProvider(
        apiClient: api,
        user: _makeUser(
          id: 'staff-1',
          role: UserRole.employee,
          name: 'Nhân viên B',
        ),
      );
      final backend = BackendDataProvider(api: api);
      addTearDown(auth.dispose);
      addTearDown(backend.dispose);

      final order = RepairOrder(
        id: 'ord-1',
        orderNumber: 'SC-2026-0099',
        customerName: 'Công ty XYZ',
        deviceName: 'Biến tần Yaskawa A1000',
        serialNumber: 'SN-YAS-100',
        status: RepairOrderStatus.inProgress,
        createdAt: DateTime(2026, 12, 20),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider.value(value: backend),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: OrderInverterTransferCard(order: order),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('btn-request-inverter-transfer')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('btn-request-inverter-transfer')),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Lý do chuyển qua kho *'),
        'Khách đổi máy mới, nhập kho dự phòng',
      );

      await tester.tap(find.text('Gửi Admin duyệt'));
      await tester.pumpAndSettle();

      expect(createdReq, isTrue);
      expect(find.text('Chờ Admin duyệt'), findsOneWidget);
    },
  );

  testWidgets(
    'InverterFormSheet requires S/N while allowing all other fields blank, and InverterDetailSheet shows mapped customer/order/date',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool created = false;
      final api = ApiClient(
        baseUrl: 'https://test.local',
        client: MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path == '/api/v1/inverters') {
            created = true;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'count': 1,
                  'items': [
                    {
                      'id': 'inv-new-1',
                      'qrCode': 'SN-NEW-999',
                      'serialNumber': 'SN-NEW-999',
                      'name': 'Biến tần SN-NEW-999',
                      'status': 'AVAILABLE',
                      'conditionStatus': 'LIKENEW',
                    },
                  ],
                },
              }),
              201,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final auth = _TestAuthProvider(
        apiClient: api,
        user: _makeUser(id: 'admin-1', role: UserRole.admin, name: 'Admin'),
      );
      final backend = BackendDataProvider(api: api);
      addTearDown(auth.dispose);
      addTearDown(backend.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider.value(value: backend),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () {
                    showModalBottomSheet(
                      context: ctx,
                      isScrollControlled: true,
                      builder: (_) => const InverterFormSheet(),
                    );
                  },
                  child: const Text('Mở form'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mở form'));
      await tester.pumpAndSettle();

      // Submitting without S/N is rejected
      await tester.tap(find.text('Thêm & Tạo QR'));
      await tester.pumpAndSettle();
      expect(find.text('Số Serial (S/N) không được để trống'), findsOneWidget);
      expect(created, isFalse);

      // Entering only S/N succeeds even when name & other fields are blank
      await tester.enterText(
        find.byKey(const ValueKey('inverter-serial-field')),
        'SN-NEW-999',
      );
      await tester.tap(find.text('Thêm & Tạo QR'));
      await tester.pumpAndSettle();
      expect(created, isTrue);

      // Verify mapped order, customer, and receivedDate appear in InverterDetailSheet
      final mappedInverter = InverterItem(
        id: 'inv-mapped',
        qrCode: 'SN-FUJI-88',
        serialNumber: 'SN-FUJI-88',
        name: 'Biến tần Fuji 15kW',
        sourceOrderCode: 'SC-2026-0088',
        customerName: 'Công ty Cơ Khí An Phát',
        customerPhone: '0909888777',
        receivedDate: '2026-12-15',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider.value(value: backend),
          ],
          child: MaterialApp(
            key: const ValueKey('detail-app'),
            home: Scaffold(body: InverterDetailSheet(inverter: mappedInverter)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SC-2026-0088'), findsOneWidget);
      expect(find.text('Công ty Cơ Khí An Phát'), findsOneWidget);
      expect(find.text('0909888777'), findsOneWidget);
      expect(find.text('15/12/2026'), findsOneWidget);
    },
  );
}
