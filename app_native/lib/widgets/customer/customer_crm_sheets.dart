import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../models/customer.dart';
import '../../models/customer_feedback.dart';
import '../../models/repair_order.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../modal_top_bar.dart';
import '../status_badge.dart';

/// Design tokens aligned with the Inverter Like New CRM Customer Profile spec.
class CustomerCrmPalette {
  const CustomerCrmPalette._();

  static const Color backgroundLight = Color(0xFFF5F8FC);
  static const Color primary = Color(0xFF304A75);
  static const Color secondary = Color(0xFF536D9D);
  static const Color accent = Color(0xFF2479DB);
  static const Color success = Color(0xFF16A34A);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color successFg = Color(0xFF166534);
  static const Color warning = Color(0xFFD97706);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color warningFg = Color(0xFF92400E);
  static const Color error = Color(0xFFDC4444);
  static const Color errorBg = Color(0xFFFEE2E2);
  static const Color errorFg = Color(0xFF991B1B);
}

enum WarrantyHealthStatus { active, expiringSoon, expired, none }

class CustomerDeviceRecord {
  final String orderId;
  final String orderNumber;
  final String deviceName;
  final String? deviceType;
  final String? serialNumber;
  final bool underWarranty;
  final DateTime? warrantyExpiry;
  final String? description;
  final RepairOrderStatus status;
  final String? assignedToName;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? installLocation;

  const CustomerDeviceRecord({
    required this.orderId,
    required this.orderNumber,
    required this.deviceName,
    this.deviceType,
    this.serialNumber,
    required this.underWarranty,
    this.warrantyExpiry,
    this.description,
    required this.status,
    this.assignedToName,
    required this.createdAt,
    this.updatedAt,
    this.installLocation,
  });

  String get warrantyCode => 'BH-$orderNumber';

  int? get remainingWarrantyDays {
    if (!underWarranty || warrantyExpiry == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiry = DateTime(
      warrantyExpiry!.year,
      warrantyExpiry!.month,
      warrantyExpiry!.day,
    );
    return expiry.difference(today).inDays;
  }

  WarrantyHealthStatus get warrantyHealth {
    if (!underWarranty) return WarrantyHealthStatus.none;
    final days = remainingWarrantyDays;
    if (days == null) return WarrantyHealthStatus.active;
    if (days <= 0) return WarrantyHealthStatus.expired;
    if (days <= 30) return WarrantyHealthStatus.expiringSoon;
    return WarrantyHealthStatus.active;
  }

  String get warrantyDurationLabel {
    if (!underWarranty) return 'Không bảo hành';
    if (warrantyExpiry == null) return 'Theo phiếu bảo hành';
    final totalDays = warrantyExpiry!.difference(createdAt).inDays;
    if (totalDays <= 0) return 'Theo tiêu chuẩn';
    final months = (totalDays / 30).round();
    if (months >= 1) return '$months tháng';
    return '$totalDays ngày';
  }
}

class CustomerActivityEvent {
  final DateTime timestamp;
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;

