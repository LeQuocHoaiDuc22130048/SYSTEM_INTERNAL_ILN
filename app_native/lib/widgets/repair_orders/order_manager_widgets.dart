import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../models/repair_order.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../status_badge.dart';

/// Stitch design palette tokens from "Inverter Service Order Manager UI".
class OrderManagerPalette {
  const OrderManagerPalette._();

  static const Color primary = Color(0xFF007BFF);
  static const Color primaryDark = Color(0xFF0056B3);
  static const Color primaryLight = Color(0xFFE8F2FF);
  static const Color surfaceLight = Color(0xFFF7F9FC);
  static const Color surfaceSecondaryLight = Color(0xFFF1F4F9);
  static const Color onSurfaceLight = Color(0xFF172033);
  static const Color outlineSubtleLight = Color(0xFFEDF2F7);

  static const Color pendingBgLight = Color(0xFFFEF3C7);
  static const Color pendingFgLight = Color(0xFF92400E);
  static const Color pendingAccent = Color(0xFFF59E0B);

  static const Color inProgressBgLight = Color(0xFFDBEAFE);
  static const Color inProgressFgLight = Color(0xFF1E40AF);

  static const Color completedBgLight = Color(0xFFDCFCE7);
  static const Color completedFgLight = Color(0xFF166534);
  static const Color completedAccent = Color(0xFF16A34A);

  static const Color cancelledBgLight = Color(0xFFFEE2E2);
  static const Color cancelledFgLight = Color(0xFF991B1B);
}

enum OrderSummaryBucket { total, pending, inProgress, completed }

/// 4-column horizontal KPI summary cards from Stitch "OrderSummarySection".
class OrderSummarySection extends StatelessWidget {
  const OrderSummarySection({
    super.key,
    required this.isDark,
    required this.totalCount,
    required this.pendingCount,
    required this.inProgressCount,
    required this.completedCount,
    required this.hasMoreOrders,
    required this.activeBucket,
    required this.onSelectBucket,
  });

  final bool isDark;
  final int totalCount;
  final int pendingCount;
  final int inProgressCount;
  final int completedCount;
  final bool hasMoreOrders;
  final OrderSummaryBucket? activeBucket;
  final ValueChanged<OrderSummaryBucket> onSelectBucket;

  String _formatCount(int value, {bool exact = false}) {
    if (exact || !hasMoreOrders) return '$value';
    return '$value+';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const ValueKey('order-summary-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _SummaryKpiCard(
            key: const ValueKey('order-summary-total'),
            label: 'Tổng đơn hàng',
            value: _formatCount(totalCount, exact: true),
            icon: Icons.assignment_rounded,
            isDark: isDark,
            selected: activeBucket == OrderSummaryBucket.total,
            cardBackground: isDark ? AppColors.surfaceDark : Colors.white,
            iconBackground: Colors.transparent,
            iconColor: isDark
                ? const Color(0xFF60A5FA)
                : OrderManagerPalette.primaryDark,
            valueColor: isDark
                ? AppColors.textPrimaryDark
                : OrderManagerPalette.onSurfaceLight,
            selectedBorderColor: OrderManagerPalette.primaryDark,
            filledIconOnly: true,
            onTap: () => onSelectBucket(OrderSummaryBucket.total),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryKpiCard(
            key: const ValueKey('order-summary-pending'),
            label: 'Chờ xử lý',
            value: _formatCount(pendingCount),
            icon: Icons.access_time_filled_rounded,
            isDark: isDark,
            selected: activeBucket == OrderSummaryBucket.pending,
            cardBackground: isDark
                ? OrderManagerPalette.pendingAccent.withValues(alpha: 0.14)
                : OrderManagerPalette.pendingBgLight.withValues(alpha: 0.55),
            iconBackground: Colors.transparent,
            iconColor: OrderManagerPalette.pendingAccent,
            valueColor: isDark
                ? const Color(0xFFFBBF24)
                : OrderManagerPalette.pendingFgLight,
            selectedBorderColor: OrderManagerPalette.pendingAccent,
            filledIconOnly: true,
            onTap: () => onSelectBucket(OrderSummaryBucket.pending),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryKpiCard(
            key: const ValueKey('order-summary-in-progress'),
            label: 'Đang thực hiện',
            value: _formatCount(inProgressCount),
            icon: Icons.build_rounded,
            isDark: isDark,
            selected: activeBucket == OrderSummaryBucket.inProgress,
            cardBackground: isDark
                ? OrderManagerPalette.primary.withValues(alpha: 0.14)
                : OrderManagerPalette.inProgressBgLight.withValues(alpha: 0.5),
            iconBackground: Colors.transparent,
            iconColor: isDark
                ? const Color(0xFF60A5FA)
                : OrderManagerPalette.primary,
            valueColor: isDark
                ? AppColors.textPrimaryDark
                : OrderManagerPalette.onSurfaceLight,
            selectedBorderColor: OrderManagerPalette.primary,
            filledIconOnly: true,
            onTap: () => onSelectBucket(OrderSummaryBucket.inProgress),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryKpiCard(
            key: const ValueKey('order-summary-completed'),
            label: 'Hoàn thành',
            value: _formatCount(completedCount),
            icon: Icons.check_circle_rounded,
            isDark: isDark,
            selected: activeBucket == OrderSummaryBucket.completed,
            cardBackground: isDark
                ? OrderManagerPalette.completedAccent.withValues(alpha: 0.14)
                : OrderManagerPalette.completedBgLight.withValues(alpha: 0.55),
            iconBackground: Colors.transparent,
            iconColor: OrderManagerPalette.completedAccent,
            valueColor: isDark
                ? AppColors.textPrimaryDark
                : OrderManagerPalette.onSurfaceLight,
            selectedBorderColor: OrderManagerPalette.completedAccent,
            filledIconOnly: true,
            onTap: () => onSelectBucket(OrderSummaryBucket.completed),
          ),
        ),
      ],
    );
  }
}

