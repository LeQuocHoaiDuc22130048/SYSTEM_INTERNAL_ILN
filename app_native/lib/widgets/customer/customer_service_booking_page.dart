import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/service_catalog_item.dart';
import '../../theme/app_colors.dart';
import '../../utils/api_client.dart';
import '../../utils/auth_provider.dart';
import '../navigation/soft_navy_header_background.dart';
import '../repair_orders/order_manager_widgets.dart';
import 'customer_profile_view.dart';
import 'customer_service_detail_page.dart';

Future<String?> showCustomerServiceBookingSheet({
  required BuildContext context,
  required ServiceCatalogItem service,
  required String defaultAddress,
}) {
  final option = CustomerServiceOption(
    id: service.code.isNotEmpty ? service.code : service.id,
    cardKey: 'service_card_${service.code}',
    title: service.title,
    category: service.processingTime,
    summary: service.description.isNotEmpty
        ? service.description
        : service.subtitle,
    highlights: service.highlights,
    icon: service.iconData,
    accentColor: AppColors.brandBlue,
    scopeHint: 'VD: Model biến tần, công suất, tình trạng hiện tại...',
  );
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ServiceBookingSheet(
      service: option,
      defaultAddress: defaultAddress.trim(),
    ),
  );
}

class CustomerServiceOption {
  const CustomerServiceOption({
    required this.id,
    required this.cardKey,
    required this.title,
    required this.category,
    required this.summary,
    required this.highlights,
    required this.icon,
    required this.accentColor,
    required this.scopeHint,
  });

  final String id;
  final String cardKey;
  final String title;
  final String category;
  final String summary;
  final List<String> highlights;
  final IconData icon;
  final Color accentColor;
  final String scopeHint;
}

class CustomerServiceBookingPage extends StatefulWidget {
  const CustomerServiceBookingPage({
    super.key,
    required this.defaultAddress,
    required this.hotlineNumber,
    required this.hotlineLabel,
    required this.onCallHotline,
    required this.onOpenChat,
    this.onRequireLogin,
    this.catalogItems,
    this.baseUrl = '',
    this.onOpenServiceDetail,
    this.embedded = false,
    this.onRefresh,
  });

  final String defaultAddress;
  final String hotlineNumber;
  final String hotlineLabel;
  final VoidCallback onCallHotline;
  final VoidCallback onOpenChat;
  final bool Function(String featureName)? onRequireLogin;
  final List<ServiceCatalogItem>? catalogItems;
  final String baseUrl;
  final void Function(ServiceCatalogItem service)? onOpenServiceDetail;
  final bool embedded;
  final Future<void> Function()? onRefresh;

  static const List<CustomerServiceOption> services = [
    CustomerServiceOption(
      id: 'inverter_repair',
      cardKey: 'service_card_inverter_repair',
      title: 'Sửa chữa biến tần chuyên sâu',
      category: 'Biến tần công nghiệp',
      summary:
          'Kiểm tra chuyên sâu bo công suất, IGBT và mạch điều khiển; thay linh kiện chính hãng, test tải chuẩn xưởng và cấp bảo hành điện tử.',
      highlights: [
        'Chẩn đoán lỗi chuyên sâu',
        'Test tải đầy đủ',
        'Bảo hành điện tử',
      ],
      icon: LucideIcons.cpu,
      accentColor: AppColors.brandNavy,
      scopeHint: 'VD: Biến tần Yaskawa A1000 15kW, báo lỗi OC...',
    ),
    CustomerServiceOption(
      id: 'solar_install',
      cardKey: 'service_card_solar_install',
      title: 'Lắp đặt hệ thống năng lượng mặt trời',
      category: 'Điện mặt trời',
      summary:
          'Khảo sát hiện trường, thiết kế giải pháp tối ưu công suất, thi công lắp đặt và đấu nối hệ thống điện mặt trời trọn gói cho doanh nghiệp và dân dụng.',
      highlights: [
        'Khảo sát & thiết kế',
        'Thi công chuẩn an toàn',
        'Nghiệm thu bàn giao',
      ],
      icon: LucideIcons.sun,
      accentColor: Color(0xFFD97706),
      scopeHint: 'VD: Hệ điện mặt trời áp mái 50kWp cho nhà xưởng...',
    ),
    CustomerServiceOption(
      id: 'onsite_maintenance',
      cardKey: 'service_card_onsite_maintenance',
      title: 'Dịch vụ bảo dưỡng tận nơi',
      category: 'Kỹ thuật tận xưởng',
      summary:
          'Kỹ thuật viên đến trực tiếp nhà xưởng vệ sinh công nghiệp, đo kiểm cách điện, siết đấu nối và căn chỉnh thông số biến tần, tủ điện định kỳ.',
      highlights: [
        'KTV đến tận nơi',
        'Vệ sinh & đo kiểm',
        'Phòng ngừa dừng máy',
      ],
      icon: LucideIcons.wrench,
      accentColor: AppColors.brandBlue,
      scopeHint: 'VD: 04 tủ biến tần dây chuyền ép nhựa tại KCN...',
    ),
    CustomerServiceOption(
      id: 'solar_om',
      cardKey: 'service_card_solar_om',
      title: 'Vận hành bảo trì hệ thống năng lượng mặt trời',
      category: 'O&M định kỳ',
      summary:
          'Giám sát hiệu suất vận hành O&M, vệ sinh dàn tấm pin, kiểm tra inverter và tủ AC/DC định kỳ giúp tối ưu sản lượng và kéo dài tuổi thọ hệ thống.',
      highlights: [
        'Giám sát hiệu suất O&M',
        'Vệ sinh dàn tấm pin',
        'Bảo trì inverter định kỳ',
      ],
      icon: LucideIcons.activity,
      accentColor: Color(0xFF059669),
      scopeHint: 'VD: Hệ thống solar 200kWp, cần gói O&M theo quý...',
    ),
  ];

