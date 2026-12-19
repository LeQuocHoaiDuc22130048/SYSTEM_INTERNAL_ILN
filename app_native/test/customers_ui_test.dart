import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import 'package:system_inverter_likenew/models/app_permission.dart';
import 'package:system_inverter_likenew/models/customer.dart';
import 'package:system_inverter_likenew/models/repair_device.dart';
import 'package:system_inverter_likenew/models/repair_order.dart';
import 'package:system_inverter_likenew/models/user.dart';
import 'package:system_inverter_likenew/screens/customer_detail_page.dart';
import 'package:system_inverter_likenew/screens/customer_form_sheet.dart';
import 'package:system_inverter_likenew/screens/customers_page.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/utils/backend_data_provider.dart';

class _TestAuth extends AuthProvider {
  _TestAuth(ApiClient api) : super(apiClient: api);

  @override
  bool get isAuthenticated => true;

  @override
  User get currentUser => User(
    id: 'admin-1',
    name: 'Admin User',
    email: 'admin@test.local',
    employeeId: 'NV01',
    role: UserRole.admin,
    status: UserStatus.active,
  );

  @override
  bool can(AppPermission permission) => true;

  @override
  bool canAny(Iterable<AppPermission> permissions) => true;
}

class _DeniedAuth extends AuthProvider {
  _DeniedAuth(ApiClient api) : super(apiClient: api);

  @override
  bool get isAuthenticated => true;

  @override
  User get currentUser => User(
    id: 'emp-1',
    name: 'Employee User',
    email: 'emp@test.local',
    employeeId: 'NV02',
    role: UserRole.employee,
    status: UserStatus.active,
    permissions: const {AppPermission.viewRepairOrders},
  );

  @override
  bool can(AppPermission permission) => currentUser.can(permission);

  @override
  bool canAny(Iterable<AppPermission> permissions) =>
      permissions.any(can);
}

class _TestBackend extends BackendDataProvider {
  _TestBackend(ApiClient api, {this.customers = const [], this.orders = const []})
    : super(api: api);

  final List<Customer> customers;
  final List<RepairOrder> orders;

  @override
  Future<CustomerPage> searchCustomers({
    String? search,
    String? keyword,
    CustomerType? type,
    bool? active,
    int page = 0,
    int size = 20,
  }) async {
    final filtered = customers.where((c) {
      if (type != null && c.type != type) return false;
      if (active != null && c.active != active) return false;
      return true;
    }).toList();
    return CustomerPage(
      content: filtered,
      totalElements: filtered.length,
      totalPages: 1,
      number: 0,
      size: size,
      last: true,
    );
  }

  @override
  Future<List<RepairOrder>> getRepairOrdersByCustomer(
    String customerId, {
    int page = 0,
    int size = 50,
  }) async {
    return orders;
  }

  @override
  Future<Customer> getCustomer(String id) async {
    return customers.first;
  }
}

