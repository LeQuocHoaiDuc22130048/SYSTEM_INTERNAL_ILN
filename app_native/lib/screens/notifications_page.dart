import '../utils/auth_provider.dart';
import '../widgets/permission_gate.dart';
import '../models/app_permission.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/app_notification.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/notification_provider.dart';
import '../utils/update_provider.dart';
import '../widgets/navigation/soft_navy_header_background.dart';
import '../widgets/repair_orders/order_manager_widgets.dart';

enum _NotificationFilter { all, system, orders }

class NotificationsPage extends StatefulWidget {
  final Function(int, {String? refId, int? subTab})? onNavigateToTab;

  const NotificationsPage({super.key, this.onNavigateToTab});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  _NotificationFilter _selectedFilter = _NotificationFilter.all;

  @override
  void initState() {
    super.initState();
    final provider = context.read<NotificationProvider>();
    Future.microtask(provider.loadNotifications);
  }

  bool _isOrderNotification(AppNotification item) {
    return item.type.startsWith('ORDER_') ||
        item.type.startsWith('NEW_REPAIR_') ||
        item.refType == 'REPAIR_ORDER';
  }

  void _handleNotificationTap(AppNotification item) {
    final type = item.type;
    if (type == 'SYSTEM_ANNOUNCEMENT' || item.refType == 'SYSTEM_ANNOUNCEMENT') {
      showDialog<void>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              const Icon(LucideIcons.megaphone, size: 20, color: AppColors.brandBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.displayTitle,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Text(
              item.displayBody,
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
      return;
    }

    if (type == 'APP_UPDATE') {
      context.read<UpdateProvider>().checkForUpdate(context, manual: true);
      return;
    }

    if (widget.onNavigateToTab == null) return;

    final refType = item.refType;
    final refId = item.refId;

    if (refType == 'FIELD_WORK') {
      widget.onNavigateToTab!(0);
    } else if (type == 'NEW_MESSAGE' || refType == 'CONVERSATION') {
      widget.onNavigateToTab!(4, refId: refId);
    } else if (type.startsWith('ORDER_') ||
        type.startsWith('NEW_REPAIR_') ||
        refType == 'REPAIR_ORDER') {
      widget.onNavigateToTab!(1, refId: refId);
    } else if (type.startsWith('ACCOUNT_') || refType == 'USER') {
      widget.onNavigateToTab!(6, subTab: 1); // 1 = Account Approval tab
    } else if (type.startsWith('PART_') ||
        refType == 'PART' ||
        refType == 'WAREHOUSE') {
      widget.onNavigateToTab!(2, refId: refId); // 2 = Warehouse tab
    } else if (type.startsWith('ATTENDANCE_') ||
        refType == 'ATTENDANCE_TABLET') {
      widget.onNavigateToTab!(0); // 0 = Attendance tab
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final wide = MediaQuery.sizeOf(context).width > 760;
    final unreadCount = provider.unreadCount;
    final allItems = provider.notifications;
    final orderItems = allItems.where(_isOrderNotification).toList();
    final systemItems = allItems
        .where((item) => !_isOrderNotification(item))
        .toList();
    final filteredItems = switch (_selectedFilter) {
      _NotificationFilter.all => allItems,
      _NotificationFilter.system => systemItems,
      _NotificationFilter.orders => orderItems,
    };

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.backgroundDark
          : OrderManagerPalette.surfaceLight,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SoftNavyHeaderAmbientTransition(isDark: isDark),
            ),
            RefreshIndicator(
              onRefresh: () => provider.loadNotifications(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  wide ? 20 : 16,
                  wide ? 20 : 14,
                  wide ? 20 : 16,
                  20,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Header(
                          unreadCount: unreadCount,
                          isDark: isDark,
                          onMarkAllAsRead: unreadCount == 0
                              ? null
                              : provider.markAllAsRead,
                        ),
                        const SizedBox(height: 12),
                        _FilterPillTabs(
                          isDark: isDark,
                          selected: _selectedFilter,
                          totalCount: allItems.length,
                          systemCount: systemItems.length,
                          orderCount: orderItems.length,
                          onSelect: (value) =>
                              setState(() => _selectedFilter = value),
                        ),
                        const SizedBox(height: 14),
                        if (provider.isLoading && allItems.isEmpty)
                          const _LoadingState()
                        else if (provider.error != null && allItems.isEmpty)
                          _ErrorState(
                            message: provider.error!,
                            onRetry: provider.loadNotifications,
                          )
                        else if (filteredItems.isEmpty)
                          _EmptyState(
                            isDark: isDark,
                            isFiltered:
                                allItems.isNotEmpty &&
                                _selectedFilter != _NotificationFilter.all,
                          )
                        else
                          _NotificationList(
                            notifications: filteredItems,
                            isDark: isDark,
                            onTap: (item) {
                              if (context.read<AuthProvider>().can(
                                AppPermission.markNotificationsRead,
                              )) {
                                provider.markAsRead(item);
                              }
                              _handleNotificationTap(item);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final int unreadCount;
  final bool isDark;
  final VoidCallback? onMarkAllAsRead;

  const _Header({
    required this.unreadCount,
    required this.isDark,
    required this.onMarkAllAsRead,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Thông báo',
                style: TextStyle(
                  fontSize: 22,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : OrderManagerPalette.onSurfaceLight,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                unreadCount > 0
                    ? '$unreadCount thông báo chưa đọc'
                    : 'Không có thông báo mới',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
            ],
          ),
        ),
        if (onMarkAllAsRead != null)
          PermissionGate(
            permission: AppPermission.markNotificationsRead,
            child: InkWell(
              onTap: onMarkAllAsRead,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? OrderManagerPalette.primary.withValues(alpha: 0.16)
                      : OrderManagerPalette.primaryLight,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.checkCheck,
                      size: 14,
                      color: isDark
                          ? const Color(0xFF60A5FA)
                          : OrderManagerPalette.primaryDark,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Đọc tất cả',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? const Color(0xFF60A5FA)
                            : OrderManagerPalette.primaryDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FilterPillTabs extends StatelessWidget {
  final bool isDark;
  final _NotificationFilter selected;
  final int totalCount;
  final int systemCount;
  final int orderCount;
  final ValueChanged<_NotificationFilter> onSelect;

  const _FilterPillTabs({
    required this.isDark,
    required this.selected,
    required this.totalCount,
    required this.systemCount,
    required this.orderCount,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _pill(
            label: 'Tất cả ($totalCount)',
            active: selected == _NotificationFilter.all,
            onTap: () => onSelect(_NotificationFilter.all),
          ),
          const SizedBox(width: 8),
          _pill(
            label: 'Hệ thống ($systemCount)',
            active: selected == _NotificationFilter.system,
            onTap: () => onSelect(_NotificationFilter.system),
          ),
          const SizedBox(width: 8),
          _pill(
            label: 'Đơn hàng ($orderCount)',
            active: selected == _NotificationFilter.orders,
            onTap: () => onSelect(_NotificationFilter.orders),
          ),
        ],
      ),
    );
  }

  Widget _pill({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: active
              ? OrderManagerPalette.primaryDark
              : (isDark ? AppColors.surfaceDark : Colors.white),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? OrderManagerPalette.primaryDark
                : (isDark ? AppColors.borderDark : AppColors.borderLight),
          ),
        ),
        child: Text(
          label,
          style: AppTypography.metric(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: active
                ? Colors.white
                : (isDark
                      ? AppColors.textPrimaryDark
                      : OrderManagerPalette.onSurfaceLight),
          ),
        ),
      ),
    );
  }
}

class _NotificationList extends StatelessWidget {
  final List<AppNotification> notifications;
  final bool isDark;
  final ValueChanged<AppNotification> onTap;

  const _NotificationList({
    required this.notifications,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(notifications.length, (index) {
        final item = notifications[index];
        return Padding(
          padding: EdgeInsets.only(
            bottom: index == notifications.length - 1 ? 0 : 8,
          ),
          child: _NotificationTile(
            item: item,
            isDark: isDark,
            onTap: () => onTap(item),
          ),
        );
      }),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification item;
  final bool isDark;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.item,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _NotificationVisuals.fromType(item.type, isDark: isDark);
    final unread = !item.isRead;

    return Material(
      color: unread
          ? (isDark
                ? OrderManagerPalette.primary.withValues(alpha: 0.10)
                : const Color(0xFFF0F7FF))
          : (isDark ? AppColors.surfaceDark : Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: unread
              ? (isDark
                    ? OrderManagerPalette.primary.withValues(alpha: 0.45)
                    : const Color(0xFFBFDBFE))
              : (isDark ? AppColors.borderDark : AppColors.borderLight),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.background,
                  shape: BoxShape.circle,
                ),
                child: Icon(colors.icon, size: 19, color: colors.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            item.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : OrderManagerPalette.onSurfaceLight,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          item.relativeTime,
                          style: AppTypography.metric(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondaryLight,
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: OrderManagerPalette.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.displayBody,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.38,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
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

class _NotificationVisuals {
  final IconData icon;
  final Color color;
  final Color background;

  const _NotificationVisuals({
    required this.icon,
    required this.color,
    required this.background,
  });

  factory _NotificationVisuals.fromType(String type, {required bool isDark}) {
    Color adaptBg(Color lightBg, Color accent) =>
        isDark ? accent.withValues(alpha: 0.18) : lightBg;
    Color adaptFg(Color lightFg, Color darkFg) => isDark ? darkFg : lightFg;

    switch (type) {
      case 'ATTENDANCE_DEVICE_DISCONNECTED':
        return _NotificationVisuals(
          icon: LucideIcons.wifiOff,
          color: adaptFg(
            OrderManagerPalette.cancelledFgLight,
            const Color(0xFFF87171),
          ),
          background: adaptBg(
            OrderManagerPalette.cancelledBgLight,
            AppColors.error,
          ),
        );
      case 'ATTENDANCE_DEVICE_RECONNECTED':
        return _NotificationVisuals(
          icon: LucideIcons.wifi,
          color: adaptFg(
            OrderManagerPalette.completedFgLight,
            const Color(0xFF4ADE80),
          ),
          background: adaptBg(
            OrderManagerPalette.completedBgLight,
            OrderManagerPalette.completedAccent,
          ),
        );
      case 'SYSTEM_ANNOUNCEMENT':
        return _NotificationVisuals(
          icon: LucideIcons.megaphone,
          color: adaptFg(
            OrderManagerPalette.primaryDark,
            const Color(0xFF60A5FA),
          ),
          background: adaptBg(
            OrderManagerPalette.primaryLight,
            OrderManagerPalette.primary,
          ),
        );
      case 'APP_UPDATE':
        return _NotificationVisuals(
          icon: LucideIcons.download,
          color: adaptFg(
            OrderManagerPalette.primaryDark,
            const Color(0xFF60A5FA),
          ),
          background: adaptBg(
            OrderManagerPalette.primaryLight,
            OrderManagerPalette.primary,
          ),
        );
      case 'ACCOUNT_PENDING':
      case 'ACCOUNT_APPROVED':
      case 'ACCOUNT_REJECTED':
        return _NotificationVisuals(
          icon: LucideIcons.userRoundPlus,
          color: adaptFg(
            OrderManagerPalette.pendingFgLight,
            const Color(0xFFFBBF24),
          ),
          background: adaptBg(
            OrderManagerPalette.pendingBgLight,
            OrderManagerPalette.pendingAccent,
          ),
        );
      case 'ORDER_ASSIGNED':
        return _NotificationVisuals(
          icon: LucideIcons.wrench,
          color: adaptFg(
            OrderManagerPalette.pendingFgLight,
            const Color(0xFFFBBF24),
          ),
          background: adaptBg(
            OrderManagerPalette.pendingBgLight,
            OrderManagerPalette.pendingAccent,
          ),
        );
      case 'ORDER_COMPLETED':
        return _NotificationVisuals(
          icon: LucideIcons.circleCheck,
          color: adaptFg(
            OrderManagerPalette.completedFgLight,
            const Color(0xFF4ADE80),
          ),
          background: adaptBg(
            OrderManagerPalette.completedBgLight,
            OrderManagerPalette.completedAccent,
          ),
        );
      case 'ORDER_PRIORITY_CHANGED':
      case 'BOARD_OVERDUE':
        return _NotificationVisuals(
          icon: LucideIcons.bellRing,
          color: adaptFg(
            OrderManagerPalette.cancelledFgLight,
            const Color(0xFFF87171),
          ),
          background: adaptBg(
            OrderManagerPalette.cancelledBgLight,
            AppColors.error,
          ),
        );
      case 'PART_LOW_STOCK_ALERT':
      case 'BOARD_LOW_STOCK_ALERT':
        return _NotificationVisuals(
          icon: LucideIcons.boxes,
          color: adaptFg(
            OrderManagerPalette.pendingFgLight,
            const Color(0xFFFBBF24),
          ),
          background: adaptBg(
            OrderManagerPalette.pendingBgLight,
            OrderManagerPalette.pendingAccent,
          ),
        );
      case 'NEW_MESSAGE':
        return _NotificationVisuals(
          icon: LucideIcons.messageSquare,
          color: adaptFg(
            OrderManagerPalette.primaryDark,
            const Color(0xFF60A5FA),
          ),
          background: adaptBg(
            OrderManagerPalette.primaryLight,
            OrderManagerPalette.primary,
          ),
        );
      case 'NEW_REPAIR_ORDER':
        return _NotificationVisuals(
          icon: LucideIcons.clipboardPlus,
          color: adaptFg(
            OrderManagerPalette.primaryDark,
            const Color(0xFF60A5FA),
          ),
          background: adaptBg(
            OrderManagerPalette.primaryLight,
            OrderManagerPalette.primary,
          ),
        );
      case 'ORDER_STATUS_CHANGED':
      default:
        return _NotificationVisuals(
          icon: LucideIcons.wrench,
          color: adaptFg(
            OrderManagerPalette.pendingFgLight,
            const Color(0xFFFBBF24),
          ),
          background: adaptBg(
            OrderManagerPalette.pendingBgLight,
            OrderManagerPalette.pendingAccent,
          ),
        );
    }
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 60),
        child: CircularProgressIndicator(),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Column(
          children: [
            const Icon(
              LucideIcons.cloudAlert,
              size: 46,
              color: AppColors.error,
            ),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool isDark;
  final bool isFiltered;

  const _EmptyState({required this.isDark, this.isFiltered = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isDark
                  ? OrderManagerPalette.primary.withValues(alpha: 0.14)
                  : OrderManagerPalette.primaryLight,
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.bellOff,
              size: 26,
              color: isDark
                  ? const Color(0xFF60A5FA)
                  : OrderManagerPalette.primaryDark,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            isFiltered
                ? 'Không có thông báo trong mục này'
                : 'Bạn không có thông báo nào',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AppColors.textPrimaryDark
                  : OrderManagerPalette.onSurfaceLight,
            ),
          ),
        ],
      ),
    );
  }
}