  @override
  State<CustomerServiceBookingPage> createState() =>
      _CustomerServiceBookingPageState();
}

class _CustomerServiceBookingPageState
    extends State<CustomerServiceBookingPage> {
  List<CustomerServiceOption> get _resolvedServices {
    final items = widget.catalogItems;
    if (items == null || items.isEmpty) {
      return CustomerServiceBookingPage.services;
    }
    const accents = <String, Color>{
      'wrench': AppColors.brandNavy,
      'settings': AppColors.brandBlue,
      'shield': Color(0xFF059669),
      'headset': Color(0xFFD97706),
    };
    return items.map((item) {
      final safeCode = item.code.isNotEmpty ? item.code : item.id;
      return CustomerServiceOption(
        id: safeCode,
        cardKey: 'service_card_$safeCode',
        title: item.title,
        category: item.processingTime,
        summary: item.description.isNotEmpty
            ? item.description
            : item.subtitle,
        highlights: item.highlights,
        icon: item.iconData,
        accentColor: accents[item.iconKey.toLowerCase()] ?? AppColors.brandBlue,
        scopeHint: 'VD: Model biến tần, công suất, tình trạng hiện tại...',
      );
    }).toList();
  }

  ServiceCatalogItem _toCatalogItem(CustomerServiceOption service) {
    final items = widget.catalogItems;
    if (items != null) {
      for (final item in items) {
        if (item.code == service.id || item.id == service.id) {
          return item;
        }
      }
    }
    return ServiceCatalogItem(
      id: service.id,
      code: service.id,
      title: service.title,
      subtitle: service.category,
      description: service.summary,
      highlights: service.highlights,
      processingTime: 'Trong 24 - 48 giờ',
      iconKey: 'wrench',
    );
  }

  void _openServiceDetail(CustomerServiceOption service) {
    final catalogItem = _toCatalogItem(service);
    if (widget.onOpenServiceDetail != null) {
      widget.onOpenServiceDetail!(catalogItem);
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CustomerServiceDetailPage(
          service: catalogItem,
          baseUrl: widget.baseUrl,
          onBookNow: () => _openBookingSheet(service),
          onContactConsult: widget.onCallHotline,
        ),
      ),
    );
  }

  Future<void> _openBookingSheet(CustomerServiceOption service) async {
    if (widget.onRequireLogin != null &&
        !widget.onRequireLogin!('đặt lịch ${service.title}')) {
      return;
    }
    final resultCode = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ServiceBookingSheet(
        service: service,
        defaultAddress: widget.defaultAddress.trim(),
      ),
    );

    if (resultCode != null && mounted) {
      await _showBookingSuccessDialog(
        serviceTitle: service.title,
        requestCode: resultCode,
      );
    }
  }

  Future<void> _showBookingSuccessDialog({
    required String serviceTitle,
    required String requestCode,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          key: const ValueKey('service_booking_success_dialog'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.checkCircle2,
                  color: AppColors.success,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đặt dịch vụ thành công',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Yêu cầu "$serviceTitle" của bạn đã được chuyển tới bộ phận kỹ thuật LikeNew.',
                style: TextStyle(
                  fontSize: 13,
                  color: textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.brandNavy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Text(
                      'Mã tiếp nhận:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        requestCode,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? AppColors.brandCyan
                              : AppColors.brandNavy,
                        ),
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                widget.onOpenChat();
              },
              child: const Text('Chat kỹ thuật'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandNavy,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Đóng'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildServiceCard(CustomerServiceOption service, bool isDark) {
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final accent = isDark ? AppColors.brandCyan : service.accentColor;

    return Container(
      key: ValueKey(service.cardKey),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openServiceDetail(service),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(service.icon, size: 22, color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              service.category,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            service.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  service.summary,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: service.highlights.map((tag) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.backgroundDark
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.check,
                            size: 12,
                            color: accent,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              tag,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: ValueKey('${service.cardKey}_detail_btn'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: accent,
                          side: BorderSide(color: border),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () => _openServiceDetail(service),
                        child: const Text(
                          'Xem chi tiết',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        key: ValueKey('${service.cardKey}_book_btn'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: OrderManagerPalette.primaryDark,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () => _openBookingSheet(service),
                        icon: const Icon(LucideIcons.calendarCheck, size: 15),
                        label: const Text(
                          'Đặt lịch',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConsultFooterCard(bool isDark) {
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final iconColor = isDark ? AppColors.brandCyan : AppColors.brandNavy;

    return Container(
      key: const ValueKey('service_booking_consult_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.headset, size: 18, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Cần tư vấn giải pháp trước khi đặt?',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Đội ngũ kỹ sư LikeNew hỗ trợ khảo sát kỹ thuật và báo giá nhanh qua hotline ${widget.hotlineLabel}.',
            style: TextStyle(
              fontSize: 12,
              color: textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: iconColor,
                    side: BorderSide(color: border),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: widget.onCallHotline,
                  icon: const Icon(LucideIcons.phoneCall, size: 15),
                  label: const Text(
                    'Gọi hotline',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: iconColor,
                    side: BorderSide(color: border),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: widget.onOpenChat,
                  icon: const Icon(LucideIcons.messageCircle, size: 15),
                  label: const Text(
                    'Chat kỹ thuật',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    final listView = ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Text(
          'Chọn dịch vụ kỹ thuật',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Chọn gói dịch vụ phù hợp để xem chi tiết hoặc đặt lịch khảo sát, sửa chữa, bảo trì trực tiếp cùng đội kỹ sư LikeNew.',
          style: TextStyle(
            fontSize: 12.5,
            color: textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        for (final service in _resolvedServices) ...[
          _buildServiceCard(service, isDark),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        _buildConsultFooterCard(isDark),
      ],
    );

    final content = widget.onRefresh != null
        ? RefreshIndicator(
            onRefresh: widget.onRefresh!,
            color: AppColors.brandBlue,
            child: listView,
          )
        : listView;

    if (widget.embedded) {
      return KeyedSubtree(
        key: const ValueKey('customer_service_booking_page'),
        child: content,
      );
    }

    return Scaffold(
      key: const ValueKey('customer_service_booking_page'),
      backgroundColor: isDark
          ? AppColors.backgroundDark
          : OrderManagerPalette.surfaceLight,
      appBar: AppBar(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: SoftNavyHeaderBackground.foregroundColor(isDark),
        systemOverlayStyle: SoftNavyHeaderBackground.overlayStyle(isDark),
        flexibleSpace: CustomerProfileView.buildHeaderBackground(isDark),
        title: const Text(
          'Đặt dịch vụ',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: CustomerProfileView.buildHeaderAmbientTransition(isDark),
          ),
          content,
        ],
      ),
    );
  }
}

class _ServiceBookingSheet extends StatefulWidget {
  const _ServiceBookingSheet({
    required this.service,
    required this.defaultAddress,
  });

  final CustomerServiceOption service;
  final String defaultAddress;

  @override
  State<_ServiceBookingSheet> createState() => _ServiceBookingSheetState();
}

class _ServiceBookingSheetState extends State<_ServiceBookingSheet> {
  static const List<String> _scheduleOptions = [
    'Sớm nhất',
    'Ngày mai',
    'Trong tuần này',
    'Chọn ngày',
  ];

  late final TextEditingController _scopeCtrl = TextEditingController();
  late final TextEditingController _addressCtrl = TextEditingController(
    text: widget.defaultAddress,
  );
  late final TextEditingController _notesCtrl = TextEditingController();

  String _selectedSchedule = _scheduleOptions.first;
  DateTime? _customDate;
  bool _isSubmitting = false;
  String? _formError;

  @override
  void dispose() {
    _scopeCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _customDate ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 180)),
    );
    if (picked != null && mounted) {
      setState(() {
        _customDate = picked;
        _selectedSchedule = 'Chọn ngày';
      });
    }
  }

  Future<void> _handleSubmit() async {
    final notes = _notesCtrl.text.trim();
    final scope = _scopeCtrl.text.trim();
    final address = _addressCtrl.text.trim();

    if (notes.isEmpty) {
      setState(() {
        _formError =
            'Vui lòng nhập yêu cầu chi tiết để kỹ thuật viên hỗ trợ chính xác.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _formError = null;
    });

    final scheduleSummary = _selectedSchedule == 'Chọn ngày' && _customDate != null
        ? 'Ngày ${_formatDate(_customDate!)}'
        : _selectedSchedule;

    try {
      final api = context.read<AuthProvider>().api;
      final rawDeviceName = '[Dịch vụ] ${widget.service.title}';
      final deviceName = rawDeviceName.length > 200
          ? rawDeviceName.substring(0, 200)
          : rawDeviceName;

      final descBuffer = StringBuffer()
        ..writeln('Dịch vụ đăng ký: ${widget.service.title}')
        ..writeln('Thời gian mong muốn: $scheduleSummary');
      if (scope.isNotEmpty) {
        descBuffer.writeln('Thiết bị / Quy mô: $scope');
      }
      if (address.isNotEmpty) {
        descBuffer.writeln('Địa chỉ thực hiện: $address');
      }
      descBuffer.writeln('Yêu cầu chi tiết: $notes');

      final rawDescription = descBuffer.toString().trim();
      final issueDescription = rawDescription.length > 4000
          ? rawDescription.substring(0, 4000)
          : rawDescription;

      final res = await api.post(
        '/api/v1/customer/repair-requests',
        body: {
          'deviceName': deviceName,
          'deviceType': 'Dịch vụ kỹ thuật',
          'issueDescription': issueDescription,
          'priority': 'NORMAL',
        },
      );

      String reqCode =
          'DV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      if (res is Map && res['requestCode'] != null) {
        reqCode = res['requestCode'].toString();
      } else if (res is Map &&
          res['data'] is Map &&
          res['data']['requestCode'] != null) {
        reqCode = res['data']['requestCode'].toString();
      }

      if (mounted) {
        Navigator.of(context).pop(reqCode);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _formError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _formError = 'Không thể gửi yêu cầu lúc này. Vui lòng thử lại.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final fieldBg =
        isDark ? AppColors.backgroundDark : const Color(0xFFF8FAFC);
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final accent = isDark ? AppColors.brandCyan : widget.service.accentColor;

    InputDecoration buildDecoration(String hint) {
      return InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: textSecondary, fontSize: 13),
        filled: true,
        fillColor: fieldBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: OrderManagerPalette.primary,
            width: 1.5,
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        key: const ValueKey('service_booking_sheet'),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(widget.service.icon, size: 20, color: accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ĐẶT LỊCH DỊCH VỤ',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.service.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: Icon(
                      LucideIcons.x,
                      size: 20,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: border),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Thiết bị / Công suất / Quy mô (tuỳ chọn)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: const ValueKey('service_booking_scope_input'),
                      controller: _scopeCtrl,
                      style: TextStyle(color: textPrimary, fontSize: 13.5),
                      decoration: buildDecoration(widget.service.scopeHint),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Thời gian mong muốn',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _scheduleOptions.map((option) {
                        final isSelected = _selectedSchedule == option;
                        final chipLabel =
                            option == 'Chọn ngày' && _customDate != null
                                ? _formatDate(_customDate!)
                                : option;
                        return ChoiceChip(
                          label: Text(
                            chipLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? Colors.white : textPrimary,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: isDark
                              ? AppColors.brandBlue
                              : AppColors.brandNavy,
                          backgroundColor: fieldBg,
                          side: BorderSide(
                            color: isSelected
                                ? (isDark
                                    ? AppColors.brandBlue
                                    : AppColors.brandNavy)
                                : border,
                          ),
                          showCheckmark: false,
                          onSelected: (_) {
                            if (option == 'Chọn ngày') {
                              _pickCustomDate();
                            } else {
                              setState(() {
                                _selectedSchedule = option;
                              });
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Địa chỉ thực hiện',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: const ValueKey('service_booking_address_input'),
                      controller: _addressCtrl,
                      style: TextStyle(color: textPrimary, fontSize: 13.5),
                      decoration: buildDecoration(
                        'Nhập địa chỉ nhà xưởng / công trình...',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Yêu cầu chi tiết *',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: const ValueKey('service_booking_notes_input'),
                      controller: _notesCtrl,
                      maxLines: 3,
                      style: TextStyle(color: textPrimary, fontSize: 13.5),
                      decoration: buildDecoration(
                        'Mô tả nhu cầu, hiện trạng thiết bị hoặc lưu ý cho đội kỹ thuật...',
                      ),
                    ),
                    if (_formError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.alertCircle,
                              size: 16,
                              color: AppColors.error,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _formError!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        key: const ValueKey('service_booking_submit_btn'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: OrderManagerPalette.primaryDark,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: _isSubmitting ? null : _handleSubmit,
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(LucideIcons.send, size: 16),
                        label: Text(
                          _isSubmitting
                              ? 'Đang gửi yêu cầu...'
                              : 'Gửi yêu cầu đặt dịch vụ',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