void main() {
  ApiClient buildApi({List<Map<String, dynamic>> feedbacks = const []}) =>
      ApiClient(
        baseUrl: 'https://test.local',
        client: MockClient((request) async {
          if (request.url.path.contains('/customers/feedbacks')) {
            return http.Response(
              jsonEncode({'content': feedbacks}),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            jsonEncode({'content': []}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

  final sampleCustomer = Customer(
    id: 'cust-1',
    customerCode: 'KH-000128',
    customerName: 'Anh Nguyễn Thành Công',
    type: CustomerType.individual,
    phone: '0987 654 321',
    email: 'thanhcong.elec@gmail.com',
    address: '123 Nguyễn Văn Cừ, Q1, TP.HCM',
    active: true,
  );

  testWidgets(
    'CustomersPage puts email on its own row, has horizontal 5-chip filter, hides header userPlus, keeps FAB',
    (tester) async {
      tester.view.physicalSize = const Size(456, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = buildApi();
      final auth = _TestAuth(api);
      final backend = _TestBackend(api, customers: [sampleCustomer]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<BackendDataProvider>.value(value: backend),
          ],
          child: const MaterialApp(home: CustomersPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Title "Khách hàng" is left-aligned (matching search bar edge) with no duplicate AppBar
      expect(find.byType(AppBar), findsNothing);
      final titleRect = tester.getRect(
        find.byKey(const ValueKey('customers-page-title')),
      );
      final searchRect = tester.getRect(find.byType(TextField));
      expect(titleRect.left, closeTo(searchRect.left, 1.0));
      expect(titleRect.left, lessThanOrEqualTo(24));

      // Header add-user icon removed; floating button kept
      expect(find.byIcon(LucideIcons.userPlus), findsNothing);
      expect(find.byKey(const ValueKey('customers-fab-add')), findsOneWidget);
      expect(find.text('Thêm khách hàng'), findsOneWidget);

      // Horizontal filter chips present
      expect(
        find.byKey(const ValueKey('customers-filter-scroll')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('customers-filter-all')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('customers-filter-active')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('customers-filter-inactive')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('customers-filter-individual')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('customers-filter-company')),
        findsOneWidget,
      );

      // Email is positioned strictly below the phone line
      final phoneRect = tester.getRect(find.text('0987 654 321'));
      final emailRect = tester.getRect(find.text('thanhcong.elec@gmail.com'));
      expect(emailRect.top, greaterThan(phoneRect.bottom - 2));

      // "Xem chi tiết" CTA is rendered
      expect(find.text('Xem chi tiết'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CustomerFormSheet keeps submit button sticky outside scroll and warns on unsaved changes',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = buildApi();
      final auth = _TestAuth(api);
      final backend = _TestBackend(api);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<BackendDataProvider>.value(value: backend),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showCustomerFormSheet(context),
                    child: const Text('Open Form'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Form'));
      await tester.pumpAndSettle();

      // Sticky button is outside the scrollable form container
      final submitBtn = find.byKey(
        const ValueKey('customer-form-submit-button'),
      );
      final scrollView = find.byKey(const ValueKey('customer-form-scroll'));
      expect(submitBtn, findsOneWidget);
      expect(scrollView, findsOneWidget);
      expect(
        find.descendant(of: scrollView, matching: submitBtn),
        findsNothing,
      );

      // Enter text to mark form dirty
      await tester.enterText(find.byType(TextFormField).first, 'Nguyễn Văn B');
      await tester.pump();

      // Tap close button -> shows unsaved confirmation dialog
      await tester.tap(find.byTooltip('Đóng'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('unsaved-customer-dialog')),
        findsOneWidget,
      );

      // Cancel keeps form open
      await tester.tap(find.text('Tiếp tục nhập'));
      await tester.pumpAndSettle();
      expect(submitBtn, findsOneWidget);

      // Close again and confirm discard
      await tester.tap(find.byTooltip('Đóng'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ thay đổi'));
      await tester.pumpAndSettle();
      expect(submitBtn, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CustomerDetailPage renders 3 KPI tiles, 4 CRM tabs, activity log, device detail, warranty book, and status confirm dialog',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final api = buildApi(
        feedbacks: [
          {
            'id': 'fb-1',
            'orderCode': 'ILN-001',
            'customerName': sampleCustomer.name,
            'customerCode': sampleCustomer.customerCode,
            'rating': 4,
            'type': 'WARRANTY_ISSUE',
            'typeName': 'Khiếu nại bảo hành',
            'tags': ['Lỗi bảo hành'],
            'content': 'Biến tần báo lỗi lại sau 2 ngày',
            'status': 'PENDING',
            'statusName': 'Chờ tiếp nhận',
            'createdAt': now.toIso8601String(),
            'isUrgent': true,
          },
        ],
      );
      final auth = _TestAuth(api);
      final sampleOrders = [
        RepairOrder(
          id: 'ord-1',
          orderNumber: 'ILN-001',
          deviceName: 'Mitsubishi MR-J4-200A',
          customerName: sampleCustomer.name,
          status: RepairOrderStatus.inProgress,
          underWarranty: true,
          createdAt: now.subtract(const Duration(days: 10)),
          devices: [
            RepairDevice(
              id: 'dev-1',
              deviceName: 'Mitsubishi MR-J4-200A',
              deviceType: 'Servo Drive · 200A',
              serialNumber: 'MRJ4-77310',
              underWarranty: true,
              warrantyExpiry: now.add(const Duration(days: 180)),
              status: RepairOrderStatus.inProgress,
            ),
          ],
        ),
        RepairOrder(
          id: 'ord-2',
          orderNumber: 'ILN-002',
          deviceName: 'Sungrow 6kW',
          customerName: sampleCustomer.name,
          status: RepairOrderStatus.completed,
          underWarranty: true,
          createdAt: now.subtract(const Duration(days: 350)),
          devices: [
            RepairDevice(
              id: 'dev-2',
              deviceName: 'Sungrow 6kW',
              deviceType: 'Solar Inverter',
              serialNumber: 'SG-002',
              underWarranty: true,
              warrantyExpiry: now.add(const Duration(days: 12)),
              status: RepairOrderStatus.completed,
            ),
          ],
        ),
      ];
      final backend = _TestBackend(
        api,
        customers: [sampleCustomer],
        orders: sampleOrders,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<BackendDataProvider>.value(value: backend),
          ],
          child: MaterialApp(
            home: CustomerDetailPage(customer: sampleCustomer),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // AppBar title "Hồ sơ khách hàng" is left-aligned (not centered)
      final detailAppBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(detailAppBar.centerTitle, isFalse);

      // Summary card with code + type + status + 3 KPI stats
      expect(
        find.byKey(const ValueKey('customer-detail-summary-card')),
        findsOneWidget,
      );
      expect(find.text('KH-000128 · Cá nhân'), findsOneWidget);
      expect(find.text('Đang hoạt động'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('customer-stat-orders')),
          matching: find.text('02'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('customer-stat-devices')),
          matching: find.text('02'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('customer-stat-warranty')),
          matching: find.text('02'),
        ),
        findsOneWidget,
      );

      // Tab Thông tin: full code, call/email/map buttons, unresolved feedback badge, activity timeline
      expect(find.text('Thông tin liên hệ & Pháp lý'), findsOneWidget);
      expect(find.text('KH-000128'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('customer-info-call-btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('customer-info-email-btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('customer-info-map-btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('customer-unresolved-feedback-badge')),
        findsOneWidget,
      );
      expect(find.text('1 chưa xử lý'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('customer-activity-timeline')),
        findsOneWidget,
      );

      // Deactivate status dialog shows exact non-destructive confirmation copy
      final toggleBtn = find.byKey(
        const ValueKey('customer-toggle-status-btn'),
      );
      await tester.ensureVisible(toggleBtn);
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();
      expect(find.text('Ngừng hoạt động khách hàng?'), findsOneWidget);
      expect(
        find.textContaining(
          'Lịch sử đơn hàng, thiết bị và bảo hành vẫn được giữ nguyên.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();

      // Tapping KPI stat Thiết bị switches directly to Devices tab
      final statDevices = find.byKey(const ValueKey('customer-stat-devices'));
      await tester.ensureVisible(statDevices);
      await tester.tap(statDevices);
      await tester.pumpAndSettle();
      expect(find.text('Danh sách thiết bị (2)'), findsOneWidget);
      expect(find.text('Mitsubishi MR-J4-200A'), findsOneWidget);
      expect(find.text('MRJ4-77310'), findsOneWidget);

      // Tap "Chi tiết thiết bị" -> opens Device Detail Sheet
      final detailBtn = find.byKey(
        const ValueKey('customer-device-detail-btn-0'),
      );
      await tester.ensureVisible(detailBtn);
      await tester.tap(detailBtn);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('device-detail-sheet')), findsOneWidget);
      expect(find.text('Địa điểm lắp đặt'), findsOneWidget);
      await tester.tap(find.byTooltip('Đóng'));
      await tester.pumpAndSettle();

      // Switch to Đơn hàng tab
      final ordersTab = find.byKey(const ValueKey('customer-tab-orders'));
      await tester.ensureVisible(ordersTab);
      await tester.tap(ordersTab);
      await tester.pumpAndSettle();
      expect(find.text('Lịch sử đơn sửa chữa (2)'), findsOneWidget);
      expect(find.text('ILN-001'), findsOneWidget);

      // Switch to Bảo hành tab -> shows active & expiring soon badges + electronic warranty book
      final warrantyTab = find.byKey(const ValueKey('customer-tab-warranty'));
      await tester.ensureVisible(warrantyTab);
      await tester.tap(warrantyTab);
      await tester.pumpAndSettle();
      expect(find.text('Thiết bị bảo hành (2)'), findsOneWidget);
      expect(find.text('BH-ILN-001'), findsOneWidget);
      expect(find.text('Còn hiệu lực'), findsOneWidget);
      expect(find.text('Sắp hết hạn'), findsOneWidget);

      final warrantyBookBtn = find.byKey(
        const ValueKey('customer-warranty-book-btn-0'),
      );
      await tester.ensureVisible(warrantyBookBtn);
      await tester.tap(warrantyBookBtn);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('electronic-warranty-sheet')),
        findsOneWidget,
      );
      expect(find.text('Sổ bảo hành điện tử'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CustomersPage blocks rendering customer list when CUSTOMER_VIEW is not granted',
    (tester) async {
      final api = buildApi();
      final auth = _DeniedAuth(api);
      final backend = _TestBackend(api, customers: [sampleCustomer]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<BackendDataProvider>.value(value: backend),
          ],
          child: const MaterialApp(home: CustomersPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bạn chưa được cấp quyền xem danh sách khách hàng.'), findsOneWidget);
      expect(find.text(sampleCustomer.customerName), findsNothing);
      expect(find.byKey(const ValueKey('customers-fab-add')), findsNothing);
    },
  );
}
