import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:system_inverter_likenew/models/repair_device.dart';
import 'package:system_inverter_likenew/models/repair_order.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/backend_data_provider.dart';
import 'package:system_inverter_likenew/widgets/customer/public_inverter_detail_page.dart';
import 'package:system_inverter_likenew/widgets/repair_orders/order_inverter_qr_widgets.dart';

void main() {
  test('extractSerialFromQr handles URLs and plain SN strings', () {
    expect(
      extractSerialFromQr('https://inverterlikenew.com/#inverter/SN-ABB-2026'),
      'SN-ABB-2026',
    );
    expect(
      extractSerialFromQr('https://inverterlikenew.com/#inverter/SN%20123'),
      'SN 123',
    );
    expect(extractSerialFromQr('SN-DELTA-001'), 'SN-DELTA-001');
    expect(extractSerialFromQr('S/N: SN-DELTA-001'), 'SN-DELTA-001');
  });

  testWidgets(
    'OrderInverterQrSheet renders QR code for the order inverter SN without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = ApiClient(
        baseUrl: 'https://inverterlikenew.com',
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      final backend = BackendDataProvider(api: api);
      addTearDown(backend.dispose);

      final order = RepairOrder(
        id: 'ord-1',
        orderNumber: 'RO-20261221-001',
        customerName: 'Công ty ABC',
        deviceName: 'Biến tần Delta VFD-EL 2.2kW',
        serialNumber: 'SN-DELTA-001',
        status: RepairOrderStatus.pending,
        createdAt: DateTime(2026, 12, 21),
        devices: [
          RepairDevice(
            id: 'dev-1',
            deviceName: 'Biến tần Delta VFD-EL 2.2kW',
            serialNumber: 'SN-DELTA-001',
            underWarranty: true,
          ),
        ],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: backend,
          child: MaterialApp(
            home: Scaffold(body: OrderInverterQrSheet(order: order)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('S/N: SN-DELTA-001'), findsOneWidget);
      expect(find.text('Biến tần Delta VFD-EL 2.2kW'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PublicInverterDetailPage fetches SN lookup API and renders full inverter details',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = ApiClient(
        baseUrl: 'https://inverterlikenew.com',
        client: MockClient((request) async {
          if (request.url.path == '/api/v1/portal/inverter/SN-DELTA-001') {
            return http.Response(
              jsonEncode({
                'serialNumber': 'SN-DELTA-001',
                'deviceName': 'Biến tần Delta VFD-EL 2.2kW',
                'deviceType': 'VFD022EL43A',
                'underWarranty': true,
                'warrantyExpiry': '2027-06-30',
                'description': 'Lỗi quá dòng OC khi khởi động',
                'customerName': 'Công ty ABC',
                'totalRepairCount': 2,
                'latestOrder': {
                  'id': 'ord-1',
                  'orderCode': 'RO-20261221-001',
                  'status': 'IN_PROGRESS',
                  'friendlyStatus': 'Đang sửa chữa',
                  'receivedAt': '2026-12-21T03:00:00Z',
                  'assignedTechnicianName': 'Nguyễn Kỹ Thuật',
                  'workflowSteps': [
                    {
                      'id': 'step-1',
                      'name': 'Tiếp nhận',
                      'mappedStatus': 'PENDING',
                      'stepType': 'MAIN',
                    },
                    {
                      'id': 'step-2',
                      'name': 'Đang sửa chữa',
                      'mappedStatus': 'IN_PROGRESS',
                      'stepType': 'MAIN',
                    },
                  ],
                  'updates': [
                    {
                      'id': 'u-1',
                      'title': 'Đã thay IGBT công suất',
                      'message': 'Đang test chạy tải 2 giờ',
                      'publishedAt': '2026-12-21T04:00:00Z',
                    },
                  ],
                  'media': [],
                },
                'repairHistory': [
                  {
                    'id': 'ord-1',
                    'orderCode': 'RO-20261221-001',
                    'deviceName': 'Biến tần Delta VFD-EL 2.2kW',
                    'friendlyStatus': 'Đang sửa chữa',
                    'receivedAt': '2026-12-21T03:00:00Z',
                  },
                  {
                    'id': 'ord-0',
                    'orderCode': 'RO-20260110-005',
                    'deviceName': 'Biến tần Delta VFD-EL 2.2kW',
                    'friendlyStatus': 'Đã bàn giao',
                    'receivedAt': '2026-01-10T03:00:00Z',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(jsonEncode({'message': 'Not found'}), 404);
        }),
      );
      final backend = BackendDataProvider(api: api);
      addTearDown(backend.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: backend,
          child: const MaterialApp(
            home: PublicInverterDetailPage(
              initialSerial:
                  'https://inverterlikenew.com/#inverter/SN-DELTA-001',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('S/N: SN-DELTA-001'), findsOneWidget);
      expect(find.text('Biến tần Delta VFD-EL 2.2kW'), findsWidgets);
      expect(find.text('RO-20261221-001'), findsOneWidget);
      expect(find.text('Nguyễn Kỹ Thuật'), findsOneWidget);
      expect(find.text('Đã thay IGBT công suất'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
