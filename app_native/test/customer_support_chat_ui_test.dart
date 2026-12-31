import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/models/user.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/widgets/customer/customer_support_chat_hub_page.dart';
import 'package:system_inverter_likenew/widgets/customer/customer_support_chat_page.dart';

class _CustomerTestAuth extends AuthProvider {
  _CustomerTestAuth(ApiClient api) : super(apiClient: api);

  final User _user = User(
    id: 'cust-1',
    username: 'nguyenvana',
    name: 'Nguyễn Văn A',
    email: 'a@example.com',
    employeeId: '',
    role: UserRole.customer,
    status: UserStatus.active,
  );

  @override
  User? get currentUser => _user;

  @override
  UserRole get role => UserRole.customer;

  @override
  bool get isAuthenticated => true;
}

List<Map<String, dynamic>> _sampleOrders() => [
  {
    'id': 'ord-1',
    'orderCode': 'IC-2026-0842',
    'orderTitle': 'Bảo trì Inverter Hybrid 5kW',
    'status': 'IN_PROGRESS',
    'friendlyStatus': 'Đang thực hiện',
    'receivedDate': '2026-12-28T08:00:00Z',
    'expectedDeliveryDate': '2026-12-30T15:00:00Z',
    'devicesCount': 1,
  },
  {
    'id': 'ord-2',
    'orderCode': 'IC-2026-0795',
    'orderTitle': 'Thay tụ lọc nguồn Inverter 3 pha',
    'status': 'WAITING_PARTS',
    'friendlyStatus': 'Đang giao linh kiện',
    'receivedDate': '2026-12-26T09:00:00Z',
    'expectedDeliveryDate': '2026-12-31T10:00:00Z',
    'devicesCount': 2,
  },
];