  const CustomerActivityEvent({
    required this.timestamp,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.color,
  });
}

List<CustomerActivityEvent> buildCustomerActivityTimeline({
  required Customer customer,
  required List<RepairOrder> orders,
  required List<CustomerFeedback> feedbacks,
}) {
  final events = <CustomerActivityEvent>[];

  for (final order in orders) {
    events.add(
      CustomerActivityEvent(
        timestamp: order.createdAt,
        title: 'Tiếp nhận thiết bị: ${order.deviceName}',
        subtitle: 'Đơn ${order.orderNumber}',
        icon: LucideIcons.clipboardPlus,
        color: CustomerCrmPalette.accent,
      ),
    );

    if (order.status == RepairOrderStatus.checking ||
        order.status == RepairOrderStatus.checked ||
        order.status == RepairOrderStatus.inProgress) {
      events.add(
        CustomerActivityEvent(
          timestamp: order.updatedAt ?? order.createdAt,
          title: order.assignedToName != null &&
                  order.assignedToName!.trim().isNotEmpty
              ? 'Kỹ thuật viên ${order.assignedToName} đang xử lý'
              : 'Đang kiểm tra / sửa chữa thiết bị',
          subtitle: '${order.orderNumber} • ${order.deviceName}',
          icon: LucideIcons.wrench,
          color: CustomerCrmPalette.warning,
        ),
      );
    }

    if (order.status == RepairOrderStatus.completed ||
        order.status == RepairOrderStatus.delivered) {
      events.add(
        CustomerActivityEvent(
          timestamp: order.updatedAt ?? order.createdAt,
          title: order.status == RepairOrderStatus.delivered
              ? 'Bàn giao thiết bị cho khách hàng'
              : 'Hoàn thành sửa chữa thiết bị',
          subtitle: '${order.orderNumber} • ${order.deviceName}',
          icon: LucideIcons.circleCheck,
          color: CustomerCrmPalette.success,
        ),
      );
    }

    final hasWarranty =
        order.underWarranty || order.devices.any((d) => d.underWarranty);
    if (hasWarranty) {
      events.add(
        CustomerActivityEvent(
          timestamp: order.updatedAt ?? order.createdAt,
          title: 'Kích hoạt bảo hành điện tử',
          subtitle: 'BH-${order.orderNumber} • ${order.deviceName}',
          icon: LucideIcons.shieldCheck,
          color: CustomerCrmPalette.success,
        ),
      );
    }
  }

  for (final fb in feedbacks) {
    final parsed = DateTime.tryParse(fb.createdAt);
    if (parsed != null) {
      events.add(
        CustomerActivityEvent(
          timestamp: parsed.toLocal(),
          title: 'Khách hàng gửi ${fb.typeName.toLowerCase()}',
          subtitle: fb.content.trim().isNotEmpty ? fb.content.trim() : null,
          icon: fb.isUrgent
              ? LucideIcons.triangleAlert
              : LucideIcons.messageSquareQuote,
          color: fb.isUrgent
              ? CustomerCrmPalette.error
              : CustomerCrmPalette.warning,
        ),
      );
    }
  }

  if (customer.createdAt != null) {
    events.add(
      CustomerActivityEvent(
        timestamp: customer.createdAt!,
        title: 'Tạo hồ sơ khách hàng',
        subtitle: '${customer.customerCode} • ${customer.typeLabel}',
        icon: LucideIcons.userPlus,
        color: CustomerCrmPalette.primary,
      ),
    );
  }

  events.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return events;
}

({String label, Color bg, Color fg, IconData icon}) warrantyBadgeStyle(
  WarrantyHealthStatus health, {
  required bool isDark,
}) {
  switch (health) {
    case WarrantyHealthStatus.active:
      return (
        label: 'Còn hiệu lực',
        bg: isDark
            ? CustomerCrmPalette.success.withValues(alpha: 0.18)
            : CustomerCrmPalette.successBg,
        fg: isDark ? const Color(0xFF4ADE80) : CustomerCrmPalette.successFg,
        icon: LucideIcons.shieldCheck,
      );
    case WarrantyHealthStatus.expiringSoon:
      return (
        label: 'Sắp hết hạn',
        bg: isDark
            ? CustomerCrmPalette.warning.withValues(alpha: 0.18)
            : CustomerCrmPalette.warningBg,
        fg: isDark ? const Color(0xFFFBBF24) : CustomerCrmPalette.warningFg,
        icon: LucideIcons.clockAlert,
      );
    case WarrantyHealthStatus.expired:
      return (
        label: 'Hết hạn',
        bg: isDark
            ? CustomerCrmPalette.error.withValues(alpha: 0.18)
            : CustomerCrmPalette.errorBg,
        fg: isDark ? const Color(0xFFF87171) : CustomerCrmPalette.errorFg,
        icon: LucideIcons.shieldOff,
      );
    case WarrantyHealthStatus.none:
      return (
        label: 'Không bảo hành',
        bg: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFFF1F5F9),
        fg: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
        icon: LucideIcons.shield,
      );
  }
}

/// Shows detailed device specs, install location, repair/maintenance history, and warranty status.
Future<void> showCustomerDeviceDetailSheet(
  BuildContext context, {
  required CustomerDeviceRecord device,
  required List<RepairOrder> relatedOrders,
  required ValueChanged<String> onOpenOrder,
  VoidCallback? onOpenWarrantyBook,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CustomerDeviceDetailSheet(
      device: device,
      relatedOrders: relatedOrders,
      onOpenOrder: onOpenOrder,
      onOpenWarrantyBook: onOpenWarrantyBook,
    ),
  );
}

class _CustomerDeviceDetailSheet extends StatelessWidget {
  const _CustomerDeviceDetailSheet({
    required this.device,
    required this.relatedOrders,
    required this.onOpenOrder,
    this.onOpenWarrantyBook,
  });

