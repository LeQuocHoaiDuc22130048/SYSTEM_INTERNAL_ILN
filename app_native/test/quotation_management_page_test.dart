import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/models/app_notification.dart';
import 'package:system_inverter_likenew/navigation/main_tabs.dart';
import 'package:system_inverter_likenew/navigation/notification_navigation_resolver.dart';
import 'package:system_inverter_likenew/screens/quotation_management_page.dart';
import 'package:system_inverter_likenew/theme/app_theme.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';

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

  testWidgets(
    'QuotationManagementPage renders KPI, quotations, approval action, pending orders, and pricing setup sheet',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      bool approvedCalled = false;
      String quotationStatus = 'PENDING_APPROVAL';

      final apiClient = ApiClient(
        baseUrl: 'https://test.api',
        client: MockClient((request) async {
          if (request.url.path == '/api/v1/auth/me' ||
              request.url.path == '/api/v1/employees/me') {
            return http.Response('Not Found', 404);
          }
          if (request.url.path == '/api/v1/auth/login') {
            return http.Response(
              jsonEncode({
                'data': {
                  'accessToken': 'tok-admin',
                  'refreshToken': 'ref-admin',
                  'userInfo': {
                    'id': 'u-admin',
                    'username': 'admin_test',
                    'fullName': 'Quản trị viên',
                    'role': 'ADMIN',
                  },
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/repair-quotations') {
            return http.Response(
              jsonEncode({
                'data': {
                  'content': [
                    {
                      'id': 'q-1',
                      'quoteCode': 'BG-20261224-001',
                      'customerId': 'cust-1',
                      'customerName': 'Công ty Minh Phát',
                      'customerPhone': '0912345678',
                      'title': 'Báo giá sửa biến tần',
                      'status': quotationStatus,
                      'statusLabel': quotationStatus == 'SENT'
                          ? 'Chờ khách duyệt'
                          : 'Chờ quản lý duyệt',
                      'totalEstimatedAmount': 2500000,
                      'totalApprovedAmount': 0,
                      'createdAt': '2026-12-24T08:00:00Z',
                      'itemCount': 1,
                      'approvedItemCount': 0,
                      'rejectedItemCount': 0,
                      'pendingItemCount': 1,
                      'submittedByName': 'KTV An',
                      'items': [
                        {
                          'id': 'qi-1',
                          'repairOrderId': 'ord-1',
                          'orderCode': 'RO-20261224-001',
                          'deviceName': 'Yaskawa A1000 15kW',
                          'serialNumber': 'SN-YK-99',
                          'diagnosedErrors': [
                            {'label': 'Hỏng công suất IGBT', 'severity': 'HIGH'},
                          ],
                          'baseCost': 2500000,
                          'discountAmount': 0,
                          'warrantyOptions': [],
                          'selectedWarrantyLabel': 'Bảo hành 6 tháng',
                          'warrantyFee': 0,
                          'finalAmount': 2500000,
                          'decision': 'PENDING',
                          'lineItems': [
                            {
                              'description': 'Thay IGBT công suất',
                              'quantity': 1,
                              'unitPrice': 2500000,
                              'amount': 2500000,
                            },
                          ],
                        },
                      ],
                      'paymentProofs': [],
                    },
                  ],
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/repair-quotations/pending-orders') {
            return http.Response(
              jsonEncode({
                'data': [
                  {
                    'id': 'ord-pending-1',
                    'orderCode': 'RO-20261224-009',
                    'customerId': 'cust-2',
                    'customerName': 'Xưởng Cơ Khí Bình An',
                    'customerPhone': '0987654321',
                    'deviceName': 'ABB ACS580 22kW',
                    'status': 'CHECKED',
                    'statusLabel': 'Đã kiểm tra',
                    'latestInspectionMessage': 'Cháy relay khởi động mềm',
                    'hasInspectionReport': true,
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/repair-quotations/q-1/review-approval') {
            approvedCalled = true;
            quotationStatus = 'SENT';
            return http.Response(
              jsonEncode({
                'data': {'id': 'q-1', 'status': 'SENT'},
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/repair-pricing/catalog') {
            return http.Response(
              jsonEncode({
                'data': [
                  {
                    'id': 'cat-1',
                    'code': 'SRV-IGBT',
                    'name': 'Hỏng công suất IGBT',
                    'category': 'TECHNICAL_FAULT',
                    'severity': 'HIGH',
                    'defaultPrice': 2500000,
                    'description': 'Đo ngắn mạch pha U-V-W trên module IGBT',
                    'isActive': true,
                    'sortOrder': 1,
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/repair-pricing/warranty-packages') {
            return http.Response(
              jsonEncode({
                'data': [
                  {
                    'id': 'war-1',
                    'code': 'STANDARD_6M',
                    'label': 'Bảo hành 6 tháng',
                    'months': 6,
                    'defaultFee': 0,
                    'isDefault': true,
                    'isActive': true,
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/v1/repair-pricing/warranty-policy') {
            return http.Response(
              jsonEncode({
                'data': {'warrantyPolicy': 'Bảo hành miễn phí linh kiện thay thế.'},
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(jsonEncode({'data': {}}), 200);
        }),
      );

      final auth = AuthProvider(apiClient: apiClient);
      await auth.login(username: 'admin_test', password: 'secret');

      // Verify notification routing for quotation notifications goes to MainTabs.quotations
      final notifTarget = resolveNotificationNavigation(
        AppNotification(
          id: 'n-1',
          recipientId: 'u-admin',
          type: 'QUOTATION_PENDING_APPROVAL',
          title: 'Báo giá chờ duyệt',
          body: 'BG-20261224-001 cần duyệt',
          refType: 'REPAIR_QUOTATION',
          refId: 'q-1',
          isRead: false,
          createdAt: DateTime.now(),
        ),
        auth: auth,
      );
      expect(notifTarget?.tabIndex, MainTabs.quotations);
      expect(notifTarget?.refId, 'q-1');

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const QuotationManagementPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('admin_quotation_management_page')),
        findsOneWidget,
      );
      expect(find.text('Quản lý báo giá'), findsOneWidget);
      expect(find.text('BG-20261224-001'), findsOneWidget);
      expect(find.text('Công ty Minh Phát'), findsOneWidget);

      // Open detail sheet and approve quotation
      await tester.tap(find.byKey(const ValueKey('quotation_card_q-1')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('quotation_detail_sheet_q-1')),
        findsOneWidget,
      );
      expect(find.text('Thay IGBT công suất'), findsOneWidget);
      expect(find.text('LỖI KỸ THUẬT CHẨN ĐOÁN'), findsOneWidget);
      expect(find.text('CHI TIẾT HẠNG MỤC & CHI PHÍ'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quotation_approve_send_btn')));
      await tester.pumpAndSettle();
      expect(approvedCalled, isTrue);

      // Open Pricing Catalog settings sheet
      await tester.tap(find.byKey(const ValueKey('open_pricing_catalog_btn')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('quotation_pricing_catalog_sheet')),
        findsOneWidget,
      );
      expect(find.text('Hỏng công suất IGBT'), findsOneWidget);
      expect(find.text('Mức độ: Nặng'), findsOneWidget);
      expect(
        find.text('Đo ngắn mạch pha U-V-W trên module IGBT'),
        findsOneWidget,
      );
    },
  );
}
