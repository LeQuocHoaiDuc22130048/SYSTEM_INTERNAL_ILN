import 'package:flutter_test/flutter_test.dart';
import 'package:system_inverter_likenew/models/customer_feedback.dart';

void main() {
  group('CustomerFeedback omnichannel model', () {
    test('parses preferredChannel, customerEmail, replies, and Zalo metadata', () {
      final fb = CustomerFeedback.fromJson({
        'id': 'fb-1',
        'customerId': 'cust-1',
        'orderCode': 'SC-2026-001',
        'customerName': 'Nguyễn Văn A',
        'customerPhone': '0912345678',
        'customerEmail': 'khach@example.com',
        'rating': 5,
        'type': 'WARRANTY_ISSUE',
        'typeName': 'Khiếu nại / Bảo hành',
        'tags': ['Cần kỹ sư gọi lại gấp'],
        'content': 'Biến tần báo lỗi E05',
        'status': 'IN_PROGRESS',
        'statusName': 'Đang xử lý',
        'createdAt': '23/12/2026 10:00',
        'reply': 'Kỹ sư sẽ liên hệ lúc 14h',
        'replyAt': '23/12/2026 10:15',
        'repliedBy': 'CSKH Lan',
        'isUrgent': true,
        'preferredChannel': 'EMAIL',
        'lastReplyChannels': ['EMAIL', 'IN_APP_CHAT', 'ZALO'],
        'latestZaloDeepLink': 'https://zalo.me/0912345678',
        'latestZaloMessage': 'Xin chào anh A...',
        'replies': [
          {
            'id': 'rep-1',
            'senderName': 'CSKH Lan',
            'message': 'Kỹ sư sẽ liên hệ lúc 14h',
            'channels': ['EMAIL', 'IN_APP_CHAT', 'ZALO'],
            'emailRecipient': 'khach@example.com',
            'emailStatus': 'SENT',
            'zaloPhone': '0912345678',
            'zaloStatus': 'OPENED_ZALO',
            'zaloDeepLink': 'https://zalo.me/0912345678',
            'chatStatus': 'SENT',
            'createdAt': '23/12/2026 10:15',
          },
        ],
      });

      expect(fb.customerId, 'cust-1');
      expect(fb.customerEmail, 'khach@example.com');
      expect(fb.preferredChannel, 'EMAIL');
      expect(fb.lastReplyChannels, ['EMAIL', 'IN_APP_CHAT', 'ZALO']);
      expect(fb.latestZaloDeepLink, 'https://zalo.me/0912345678');
      expect(fb.replies, hasLength(1));
      expect(fb.replies.first.emailStatus, 'SENT');
      expect(fb.replies.first.zaloStatus, 'OPENED_ZALO');
      expect(fb.replies.first.chatStatus, 'SENT');

      final serialized = fb.toJson();
      expect(serialized['preferredChannel'], 'EMAIL');
      expect((serialized['replies'] as List).length, 1);
    });

    test('falls back safely when legacy payload omits omnichannel fields', () {
      final fb = CustomerFeedback.fromJson({
        'id': 'fb-legacy',
        'orderCode': 'SC-OLD',
        'customerName': 'Khách cũ',
        'rating': 4,
        'type': 'SERVICE_QUALITY',
        'typeName': 'Đánh giá chất lượng',
        'tags': [],
        'content': 'Tốt',
        'status': 'PENDING',
        'statusName': 'Chờ tiếp nhận',
        'createdAt': '01/01/2026 08:00',
        'isUrgent': false,
      });

      expect(fb.preferredChannel, 'IN_APP_CHAT');
      expect(fb.replies, isEmpty);
      expect(fb.lastReplyChannels, isEmpty);
      expect(fb.customerEmail, isNull);
    });
  });
}
