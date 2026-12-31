import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Mô hình câu hỏi thường gặp & câu trả lời tự động có sẵn do quản trị viên cấu hình.
class SupportChatFaqItem {
  const SupportChatFaqItem({
    required this.id,
    required this.question,
    required this.answer,
    this.shortLabel,
    this.category = 'GENERAL',
    this.displayOrder = 0,
    this.showAsQuickChip = false,
    this.isActive = true,
  });

  final String id;
  final String question;
  final String answer;
  final String? shortLabel;
  final String category;
  final int displayOrder;
  final bool showAsQuickChip;
  final bool isActive;

  String get chipLabel {
    final trimmed = shortLabel?.trim();
    if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    return question;
  }

  String get answerPreview {
    final trimmed = answer.trim();
    if (trimmed.length <= 92) return trimmed;
    return '${trimmed.substring(0, 92).trim()}…';
  }

  IconData get categoryIcon {
    switch (category.toUpperCase()) {
      case 'WARRANTY':
        return LucideIcons.shieldCheck;
      case 'ORDER':
        return LucideIcons.wrench;
      case 'BILLING':
        return LucideIcons.receipt;
      case 'TECHNICAL':
        return LucideIcons.zap;
      default:
        return LucideIcons.circleHelp;
    }
  }

  factory SupportChatFaqItem.fromJson(Map<String, dynamic> json) {
    return SupportChatFaqItem(
      id: (json['id'] ?? '').toString(),
      question: (json['question'] ?? '').toString().trim(),
      answer: (json['answer'] ?? '').toString().trim(),
      shortLabel: json['shortLabel']?.toString().trim(),
      category: (json['category'] ?? 'GENERAL').toString().toUpperCase(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      showAsQuickChip: json['showAsQuickChip'] == true,
      isActive: json['isActive'] != false,
    );
  }

  static List<SupportChatFaqItem> parseList(dynamic raw) {
    dynamic list = raw;
    if (raw is Map<String, dynamic> && raw['data'] is List) {
      list = raw['data'];
    }
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => SupportChatFaqItem.fromJson(Map<String, dynamic>.from(e)))
        .where((item) => item.question.isNotEmpty && item.answer.isNotEmpty)
        .toList();
  }

  static const List<SupportChatFaqItem> defaults = [
    SupportChatFaqItem(
      id: 'local-warranty',
      question: 'Thời gian bảo hành linh kiện thay thế là bao lâu?',
      shortLabel: 'Chính sách bảo hành',
      answer:
          'Inverter Like New bảo hành linh kiện thay thế từ 12 đến 24 tháng tùy dòng biến tần và hạng mục sửa chữa. Bạn có thể tra cứu hạn bảo hành trực tiếp tại mục Sổ bảo hành điện tử.',
      category: 'WARRANTY',
      displayOrder: 1,
      showAsQuickChip: true,
    ),
    SupportChatFaqItem(
      id: 'local-reschedule',
      question: 'Làm sao thay đổi lịch hẹn kỹ thuật viên?',
      shortLabel: 'Đổi giờ hẹn',
      answer:
          'Bạn được hỗ trợ đổi lịch hẹn kỹ thuật viên miễn phí trước giờ hẹn ít nhất 2 tiếng. Vui lòng nhắn mã đơn hàng kèm khung giờ mới mong muốn ngay tại khung chat này.',
      category: 'ORDER',
      displayOrder: 2,
      showAsQuickChip: true,
    ),
    SupportChatFaqItem(
      id: 'local-vat',
      question: 'Hệ thống có hỗ trợ xuất hóa đơn VAT không?',
      shortLabel: 'Xuất hóa đơn VAT',
      answer:
          'Có. Inverter Like New hỗ trợ xuất hóa đơn VAT điện tử trong vòng 24 giờ sau khi hoàn tất thanh toán. Quý khách vui lòng gửi thông tin doanh nghiệp và email nhận hóa đơn ngay tại đây.',
      category: 'BILLING',
      displayOrder: 3,
      showAsQuickChip: true,
    ),
    SupportChatFaqItem(
      id: 'local-inspection',
      question: 'Chi phí kiểm tra lỗi tận nơi được tính thế nào?',
      shortLabel: 'Phí kiểm tra lỗi',
      answer:
          'Miễn phí công kiểm tra chẩn đoán lỗi khi khách hàng tiếp tục sửa chữa tại Inverter Like New. Mọi chi phí linh kiện và nhân công đều được báo giá minh bạch trước khi thực hiện.',
      category: 'BILLING',
      displayOrder: 4,
      showAsQuickChip: false,
    ),
  ];
}
