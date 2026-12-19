import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/models/user.dart';
import 'package:system_inverter_likenew/screens/repair_orders_page.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/utils/backend_data_provider.dart';

class _AdminTestAuth extends AuthProvider {
  _AdminTestAuth({required ApiClient apiClient}) : super(apiClient: apiClient);

  @override
  UserRole get role => UserRole.admin;
}

void main() {
  test(
    'BackendDataProvider.uploadRepairStatusMedia sends type=VIDEO and type=IMAGE accurately',
    () async {
      final capturedBodies = <String>[];
      final capturedPaths = <String>[];

      final api = ApiClient(
        baseUrl: 'https://test.local',
        client: MockClient((request) async {
          capturedPaths.add(request.url.path);
          capturedBodies.add(request.body);
          return http.Response(
            jsonEncode({
              'data': {
                'id': 'media-${capturedPaths.length}',
                'imageUrl': '/api/v1/repair-media/file.mp4',
                'mediaType': capturedPaths.length == 1 ? 'VIDEO' : 'IMAGE',
              },
            }),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final backend = BackendDataProvider(api: api);
      addTearDown(backend.dispose);

      final videoId = await backend.uploadRepairStatusMedia(
        'order-1',
        bytes: Uint8List.fromList([1, 2, 3, 4]),
        filename: 'test_run.mp4',
        caption: 'Chạy thử tải',
        isVideo: true,
      );
      final imageId = await backend.uploadRepairStatusMedia(
        'order-1',
        bytes: Uint8List.fromList([5, 6, 7]),
        filename: 'board.jpg',
        caption: 'Ảnh bo mạch',
        isVideo: false,
      );

      expect(videoId, 'media-1');
      expect(imageId, 'media-2');
      expect(capturedPaths, [
        '/api/v1/repair-orders/order-1/status-media',
        '/api/v1/repair-orders/order-1/status-media',
      ]);
      expect(capturedBodies[0], contains('name="type"'));
      expect(capturedBodies[0], contains('VIDEO'));
      expect(capturedBodies[1], contains('IMAGE'));
    },
  );

  testWidgets(
    'Order status update sheet exposes video upload picker without overflow on phone width',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = ApiClient(
        baseUrl: 'https://test.local',
        client: MockClient((request) async {
          if (request.url.path.contains('/repair-orders')) {
            return http.Response(
              jsonEncode({
                'content': [
                  {
                    'id': 'order-1',
                    'orderCode': 'RO-001',
                    'deviceName': 'Growatt 8kw',
                    'customerName': 'Khách hàng A',
                    'status': 'PENDING',
                    'createdAt': '2026-09-29T08:00:00Z',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final backend = BackendDataProvider(api: api);
      final auth = _AdminTestAuth(apiClient: api);
      addTearDown(backend.dispose);
      addTearDown(auth.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider.value(value: backend),
          ],
          child: const MaterialApp(home: Scaffold(body: RepairOrdersPage())),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Growatt 8kw'));
      await tester.pumpAndSettle();

      final updateBtn = find.widgetWithText(
        OutlinedButton,
        'Cập nhật trạng thái',
      );
      await tester.ensureVisible(updateBtn);
      await tester.tap(updateBtn);
      await tester.pumpAndSettle();

      expect(find.text('Ảnh / Video trạng thái (0)'), findsOneWidget);
      final videoBtn = find.byKey(const ValueKey('status-pick-video-btn'));
      expect(videoBtn, findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(videoBtn);
      await tester.tap(videoBtn);
      await tester.pumpAndSettle();

      expect(find.text('Quay video mới'), findsOneWidget);
      expect(find.text('Chọn video từ thư viện'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