class _SummaryKpiCard extends StatelessWidget {
  const _SummaryKpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.isDark,
    required this.selected,
    required this.cardBackground,
    required this.iconBackground,
    required this.iconColor,
    required this.valueColor,
    required this.selectedBorderColor,
    required this.onTap,
    this.filledIconOnly = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool isDark;
  final bool selected;
  final Color cardBackground;
  final Color iconBackground;
  final Color iconColor;
  final Color valueColor;
  final Color selectedBorderColor;
  final VoidCallback onTap;
  final bool filledIconOnly;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: cardBackground,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? selectedBorderColor
                  : (isDark ? AppColors.borderDark : AppColors.borderLight),
              width: selected ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: OrderManagerPalette.onSurfaceLight.withValues(
                  alpha: isDark ? 0.16 : 0.04,
                ),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              filledIconOnly
                  ? SizedBox(
                      height: 24,
                      child: Icon(icon, size: 22, color: iconColor),
                    )
                  : Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: iconBackground,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 13.5, color: iconColor),
                    ),
              const SizedBox(height: 4),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.metric(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  color: valueColor,
                ),
              ),
              const SizedBox(height: 1.5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  height: 1.15,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : OrderManagerPalette.onSurfaceLight.withValues(
                          alpha: 0.78,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stitch-style pill status tab (bg-primary-dark when active, white outline pill when inactive).
class OrderStatusPillTab extends StatelessWidget {
  const OrderStatusPillTab({
    super.key,
    required this.label,
    required this.countText,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final String countText;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBg = isDark
        ? AppColors.brandBlue
        : OrderManagerPalette.primaryDark;
    final inactiveBg = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = selected
        ? activeBg
        : (isDark ? AppColors.borderDark : AppColors.borderLight);

    return Material(
      color: selected ? activeBg : inactiveBg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: borderColor),
          ),
          child: Center(
            child: Text(
              '$label ($countText)',
              style: AppTypography.primary(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected
                    ? Colors.white
                    : (isDark
                          ? AppColors.textPrimaryDark
                          : OrderManagerPalette.onSurfaceLight),
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Stitch-style secondary quick-filter dropdown/toggle chip.
class OrderQuickFilterChip extends StatelessWidget {
  const OrderQuickFilterChip({
    super.key,
    required this.label,
    required this.icon,
    required this.isDark,
    required this.active,
    required this.onTap,
    this.showChevron = true,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final bool isDark;
  final bool active;
  final VoidCallback onTap;
  final bool showChevron;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final bgColor = destructive
        ? (isDark
              ? AppColors.error.withValues(alpha: 0.16)
              : OrderManagerPalette.cancelledBgLight)
        : active
        ? (isDark
              ? OrderManagerPalette.primary.withValues(alpha: 0.2)
              : OrderManagerPalette.primaryLight)
        : (isDark ? AppColors.surfaceDark : Colors.white);

    final borderColor = destructive
        ? AppColors.error.withValues(alpha: 0.45)
        : active
        ? OrderManagerPalette.primary
        : (isDark ? AppColors.borderDark : AppColors.borderLight);

    final fgColor = destructive
        ? (isDark ? const Color(0xFFFCA5A5) : OrderManagerPalette.cancelledFgLight)
        : active
        ? (isDark ? const Color(0xFF93C5FD) : OrderManagerPalette.primaryDark)
        : (isDark
              ? AppColors.textPrimaryDark
              : OrderManagerPalette.onSurfaceLight);

    final iconColor = destructive
        ? fgColor
        : active
        ? fgColor
        : (isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 30),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: iconColor),
              const SizedBox(width: 4.5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: fgColor,
                ),
              ),
              if (showChevron) ...[
                const SizedBox(width: 1),
                Icon(Icons.arrow_drop_down_rounded, size: 16, color: iconColor),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Stitch-aligned 4-row order card ("card-action") adapted to real [RepairOrder] data.
class OrderManagerCard extends StatelessWidget {
  const OrderManagerCard({
    super.key,
    required this.order,
    required this.isDark,
    required this.warrantyBadge,
    required this.resolvedSerial,
    required this.onTapCard,
    required this.onCallCustomer,
  });

  final RepairOrder order;
  final bool isDark;
  final Widget warrantyBadge;
  final String resolvedSerial;
  final VoidCallback onTapCard;
  final VoidCallback? onCallCustomer;

  String _initialsOf(String raw) {
    final parts = raw
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts[parts.length - 2].characters.first +
            parts.last.characters.first)
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hasPhone =
        order.customerPhone != null && order.customerPhone!.trim().isNotEmpty;
    final assigneeText = order.assigneeNames.isNotEmpty
        ? order.assigneeNames.join(', ')
        : (order.assignedToName?.trim().isNotEmpty == true
              ? order.assignedToName!.trim()
              : '');
    final isUnassigned = assigneeText.isEmpty;
    final isCompleted =
        order.status == RepairOrderStatus.completed ||
        order.status == RepairOrderStatus.delivered;
    final isPending =
        order.status == RepairOrderStatus.pending ||
        order.status == RepairOrderStatus.waitingForCheck;
    final isActive =
        order.status == RepairOrderStatus.checking ||
        order.status == RepairOrderStatus.checked ||
        order.status == RepairOrderStatus.inProgress;

    final primaryText = isDark
        ? AppColors.textPrimaryDark
        : OrderManagerPalette.onSurfaceLight;
    final secondaryText = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final subtleDivider = isDark
        ? AppColors.borderDark.withValues(alpha: 0.7)
        : OrderManagerPalette.outlineSubtleLight;

    final localCreatedAt = order.createdAt.toLocal();
    final dateStr = DateFormat('dd/MM/yyyy').format(localCreatedAt);
    final timeStr = DateFormat('HH:mm').format(localCreatedAt);
    final deviceCount = order.devices.isNotEmpty ? order.devices.length : 1;

    return Material(
      color: isDark ? AppColors.surfaceDark : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTapCard,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
            boxShadow: [
              BoxShadow(
                color: OrderManagerPalette.onSurfaceLight.withValues(
                  alpha: isDark ? 0.16 : 0.04,
                ),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Row 1: Order ID + Status & Warranty Badges ──
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      order.orderNumber,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.metric(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 215),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        warrantyBadge,
                        StatusBadge(
                          status: order.status,
                          size: 'sm',
                          labelOverride: order.workflowStepName,
                          hexColor: order.workflowStepColor,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // ── Row 2: Customer Avatar + Name/Phone + Chevron ──
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isDark
                          ? OrderManagerPalette.primary.withValues(alpha: 0.2)
                          : OrderManagerPalette.primaryLight,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(
                        Icons.person_rounded,
                        size: 20,
                        color: isDark
                            ? const Color(0xFF93C5FD)
                            : OrderManagerPalette.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                        const SizedBox(height: 1),
                        InkWell(
                          key: ValueKey('call-customer-${order.id}'),
                          onTap: hasPhone ? onCallCustomer : null,
                          borderRadius: BorderRadius.circular(6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.call_rounded,
                                size: 13,
                                color: hasPhone
                                    ? (isDark
                                          ? const Color(0xFF93C5FD)
                                          : AppColors.brandNavy)
                                    : secondaryText,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  hasPhone
                                      ? order.customerPhone!
                                      : 'Chưa có SĐT',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.metric(
                                    fontSize: 12,
                                    fontWeight: hasPhone
                                        ? FontWeight.w500
                                        : FontWeight.w400,
                                    color: hasPhone
                                        ? secondaryText
                                        : secondaryText.withValues(
                                            alpha: 0.75,
                                          ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: secondaryText,
                  ),
                ],
              ),
              const SizedBox(height: 9),

              // ── Row 3: 3-Column Device / Schedule / Scope Strip ──
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Col 1: Device name & Serial
                    Expanded(
                      flex: 5,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  isPending
                                      ? Icons.bolt_rounded
                                      : Icons.build_rounded,
                                  size: 14.5,
                                  color: isPending
                                      ? OrderManagerPalette.pendingAccent
                                      : (isDark
                                            ? const Color(0xFF60A5FA)
                                            : OrderManagerPalette.primary),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    order.deviceName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: primaryText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Padding(
                              padding: const EdgeInsets.only(left: 17.5),
                              child: Text(
                                resolvedSerial,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: secondaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: subtleDivider,
                    ),
                    // Col 2: Received Date & Time
                    Expanded(
                      flex: 4,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.calendarDays,
                                  size: 13.5,
                                  color: isDark
                                      ? const Color(0xFF60A5FA)
                                      : OrderManagerPalette.primary,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    dateStr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.metric(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: primaryText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Padding(
                              padding: const EdgeInsets.only(left: 17.5),
                              child: Text(
                                timeStr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.metric(
                                  fontSize: 11.5,
                                  color: secondaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: subtleDivider,
                    ),
                    // Col 3: Device count or awaiting confirmation status
                    Expanded(
                      flex: 3,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$deviceCount thiết bị',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.metric(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? const Color(0xFF93C5FD)
                                    : OrderManagerPalette.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              order.isAwaitingCustomerConfirmation
                                  ? 'Chờ xác nhận'
                                  : (order.underWarranty
                                        ? '(Bảo hành)'
                                        : 'Dịch vụ'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight:
                                    order.isAwaitingCustomerConfirmation
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: order.isAwaitingCustomerConfirmation
                                    ? (isDark
                                          ? const Color(0xFFFBBF24)
                                          : OrderManagerPalette.pendingFgLight)
                                    : secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // ── Row 4: Technician Assignment + Primary Pill Action ──
              Container(
                padding: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: subtleDivider)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isCompleted
                            ? (isDark
                                  ? OrderManagerPalette.completedAccent
                                        .withValues(alpha: 0.24)
                                  : OrderManagerPalette.completedBgLight)
                            : isUnassigned
                            ? (isDark
                                  ? AppColors.surfaceSubtleDark
                                  : OrderManagerPalette.surfaceSecondaryLight)
                            : (isDark
                                  ? OrderManagerPalette.primary.withValues(
                                      alpha: 0.24,
                                    )
                                  : OrderManagerPalette.primaryLight),
                      ),
                      child: Center(
                        child: isCompleted
                            ? Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: isDark
                                    ? const Color(0xFF86EFAC)
                                    : OrderManagerPalette.completedFgLight,
                              )
                            : isUnassigned
                            ? Icon(
                                Icons.person_rounded,
                                size: 14.5,
                                color: secondaryText,
                              )
                            : Text(
                                _initialsOf(assigneeText),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? const Color(0xFF93C5FD)
                                      : OrderManagerPalette.primaryDark,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isUnassigned
                            ? 'Chưa phân công kỹ thuật viên'
                            : isCompleted
                            ? 'Bởi: $assigneeText'
                            : 'Kỹ thuật viên: $assigneeText',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isUnassigned
                              ? FontWeight.w400
                              : FontWeight.w500,
                          color: isUnassigned ? secondaryText : primaryText,
                        ),
                      ),
                    ),
                    if (isPending) ...[
                      const SizedBox(width: 8),
                      Material(
                        color: isDark
                            ? AppColors.brandBlue
                            : OrderManagerPalette.primaryDark,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          onTap: onTapCard,
                          borderRadius: BorderRadius.circular(999),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Xử lý đơn',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 2),
                                Icon(
                                  Icons.play_arrow_rounded,
                                  size: 15,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ] else if (isActive && hasPhone && onCallCustomer != null) ...[
                      const SizedBox(width: 8),
                      Material(
                        color: isDark ? AppColors.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          onTap: onCallCustomer,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFF60A5FA)
                                    : OrderManagerPalette.primary,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.call_rounded,
                                  size: 13,
                                  color: isDark
                                      ? const Color(0xFF93C5FD)
                                      : OrderManagerPalette.primaryDark,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Gọi khách hàng',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? const Color(0xFF93C5FD)
                                        : OrderManagerPalette.primaryDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stitch-style skeleton cards for initial loading state.
class OrderListLoadingSkeleton extends StatelessWidget {
  const OrderListLoadingSkeleton({
    super.key,
    required this.isDark,
    required this.horizontalPadding,
  });

  final bool isDark;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final shimmerColor = isDark
        ? AppColors.surfaceSubtleDark
        : OrderManagerPalette.surfaceSecondaryLight;
    final cardColor = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 8, horizontalPadding, 24),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, _) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 120,
                      height: 16,
                      decoration: BoxDecoration(
                        color: shimmerColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    Container(
                      width: 84,
                      height: 22,
                      decoration: BoxDecoration(
                        color: shimmerColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: shimmerColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 140,
                          height: 14,
                          decoration: BoxDecoration(
                            color: shimmerColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: 96,
                          height: 12,
                          decoration: BoxDecoration(
                            color: shimmerColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: shimmerColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 32,
                  decoration: BoxDecoration(
                    color: shimmerColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