  final CustomerDeviceRecord device;
  final List<RepairOrder> relatedOrders;
  final ValueChanged<String> onOpenOrder;
  final VoidCallback? onOpenWarrantyBook;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF172033);
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final warrantyStyle = warrantyBadgeStyle(
      device.warrantyHealth,
      isDark: isDark,
    );
    final dateFmt = DateFormat('dd/MM/yyyy');

    return Container(
      key: const ValueKey('device-detail-sheet'),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.backgroundDark
            : CustomerCrmPalette.backgroundLight,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ModalTopBar(title: 'Chi tiết thiết bị'),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Device identity card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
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
                                  color: CustomerCrmPalette.accent.withValues(
                                    alpha: isDark ? 0.18 : 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  LucideIcons.cpu,
                                  size: 22,
                                  color: isDark
                                      ? const Color(0xFF60A5FA)
                                      : CustomerCrmPalette.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      device.deviceName,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary,
                                      ),
                                    ),
                                    if (device.deviceType != null &&
                                        device.deviceType!.trim().isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          device.deviceType!,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: textSecondary,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge(status: device.status, size: 'sm'),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Divider(height: 1, color: border),
                          const SizedBox(height: 12),
                          _specRow(
                            context,
                            icon: LucideIcons.hash,
                            label: 'Serial Number',
                            value: device.serialNumber?.trim().isNotEmpty == true
                                ? device.serialNumber!
                                : 'Chưa cập nhật',
                            copyable:
                                device.serialNumber?.trim().isNotEmpty == true,
                            isMetric: true,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                          _specRow(
                            context,
                            icon: LucideIcons.calendar,
                            label: 'Ngày tiếp nhận',
                            value: dateFmt.format(device.createdAt),
                            isMetric: true,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                          _specRow(
                            context,
                            icon: LucideIcons.mapPin,
                            label: 'Địa điểm lắp đặt',
                            value:
                                device.installLocation?.trim().isNotEmpty == true
                                    ? device.installLocation!
                                    : 'Chưa cập nhật địa điểm',
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                          _specRow(
                            context,
                            icon: LucideIcons.shieldCheck,
                            label: 'Trạng thái bảo hành',
                            value: warrantyStyle.label,
                            valueColor: warrantyStyle.fg,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                          if (device.description != null &&
                              device.description!.trim().isNotEmpty)
                            _specRow(
                              context,
                              icon: LucideIcons.fileText,
                              label: 'Ghi chú kỹ thuật',
                              value: device.description!.trim(),
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Repair & maintenance history card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.history,
                                size: 17,
                                color: isDark
                                    ? const Color(0xFF60A5FA)
                                    : CustomerCrmPalette.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Lịch sử sửa chữa & bảo trì (${relatedOrders.length})',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Divider(height: 1, color: border),
                          const SizedBox(height: 8),
                          for (final order in relatedOrders) ...[
                            InkWell(
                              onTap: () {
                                Navigator.of(context).pop();
                                onOpenOrder(order.id);
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                  horizontal: 4,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            order.orderNumber,
                                            style: AppTypography.metric(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: isDark
                                                  ? const Color(0xFF60A5FA)
                                                  : CustomerCrmPalette.accent,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            [
                                              dateFmt.format(order.createdAt),
                                              if (order.assignedToName != null &&
                                                  order.assignedToName!
                                                      .trim()
                                                      .isNotEmpty)
                                                'KTV: ${order.assignedToName}',
                                            ].join(' • '),
                                            style: AppTypography.metric(
                                              fontSize: 12,
                                              color: textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    StatusBadge(
                                      status: order.status,
                                      size: 'sm',
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      LucideIcons.chevronRight,
                                      size: 15,
                                      color: textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (order != relatedOrders.last)
                              Divider(height: 1, color: border),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Action buttons
                    Row(
                      children: [
                        if (device.underWarranty &&
                            onOpenWarrantyBook != null) ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                foregroundColor: isDark
                                    ? const Color(0xFF60A5FA)
                                    : CustomerCrmPalette.primary,
                                side: BorderSide(
                                  color: isDark
                                      ? const Color(0xFF60A5FA)
                                      : CustomerCrmPalette.accent,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              onPressed: () {
                                Navigator.of(context).pop();
                                onOpenWarrantyBook!();
                              },
                              icon: const Icon(
                                LucideIcons.shieldCheck,
                                size: 15,
                              ),
                              label: const Text('Sổ bảo hành'),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              backgroundColor: CustomerCrmPalette.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(context).pop();
                              onOpenOrder(device.orderId);
                            },
                            icon: const Icon(
                              LucideIcons.clipboardList,
                              size: 15,
                            ),
                            label: const Text('Mở đơn hàng'),
                          ),
                        ),
                      ],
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

  Widget _specRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required Color textPrimary,
    required Color textSecondary,
    Color? valueColor,
    bool isMetric = false,
    bool copyable = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 14, color: textSecondary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11.5, color: textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: isMetric
                      ? AppTypography.metric(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: valueColor ?? textPrimary,
                        )
                      : TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: valueColor ?? textPrimary,
                        ),
                ),
              ],
            ),
          ),
          if (copyable)
            IconButton(
              icon: const Icon(
                LucideIcons.copy,
                size: 14,
                color: CustomerCrmPalette.accent,
              ),
              tooltip: 'Sao chép $label',
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Đã sao chép $label'),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// Digital Electronic Warranty Book bottom sheet for a customer's warrantied device.
Future<void> showElectronicWarrantyBookSheet(
  BuildContext context, {
  required Customer customer,
  required CustomerDeviceRecord device,
  required ValueChanged<String> onOpenOrder,
  required VoidCallback onOpenFeedback,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ElectronicWarrantyBookSheet(
      customer: customer,
      device: device,
      onOpenOrder: onOpenOrder,
      onOpenFeedback: onOpenFeedback,
    ),
  );
}

class _ElectronicWarrantyBookSheet extends StatelessWidget {
  const _ElectronicWarrantyBookSheet({
    required this.customer,
    required this.device,
    required this.onOpenOrder,
    required this.onOpenFeedback,
  });

  final Customer customer;
  final CustomerDeviceRecord device;
  final ValueChanged<String> onOpenOrder;
  final VoidCallback onOpenFeedback;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF172033);
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final style = warrantyBadgeStyle(device.warrantyHealth, isDark: isDark);
    final dateFmt = DateFormat('dd/MM/yyyy');
    final days = device.remainingWarrantyDays;

    return Container(
      key: const ValueKey('electronic-warranty-sheet'),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.backgroundDark
            : CustomerCrmPalette.backgroundLight,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ModalTopBar(title: 'Sổ bảo hành điện tử'),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Certificate Header Banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            CustomerCrmPalette.primary,
                            CustomerCrmPalette.accent,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                LucideIcons.shieldCheck,
                                color: Colors.white,
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  device.warrantyCode,
                                  style: AppTypography.metric(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  style.label,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            device.deviceName,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          if (device.serialNumber != null &&
                              device.serialNumber!.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                'SN: ${device.serialNumber}',
                                style: AppTypography.metric(
                                  fontSize: 12.5,
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ),
                          if (days != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                days > 0
                                    ? 'Còn $days ngày bảo hành'
                                    : 'Đã hết hạn ${days.abs()} ngày',
                                style: AppTypography.metric(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Certificate Details Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        children: [
                          _row('Khách hàng', customer.name, textPrimary, textSecondary),
                          _row('Mã khách hàng', customer.customerCode, textPrimary, textSecondary, metric: true),
                          _row('Mã đơn hàng', device.orderNumber, textPrimary, textSecondary, metric: true),
                          _row('Ngày bắt đầu', dateFmt.format(device.createdAt), textPrimary, textSecondary, metric: true),
                          _row(
                            'Ngày kết thúc',
                            device.warrantyExpiry != null
                                ? dateFmt.format(device.warrantyExpiry!)
                                : 'Theo phiếu bảo hành',
                            textPrimary,
                            textSecondary,
                            metric: device.warrantyExpiry != null,
                          ),
                          _row('Thời hạn', device.warrantyDurationLabel, textPrimary, textSecondary, metric: true, isLast: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Policy card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                LucideIcons.info,
                                size: 15,
                                color: CustomerCrmPalette.accent,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Quyền lợi & Điều kiện bảo hành',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '• Miễn phí kiểm tra và sửa chữa các lỗi kỹ thuật thuộc phạm vi bảo hành linh kiện đã thay thế.\n'
                            '• Tem niêm phong bảo hành của Inverter Like New phải còn nguyên vẹn.\n'
                            '• Hỗ trợ kỹ thuật 24/7 khi thiết bị gặp sự cố vận hành.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Bottom actions
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              foregroundColor: isDark
                                  ? const Color(0xFF60A5FA)
                                  : CustomerCrmPalette.primary,
                              side: BorderSide(
                                color: isDark
                                    ? const Color(0xFF60A5FA)
                                    : CustomerCrmPalette.accent,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(context).pop();
                              onOpenFeedback();
                            },
                            icon: const Icon(
                              LucideIcons.messageSquareQuote,
                              size: 15,
                            ),
                            label: const Text('Yêu cầu BH'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              backgroundColor: CustomerCrmPalette.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(context).pop();
                              onOpenOrder(device.orderId);
                            },
                            icon: const Icon(
                              LucideIcons.clipboardList,
                              size: 15,
                            ),
                            label: const Text('Xem đơn hàng'),
                          ),
                        ),
                      ],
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

  Widget _row(
    String label,
    String value,
    Color textPrimary,
    Color textSecondary, {
    bool metric = false,
    bool isLast = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(fontSize: 12.5, color: textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: metric
                  ? AppTypography.metric(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    )
                  : TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