MockClient _createStitchChatMockClient({
  required List<Map<String, dynamic>> sentMessages,
}) {
  return MockClient((request) async {
    if (request.method == 'GET' &&
        request.url.path == '/api/v1/portal/support-chat/faqs') {
      return http.Response(
        jsonEncode({
          'data': [
            {
              'id': 'faq-warranty-1',
              'question': 'Thời gian bảo hành linh kiện thay thế là bao lâu?',
              'shortLabel': 'Chính sách bảo hành',
              'answer':
                  'Linh kiện thay thế được bảo hành chính hãng 12 đến 24 tháng.',
              'category': 'WARRANTY',
              'displayOrder': 1,
              'showAsQuickChip': true,
              'isActive': true,
            },
            {
              'id': 'faq-vat-1',
              'question': 'Hệ thống có hỗ trợ xuất hóa đơn VAT không?',
              'shortLabel': 'Xuất hóa đơn VAT',
              'answer':
                  'Hệ thống xuất hóa đơn VAT điện tử trong 24h sau khi hoàn tất đơn.',
              'category': 'BILLING',
              'displayOrder': 2,
              'showAsQuickChip': true,
              'isActive': true,
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    if (request.method == 'POST' &&
        request.url.path.startsWith('/api/v1/customer/support-chat/faqs/') &&
        request.url.path.endsWith('/ask')) {
      final isVat = request.url.path.contains('faq-vat-1');
      final question = isVat
          ? 'Hệ thống có hỗ trợ xuất hóa đơn VAT không?'
          : 'Thời gian bảo hành linh kiện thay thế là bao lâu?';
      final answer = isVat
          ? 'Hệ thống xuất hóa đơn VAT điện tử trong 24h sau khi hoàn tất đơn.'
          : 'Linh kiện thay thế được bảo hành chính hãng 12 đến 24 tháng.';
      sentMessages.add({'content': question, 'faqPath': request.url.path});
      return http.Response(
        jsonEncode({
          'data': {
            'faq': {
              'id': isVat ? 'faq-vat-1' : 'faq-warranty-1',
              'question': question,
              'answer': answer,
              'category': isVat ? 'BILLING' : 'WARRANTY',
              'displayOrder': 1,
              'showAsQuickChip': true,
              'isActive': true,
            },
            'customerMessage': {
              'id': 'msg-faq-q-${sentMessages.length}',
              'conversationId': 'conv-1',
              'sender': {
                'id': 'cust-1',
                'fullName': 'Nguyễn Văn A',
                'avatarUrl': null,
              },
              'content': question,
              'mediaUrl': null,
              'messageType': 'TEXT',
              'sentAt': '2026-12-30T07:26:00Z',
              'readByUserIds': ['cust-1'],
            },
            'autoReplyMessage': {
              'id': 'msg-faq-a-${sentMessages.length}',
              'conversationId': 'conv-1',
              'sender': {
                'id': 'staff-1',
                'fullName': 'Hỗ trợ Inverter Like New',
                'avatarUrl': null,
              },
              'content': '[Trả lời tự động]\n$answer',
              'mediaUrl': null,
              'messageType': 'TEXT',
              'sentAt': '2026-12-30T07:26:01Z',
              'readByUserIds': ['staff-1'],
            },
          },
        }),
        201,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    if (request.method == 'GET' &&
        request.url.path == '/api/v1/customer/support-chat') {
      return http.Response(
        jsonEncode({'data': {'id': 'conv-1', 'name': 'Hỗ trợ • Nguyễn Văn A'}}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    if (request.method == 'GET' &&
        request.url.path == '/api/v1/customer/orders') {
      return http.Response(
        jsonEncode({'data': {'content': _sampleOrders()}}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    if (request.method == 'GET' &&
        request.url.path == '/api/v1/customer/support-chat/messages') {
      return http.Response(
        jsonEncode({
          'data': {
            'content': [
              {
                'id': 'msg-bot-order',
                'conversationId': 'conv-1',
                'sender': {
                  'id': 'staff-1',
                  'fullName': 'Hỗ trợ Inverter Like New',
                  'avatarUrl': null,
                },
                'content':
                    'Với đơn #IC-2026-0842 bạn đề cập, kỹ thuật viên dự kiến hoàn tất lúc 15:00 hôm nay.',
                'mediaUrl': null,
                'messageType': 'TEXT',
                'sentAt': '2026-12-30T07:22:00Z',
                'readByUserIds': ['staff-1', 'cust-1'],
              },
              {
                'id': 'msg-user-order',
                'conversationId': 'conv-1',
                'sender': {
                  'id': 'cust-1',
                  'fullName': 'Nguyễn Văn A',
                  'avatarUrl': null,
                },
                'content':
                    '[Đơn #IC-2026-0842] Đơn bảo trì Inverter 5kW của tôi mấy giờ kỹ thuật viên tới?',
                'mediaUrl': null,
                'messageType': 'TEXT',
                'sentAt': '2026-12-30T07:21:00Z',
                'readByUserIds': ['cust-1', 'staff-1'],
              },
            ],
            'last': true,
          },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    if (request.method == 'POST' &&
        request.url.path == '/api/v1/customer/support-chat/messages') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      sentMessages.add(body);
      return http.Response(
        jsonEncode({
          'data': {
            'id': 'msg-sent-${sentMessages.length}',
            'conversationId': 'conv-1',
            'sender': {
              'id': 'cust-1',
              'fullName': 'Nguyễn Văn A',
              'avatarUrl': null,
            },
            'content': body['content'],
            'mediaUrl': null,
            'messageType': 'TEXT',
            'sentAt': '2026-12-30T07:25:00Z',
            'readByUserIds': ['cust-1'],
          },
        }),
        201,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    if (request.method == 'PUT' &&
        request.url.path == '/api/v1/customer/support-chat/read') {
      return http.Response(jsonEncode({'success': true}), 200);
    }
    return http.Response('{}', 404);
  });
}

void main() {
  testWidgets(
    'Stitch Mobile support chat renders order context, order switcher, FAQ sheet, and sends pinned order tag',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final sentMessages = <Map<String, dynamic>>[];
      var hotlineCalled = false;
      final api = ApiClient(
        client: _createStitchChatMockClient(sentMessages: sentMessages),
      );
      final auth = _CustomerTestAuth(api);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: CustomerSupportChatPage(
              hotlineNumber: '0964 266 771',
              hotlineLabel: 'Hotline kỹ thuật',
              onCallHotline: () => hotlineCalled = true,
              initialOrders: _sampleOrders(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Header & quick topic bar
      expect(find.text('Hỗ trợ Inverter Like New'), findsOneWidget);
      expect(find.text('Trực tuyến'), findsOneWidget);
      expect(find.text('Đơn hàng (2)'), findsOneWidget);
      expect(find.text('Câu hỏi thường gặp'), findsOneWidget);
      expect(find.text('Dịch vụ'), findsOneWidget);
      expect(find.text('Tiến độ đơn'), findsOneWidget);

      // Pinned order bar auto-selects first active order
      expect(
        find.byKey(const ValueKey('support_chat_pinned_order_bar')),
        findsOneWidget,
      );
      expect(find.text('#IC-2026-0842'), findsWidgets);

      // Switch pinned order via Orders bottom sheet
      await tester.tap(find.byKey(const ValueKey('support_chat_orders_button')));
      await tester.pumpAndSettle();
      expect(find.text('Chọn đơn hàng để hỏi'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('support_order_option_IC-2026-0795')),
      );
      await tester.pumpAndSettle();
      expect(find.text('#IC-2026-0795'), findsOneWidget);

      // Send a message while pinned to IC-2026-0795
      await tester.enterText(
        find.byKey(const ValueKey('support_chat_input')),
        'Khi nào linh kiện về kho?',
      );
      await tester.tap(find.byKey(const ValueKey('support_chat_send_button')));
      await tester.pumpAndSettle();

      expect(sentMessages.length, 1);
      expect(
        sentMessages.first['content'],
        '[Đơn #IC-2026-0795] Khi nào linh kiện về kho?',
      );

      // Detach pinned order
      await tester.tap(
        find.byKey(const ValueKey('support_chat_detach_order_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('support_chat_pinned_order_bar')),
        findsNothing,
      );

      // Open FAQ bottom sheet and ask a FAQ -> shows preset auto-reply immediately
      await tester.tap(find.byKey(const ValueKey('support_chat_chip_faq')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text('Hệ thống có hỗ trợ xuất hóa đơn VAT không?'),
      );
      await tester.pumpAndSettle();

      expect(sentMessages.length, 2);
      expect(
        sentMessages.last['content'],
        'Hệ thống có hỗ trợ xuất hóa đơn VAT không?',
      );
      expect(find.text('Trả lời tự động'), findsOneWidget);
      expect(
        find.text(
          'Hệ thống xuất hóa đơn VAT điện tử trong 24h sau khi hoàn tất đơn.',
        ),
        findsOneWidget,
      );

      // Hotline button works
      await tester.tap(find.byKey(const ValueKey('support_chat_call_button')));
      expect(hotlineCalled, isTrue);
    },
  );

  testWidgets(
    'Stitch Mobile support chat renders without overflow on 360x640 dark mode with textScaler 1.15',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = ApiClient(
        client: _createStitchChatMockClient(sentMessages: []),
      );
      final auth = _CustomerTestAuth(api);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 640),
                textScaler: TextScaler.linear(1.15),
              ),
              child: CustomerSupportChatPage(
                hotlineNumber: '0964 266 771',
                hotlineLabel: 'Hotline kỹ thuật',
                onCallHotline: () {},
                initialOrders: _sampleOrders(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hỗ trợ Inverter Like New'), findsOneWidget);
      expect(find.text('Đơn hàng (2)'), findsOneWidget);
    },
  );

  testWidgets(
    'Chat hỗ trợ Hub renders hero banner, new chat card, history, and opens chat room',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final sentMessages = <Map<String, dynamic>>[];
      final api = ApiClient(
        client: _createStitchChatMockClient(sentMessages: sentMessages),
      );
      final auth = _CustomerTestAuth(api);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: CustomerSupportChatHubPage(
              hotlineNumber: '0964 266 771',
              hotlineLabel: 'Hotline kỹ thuật',
              onCallHotline: () {},
              initialOrders: _sampleOrders(),
              initialUnreadCount: 2,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chat hỗ trợ'), findsOneWidget);
      expect(
        find.text('Kết nối nhanh chóng với đội ngũ chăm sóc khách hàng'),
        findsOneWidget,
      );
      expect(find.text('Chúng tôi luôn sẵn sàng hỗ trợ bạn!'), findsOneWidget);
      expect(find.text('Chat ngay'), findsOneWidget);
      expect(find.text('Tạo cuộc trò chuyện mới'), findsOneWidget);
      expect(find.text('Lịch sử trò chuyện'), findsOneWidget);
      expect(find.text('Hỗ trợ viên'), findsOneWidget);
      expect(find.text('Kỹ thuật viên'), findsWidgets);

      // Tap "Tạo cuộc trò chuyện mới" -> topic sheet opens with dynamic FAQs
      await tester.tap(find.byKey(const ValueKey('support_hub_new_chat_card')));
      await tester.pumpAndSettle();
      expect(find.text('Chọn chủ đề hỗ trợ'), findsOneWidget);
      await tester.tap(
        find.text('Thời gian bảo hành linh kiện thay thế là bao lâu?'),
      );
      await tester.pumpAndSettle();

      // Navigates into chat room, asks preset FAQ, and displays preset answer
      expect(
        find.byKey(const ValueKey('customer_support_chat_page')),
        findsOneWidget,
      );
      expect(sentMessages.length, 1);
      expect(
        sentMessages.first['content'],
        'Thời gian bảo hành linh kiện thay thế là bao lâu?',
      );
      expect(find.text('Trả lời tự động'), findsOneWidget);
      expect(
        find.text(
          'Linh kiện thay thế được bảo hành chính hãng 12 đến 24 tháng.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Chat hỗ trợ Hub renders cleanly on 360x640 dark mode with textScaler 1.15',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = ApiClient(
        client: _createStitchChatMockClient(sentMessages: []),
      );
      final auth = _CustomerTestAuth(api);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 640),
                textScaler: TextScaler.linear(1.15),
              ),
              child: CustomerSupportChatHubPage(
                hotlineNumber: '0964 266 771',
                hotlineLabel: 'Hotline kỹ thuật',
                onCallHotline: () {},
                initialOrders: _sampleOrders(),
                initialUnreadCount: 1,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chat hỗ trợ'), findsOneWidget);
      expect(find.text('Chat ngay'), findsOneWidget);
      expect(find.text('Lịch sử trò chuyện'), findsOneWidget);
    },
  );
}
