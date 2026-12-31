import 'package:flutter/material.dart';

class ServiceCatalogItem {
  const ServiceCatalogItem({
    required this.id,
    required this.code,
    required this.title,
    this.subtitle = '',
    this.description = '',
    this.highlights = const [],
    this.processingTime = 'Trong 24 - 48 giờ',
    this.iconKey = 'wrench',
    this.imageUrl,
    this.primaryCtaLabel = 'Đặt lịch ngay',
    this.secondaryCtaLabel = 'Liên hệ tư vấn',
    this.displayOrder = 1,
    this.isActive = true,
  });

  final String id;
  final String code;
  final String title;
  final String subtitle;
  final String description;
  final List<String> highlights;
  final String processingTime;
  final String iconKey;
  final String? imageUrl;
  final String primaryCtaLabel;
  final String secondaryCtaLabel;
  final int displayOrder;
  final bool isActive;

  factory ServiceCatalogItem.fromJson(Map<String, dynamic> json) {
    final rawHighlights = json['highlights'];
    final parsedHighlights = <String>[];
    if (rawHighlights is List) {
      for (final item in rawHighlights) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty) parsedHighlights.add(s);
      }
    }

    final rawOrder = json['displayOrder'];
    final order = rawOrder is int
        ? rawOrder
        : int.tryParse(rawOrder?.toString() ?? '') ?? 1;

    final rawImage = json['imageUrl']?.toString().trim();

    return ServiceCatalogItem(
      id: (json['id'] ?? json['code'] ?? '').toString(),
      code: (json['code'] ?? '').toString().trim(),
      title: (json['title'] ?? '').toString().trim(),
      subtitle: (json['subtitle'] ?? '').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      highlights: parsedHighlights,
      processingTime:
          (json['processingTime']?.toString().trim().isNotEmpty ?? false)
              ? json['processingTime'].toString().trim()
              : 'Trong 24 - 48 giờ',
      iconKey: (json['iconKey']?.toString().trim().isNotEmpty ?? false)
          ? json['iconKey'].toString().trim()
          : 'wrench',
      imageUrl: (rawImage != null && rawImage.isNotEmpty) ? rawImage : null,
      primaryCtaLabel:
          (json['primaryCtaLabel']?.toString().trim().isNotEmpty ?? false)
              ? json['primaryCtaLabel'].toString().trim()
              : 'Đặt lịch ngay',
      secondaryCtaLabel:
          (json['secondaryCtaLabel']?.toString().trim().isNotEmpty ?? false)
              ? json['secondaryCtaLabel'].toString().trim()
              : 'Liên hệ tư vấn',
      displayOrder: order,
      isActive: json['isActive'] != false,
    );
  }

  String? resolveImageUrl(String baseUrl) {
    final raw = imageUrl?.trim() ?? '';
    if (raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleanBase.isEmpty) return raw;
    if (raw.startsWith('/')) {
      return '$cleanBase$raw';
    }
    return '$cleanBase/$raw';
  }

  IconData get iconData {
    final normalizedIcon = iconKey.toLowerCase();
    if (code.toLowerCase() == 'protection' && normalizedIcon == 'headset') {
      return Icons.security_rounded;
    }
    switch (normalizedIcon) {
      case 'settings':
        return Icons.settings_rounded;
      case 'shield':
        return Icons.verified_user_rounded;
      case 'protection':
      case 'security':
        return Icons.security_rounded;
      case 'headset':
        return Icons.headset_mic_rounded;
      default:
        return Icons.build_rounded;
    }
  }

  String get fallbackHeroAsset {
    final normalizedCode = code.toLowerCase();
    final normalizedIcon = iconKey.toLowerCase();
    if (normalizedCode == 'warranty' || normalizedIcon == 'shield') {
      return 'assets/images/onboarding_3_hero.png';
    }
    if (normalizedCode == 'repair' || normalizedIcon == 'wrench') {
      return 'assets/images/onboarding_2_hero.png';
    }
    return 'assets/images/onboarding_1_hero.png';
  }

  static const List<ServiceCatalogItem> defaults = [
    ServiceCatalogItem(
      id: 'default-repair',
      code: 'repair',
      title: 'Sửa chữa biến tần',
      subtitle: 'Giải pháp nhanh chóng, chuyên nghiệp',
      description:
          'Kiểm tra chuyên sâu bo công suất, IGBT và mạch điều khiển; thay thế linh kiện chính hãng và test tải chuẩn xưởng trước khi bàn giao.',
      highlights: [
        'Kiểm tra lỗi chính xác',
        'Thay thế linh kiện chính hãng',
        'Bảo hành dịch vụ sau sửa chữa',
      ],
      processingTime: 'Trong 24 - 48 giờ',
      iconKey: 'wrench',
      primaryCtaLabel: 'Đặt lịch ngay',
      secondaryCtaLabel: 'Liên hệ tư vấn',
      displayOrder: 1,
      isActive: true,
    ),
    ServiceCatalogItem(
      id: 'default-maintenance',
      code: 'maintenance',
      title: 'Bảo trì định kỳ',
      subtitle: 'Tối ưu hiệu suất và kéo dài tuổi thọ thiết bị',
      description:
          'Kỹ thuật viên đến tận nhà xưởng vệ sinh công nghiệp, đo kiểm cách điện, siết đấu nối và căn chỉnh thông số biến tần theo chu kỳ.',
      highlights: [
        'Vệ sinh công nghiệp & đo kiểm cách điện',
        'Phát hiện sớm nguy cơ quá nhiệt, dừng máy',
        'Báo cáo tình trạng chi tiết từng thiết bị',
      ],
      processingTime: 'Trong 24 giờ',
      iconKey: 'settings',
      primaryCtaLabel: 'Đặt lịch ngay',
      secondaryCtaLabel: 'Liên hệ tư vấn',
      displayOrder: 2,
      isActive: true,
    ),
    ServiceCatalogItem(
      id: 'default-warranty',
      code: 'warranty',
      title: 'Bảo hành điện tử',
      subtitle: 'An tâm quản lý và tra cứu bảo hành mọi lúc',
      description:
          'Số hóa toàn bộ thông tin bảo hành, lịch sử sửa chữa và linh kiện thay thế trên một nền tảng thống nhất, minh bạch.',
      highlights: [
        'Tra cứu thời hạn bảo hành theo mã thiết bị',
        'Lưu trữ đầy đủ lịch sử sửa chữa & linh kiện',
        'Hỗ trợ xử lý ưu tiên khi phát sinh sự cố',
      ],
      processingTime: 'Kích hoạt ngay sau bàn giao',
      iconKey: 'shield',
      primaryCtaLabel: 'Đặt lịch ngay',
      secondaryCtaLabel: 'Liên hệ tư vấn',
      displayOrder: 3,
      isActive: true,
    ),
    ServiceCatalogItem(
      id: 'default-protection',
      code: 'protection',
      title: 'Bảo vệ thiết bị',
      subtitle: 'Hỗ trợ kỹ thuật và giám sát vận hành 24/7',
      description:
          'Đồng hành kỹ thuật cùng nhà máy xử lý nhanh sự cố biến tần, tư vấn giải pháp bảo vệ nguồn và tối ưu dây chuyền sản xuất.',
      highlights: [
        'Tư vấn xử lý sự cố từ xa cùng kỹ sư',
        'Khảo sát giải pháp bảo vệ điện áp & tải',
        'Ưu tiên điều phối kỹ thuật viên tận xưởng',
      ],
      processingTime: 'Phản hồi trong 30 phút',
      iconKey: 'protection',
      primaryCtaLabel: 'Đặt lịch ngay',
      secondaryCtaLabel: 'Liên hệ tư vấn',
      displayOrder: 4,
      isActive: true,
    ),
  ];
}
