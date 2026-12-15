import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../models/repair_quotation.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../repair_orders/order_manager_widgets.dart';

/// Dedicated full-page Notifications view for the Customer Portal.
/// Displays structured sections & filters for:
/// - Xác nhận đơn hàng (pending confirmations & quotations)
/// - Trạng thái đơn hàng (live order status breakdown)
/// - Đơn hàng (customer orders list with current status)
/// - Thông báo cập nhật (system & order notifications with unread filter)
class CustomerNotificationsView extends StatefulWidget {
  const CustomerNotificationsView({
    super.key,
    required this.notifications,
    required this.unreadCount,
    required this.isLoading,
    required this.orders,
    required this.quotations,
    required this.onRefresh,
    required this.onMarkAllRead,
    required this.onTapNotification,
    required this.onOpenOrder,
    required this.onOpenQuotation,
    this.initialCategory = 'ALL',
  });

  final List<Map<String, dynamic>> notifications;
  final int unreadCount;
  final bool isLoading;
  final List<Map<String, dynamic>> orders;
  final List<RepairQuotationModel> quotations;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onMarkAllRead;
  final Future<void> Function(Map<String, dynamic> item) onTapNotification;
  final Future<void> Function(String orderId) onOpenOrder;
  final void Function(RepairQuotationModel quotation) onOpenQuotation;
  final String initialCategory;

  @override
  State<CustomerNotificationsView> createState() =>
      _CustomerNotificationsViewState();
}

class _CustomerNotificationsViewState extends State<CustomerNotificationsView> {
  late String _category; // 'ALL', 'CONFIRMATION', 'ORDERS', 'STATUS', 'UNREAD'
  bool _markingAll = false;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
  }

  @override
  void didUpdateWidget(covariant CustomerNotificationsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCategory != widget.initialCategory) {
      _category = widget.initialCategory;
    }
  }

  static bool _isOrderAwaitingConfirmation(Map<String, dynamic> ord) {
    final status = (ord['status'] ?? '').toString().trim().toUpperCase();
    if (status == 'DELIVERED' || status == 'CANCELLED' || status == 'RETURNED') {
      return false;
    }
    final confirmStatus = (ord['confirmationStatus'] ?? 'PENDING_CUSTOMER')
        .toString()
        .trim()
        .toUpperCase();
    return confirmStatus.isEmpty || confirmStatus == 'PENDING_CUSTOMER';
  }

  List<Map<String, dynamic>> get _pendingConfirmOrders =>
      widget.orders.where(_isOrderAwaitingConfirmation).toList();

  List<RepairQuotationModel> get _actionableQuotations => widget.quotations
      .where(
        (q) =>
            q.status == 'SENT' ||
            ((q.status == 'APPROVED' || q.status == 'PARTIAL_APPROVED') &&
                q.totalApprovedAmount > 0 &&
                !q.hasVerifiedPayment),
      )
      .toList();

  int get _confirmationTotalCount =>
      _pendingConfirmOrders.length + _actionableQuotations.length;

  List<Map<String, dynamic>> get _filteredNotifications {
    switch (_category) {
      case 'UNREAD':
        return widget.notifications.where((n) => n['isRead'] != true).toList();
      case 'UPDATES':
      default:
        return widget.notifications;
    }
  }

  Future<void> _handleMarkAllRead() async {
    if (_markingAll || widget.unreadCount <= 0) return;
    setState(() => _markingAll = true);
    try {
      await widget.onMarkAllRead();
    } finally {
      if (mounted) {
        setState(() => _markingAll = false);
      }
    }
  }

  static String _statusLabel(Map<String, dynamic> ord) {
    final wfName = (ord['workflowStepName'] ?? '').toString().trim();
    if (wfName.isNotEmpty) return wfName;
    switch ((ord['status'] ?? '').toString().toUpperCase()) {
      case 'PENDING':
        return 'Chưa kiểm tra';
      case 'WAITING_FOR_CHECK':
        return 'Chờ kiểm tra';
      case 'CHECKING':
        return 'Đang kiểm tra';
      case 'CHECKED':
        return 'Đã kiểm tra';
      case 'IN_PROGRESS':
        return 'Đang sửa chữa';
      case 'COMPLETED':
        return 'Hoàn thành';
      case 'DELIVERED':
        return 'Đã bàn giao';
      case 'CANCELLED':
        return 'Đã hủy';
      case 'RETURNED':
        return 'Đã trả hàng';
      default:
        return 'Đang xử lý';
    }
  }

  static Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'PENDING':
      case 'WAITING_FOR_CHECK':
        return const Color(0xFFD97706);
      case 'CHECKING':
        return const Color(0xFF9333EA);
      case 'CHECKED':
        return const Color(0xFF0891B2);
      case 'IN_PROGRESS':
        return const Color(0xFF2563EB);
      case 'COMPLETED':
        return const Color(0xFF059669);
      case 'DELIVERED':
        return const Color(0xFF0D9488);
      case 'CANCELLED':
      case 'RETURNED':
        return const Color(0xFFE11D48);
      default:
        return AppColors.brandBlue;
    }
  }

  static String _orderTitle(Map<String, dynamic> ord) {
    final title = (ord['orderTitle'] ?? ord['deviceName'] ?? '').toString().trim();
    final type = (ord['deviceType'] ?? '').toString().trim();
    if (title.isNotEmpty && type.isNotEmpty && !title.contains(type)) {
      return '$title ($type)';
    }
    return title.isNotEmpty ? title : 'Thiết bị sửa chữa';
  }

  static IconData _iconForNotification(Map<String, dynamic> item) {
    final type = (item['type'] ?? '').toString().toUpperCase();
    final refType = (item['refType'] ?? '').toString().toUpperCase();

    if (refType == 'SYSTEM_ANNOUNCEMENT' || type == 'SYSTEM_ANNOUNCEMENT') {
      return LucideIcons.megaphone;
    }
    if (refType == 'REPAIR_QUOTATION' || type.startsWith('QUOTATION_')) {
      return LucideIcons.fileText;
    }
    if (type.startsWith('PAYMENT_PROOF_')) {
      return LucideIcons.creditCard;
    }
    if (refType == 'CUSTOMER_FEEDBACK' ||
        type.startsWith('CUSTOMER_FEEDBACK_')) {
      return LucideIcons.messageSquare;
    }
    if (refType == 'REPAIR_ORDER' || type.startsWith('ORDER_')) {
      return LucideIcons.wrench;
    }
    return LucideIcons.bellRing;
  }

  static Color _accentForNotification(Map<String, dynamic> item) {
    final type = (item['type'] ?? '').toString().toUpperCase();
    final refType = (item['refType'] ?? '').toString().toUpperCase();

    if (refType == 'SYSTEM_ANNOUNCEMENT' || type == 'SYSTEM_ANNOUNCEMENT') {
      return const Color(0xFF0284C7);
    }
    if (refType == 'REPAIR_QUOTATION' || type.startsWith('QUOTATION_')) {
      return const Color(0xFFD97706);
    }
    if (type.startsWith('PAYMENT_PROOF_')) {
      return const Color(0xFF059669);
    }
    if (refType == 'CUSTOMER_FEEDBACK' ||
        type.startsWith('CUSTOMER_FEEDBACK_')) {
      return const Color(0xFF7C3AED);
    }
    return AppColors.brandBlue;
  }

  static String _formatTimestamp(dynamic raw) {
    final value = (raw ?? '').toString().trim();
    if (value.isEmpty) return '';
    final dt = DateTime.tryParse(value);
    if (dt == null) return value;
    final local = dt.toLocal();
    final now = DateTime.now();
    final diff = now.difference(local);
    if (diff.inMinutes >= 0 && diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inMinutes >= 0 && diff.inMinutes < 60) {
      return '${diff.inMinutes} phút trước';
    }
    if (diff.inHours >= 0 && diff.inHours < 24 && local.day == now.day) {
      return '${diff.inHours} giờ trước';
    }
    String two(int n) => n < 10 ? '0$n' : '$n';
    return '${two(local.hour)}:${two(local.minute)} ${two(local.day)}/${two(local.month)}/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? AppColors.textPrimaryDark
        : OrderManagerPalette.onSurfaceLight;
    final textSecondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;

    final pendingConfirmOrders = _pendingConfirmOrders;
    final actionableQuotations = _actionableQuotations;
    final filteredNotifications = _filteredNotifications;

    final showConfirmSection =
        _category == 'ALL' || _category == 'CONFIRMATION';
    final showOrdersSection =
        _category == 'ALL' || _category == 'ORDERS';
    final showNotificationList =
        _category == 'ALL' || _category == 'UPDATES' || _category == 'UNREAD';

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: AppColors.brandBlue,
      child: ListView(
        key: const ValueKey('customer_notifications_page'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Top compact bar: unread status + mark all read
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.unreadCount > 0
                      ? '${widget.unreadCount} thông báo chưa đọc'
                      : 'Tất cả thông báo đã được đọc',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
              ),
              if (widget.unreadCount > 0)
                TextButton.icon(
                  key: const ValueKey('notifications_mark_all_read_btn'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF2563EB),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                  onPressed: _markingAll ? null : _handleMarkAllRead,
                  icon: _markingAll
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.checkCheck, size: 14),
                  label: const Text(
                    'Đọc tất cả',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Category Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildCategoryChip(
                  key: const ValueKey('notifications_filter_all'),
                  label: 'Tất cả',
                  selected: _category == 'ALL',
                  isDark: isDark,
                  onTap: () => setState(() => _category = 'ALL'),
                ),
                const SizedBox(width: 8),
                _buildCategoryChip(
                  key: const ValueKey('notifications_filter_confirmation'),
                  label: 'Xác nhận đơn hàng',
                  badgeCount: _confirmationTotalCount,
                  selected: _category == 'CONFIRMATION',
                  isDark: isDark,
                  onTap: () => setState(() => _category = 'CONFIRMATION'),
                ),
                const SizedBox(width: 8),
                _buildCategoryChip(
                  key: const ValueKey('notifications_filter_orders'),
                  label: 'Đơn hàng',
                  badgeCount: widget.orders.length,
                  selected: _category == 'ORDERS',
                  isDark: isDark,
                  onTap: () => setState(() => _category = 'ORDERS'),
                ),
                const SizedBox(width: 8),
                _buildCategoryChip(
                  key: const ValueKey('notifications_filter_updates'),
                  label: 'Thông báo cập nhật',
                  badgeCount: widget.notifications.length,
                  selected: _category == 'UPDATES',
                  isDark: isDark,
                  onTap: () => setState(() => _category = 'UPDATES'),
                ),
                const SizedBox(width: 8),
                _buildCategoryChip(
                  key: const ValueKey('notifications_filter_unread'),
                  label: 'Chưa đọc (${widget.unreadCount})',
                  selected: _category == 'UNREAD',
                  isDark: isDark,
                  onTap: () => setState(() => _category = 'UNREAD'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // SECTION 1: XÁC NHẬN ĐƠN HÀNG
          if (showConfirmSection) ...[
            _buildSectionTitle(
              key: const ValueKey('notif_section_confirmations'),
              icon: LucideIcons.fileCheck2,
              iconColor: const Color(0xFFD97706),
              title: 'Xác nhận đơn hàng',
              count: _confirmationTotalCount,
              textPrimary: textPrimary,
            ),
            const SizedBox(height: 10),
            if (actionableQuotations.isEmpty && pendingConfirmOrders.isEmpty)
              _buildCompactEmptyCard(
                icon: LucideIcons.checkCircle2,
                iconColor: const Color(0xFF059669),
                message: 'Hiện không có đơn hàng hoặc báo giá nào chờ xác nhận.',
                surface: surface,
                border: border,
                textSecondary: textSecondary,
              )
            else ...[
              ...actionableQuotations.map(
                (q) => _buildQuotationActionCard(
                  quotation: q,
                  isDark: isDark,
                  surface: surface,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),
              ),
              ...pendingConfirmOrders.map(
                (ord) => _buildOrderConfirmationCard(
                  ord: ord,
                  isDark: isDark,
                  surface: surface,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 18),
          ],

          // SECTION 2: ĐƠN HÀNG GẦN ĐÂY
          if (showOrdersSection &&
              (widget.orders.isNotEmpty || _category == 'ORDERS')) ...[
            _buildSectionTitle(
              key: const ValueKey('notif_section_orders'),
              icon: LucideIcons.package,
              iconColor: AppColors.brandBlue,
              title: 'Đơn hàng của bạn',
              count: widget.orders.length,
              textPrimary: textPrimary,
            ),
            const SizedBox(height: 10),
            if (widget.orders.isEmpty)
              _buildCompactEmptyCard(
                icon: LucideIcons.packageOpen,
                iconColor: AppColors.brandBlue,
                message: 'Hiện chưa có đơn hàng sửa chữa nào.',
                surface: surface,
                border: border,
                textSecondary: textSecondary,
              )
            else
              ...widget.orders.take(_category == 'ORDERS' ? 20 : 4).map(
                (ord) => _buildOrderSummaryCard(
                  ord: ord,
                  isDark: isDark,
                  surface: surface,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),
              ),
            const SizedBox(height: 18),
          ],

          // SECTION 4: THÔNG BÁO CẬP NHẬT HỆ THỐNG
          if (showNotificationList) ...[
            _buildSectionTitle(
              key: const ValueKey('notif_section_updates'),
              icon: LucideIcons.bell,
              iconColor: const Color(0xFF7C3AED),
              title: 'Thông báo cập nhật',
              count: filteredNotifications.length,
              textPrimary: textPrimary,
            ),
            const SizedBox(height: 10),
            if (widget.isLoading && widget.notifications.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filteredNotifications.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 32,
                  horizontal: 20,
                ),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF162338)
                            : const Color(0xFFEFF6FF),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        LucideIcons.bellOff,
                        size: 24,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _category == 'UNREAD'
                          ? 'Không có thông báo chưa đọc'
                          : 'Chưa có thông báo mới',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _category == 'UNREAD'
                          ? 'Bạn đã xem hết tất cả các cập nhật mới nhất từ xưởng.'
                          : 'Mọi thay đổi về xác nhận đơn hàng, báo giá và tiến độ sửa chữa sẽ hiển thị tại đây.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...filteredNotifications.map((item) {
                final unread = item['isRead'] != true;
                final accent = _accentForNotification(item);
                final icon = _iconForNotification(item);
                final timeText = _formatTimestamp(
                  item['createdAt'] ?? item['updatedAt'],
                );

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: unread
                        ? (isDark
                              ? OrderManagerPalette.primary.withValues(
                                  alpha: 0.12,
                                )
                              : const Color(0xFFF0F7FF))
                        : surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: unread
                          ? OrderManagerPalette.primary.withValues(alpha: 0.4)
                          : border,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(
                          0xFF172033,
                        ).withValues(alpha: isDark ? 0.16 : 0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => widget.onTapNotification(item),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: accent.withValues(
                                  alpha: isDark ? 0.22 : 0.12,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(icon, size: 18, color: accent),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item['title']?.toString() ??
                                              'Thông báo',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: unread
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: textPrimary,
                                            height: 1.3,
                                          ),
                                        ),
                                      ),
                                      if (unread) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          margin: const EdgeInsets.only(top: 5),
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF2563EB),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if ((item['body']?.toString() ?? '')
                                      .trim()
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      item['body']!.toString(),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: textSecondary,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                  if (timeText.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Icon(
                                          LucideIcons.clock,
                                          size: 11.5,
                                          color: textSecondary.withValues(
                                            alpha: 0.8,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          timeText,
                                          style: AppTypography.metric(
                                            fontSize: 11,
                                            color: textSecondary.withValues(
                                              alpha: 0.85,
                                            ),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              LucideIcons.chevronRight,
                              size: 16,
                              color: textSecondary.withValues(alpha: 0.6),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionTitle({
    required Key key,
    required IconData icon,
    required Color iconColor,
    required String title,
    required int count,
    required Color textPrimary,
  }) {
    return Row(
      key: key,
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: iconColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuotationActionCard({
    required RepairQuotationModel quotation,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final isSent = quotation.status == 'SENT';
    final accent = isSent ? const Color(0xFFD97706) : const Color(0xFF059669);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? surface : (isSent ? const Color(0xFFFFFBEB) : const Color(0xFFECFDF5)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => widget.onOpenQuotation(quotation),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isSent ? LucideIcons.fileCheck2 : LucideIcons.creditCard,
                    size: 18,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Báo giá ${quotation.quoteCode}',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isSent
                            ? 'Báo giá mới đang chờ bạn xem và xác nhận sửa chữa.'
                            : 'Đã duyệt báo giá — vui lòng gửi chứng từ thanh toán.',
                        style: TextStyle(fontSize: 12, color: textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isSent ? 'Xác nhận' : 'Thanh toán',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrderConfirmationCard({
    required Map<String, dynamic> ord,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final orderId = (ord['id'] ?? '').toString();
    final orderCode = (ord['orderCode'] ?? '').toString();
    final title = _orderTitle(ord);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? surface : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: orderId.isEmpty ? null : () => widget.onOpenOrder(orderId),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    LucideIcons.clipboardCheck,
                    size: 18,
                    color: Color(0xFFD97706),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              orderCode,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Chờ xác nhận',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        title,
                        style: TextStyle(fontSize: 12, color: textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrderSummaryCard({
    required Map<String, dynamic> ord,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final orderId = (ord['id'] ?? '').toString();
    final orderCode = (ord['orderCode'] ?? '').toString();
    final status = (ord['status'] ?? '').toString();
    final statusColor = _statusColor(status);
    final label = _statusLabel(ord);
    final timeText = _formatTimestamp(ord['updatedAt'] ?? ord['receivedAt']);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: orderId.isEmpty ? null : () => widget.onOpenOrder(orderId),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(LucideIcons.wrench, size: 17, color: statusColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              orderCode,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _orderTitle(ord),
                        style: TextStyle(fontSize: 12, color: textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (timeText.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          timeText,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: textSecondary.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactEmptyCard({
    required IconData icon,
    required Color iconColor,
    required String message,
    required Color surface,
    required Color border,
    required Color textSecondary,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12.5, color: textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip({
    required Key key,
    required String label,
    int badgeCount = 0,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? OrderManagerPalette.primaryDark
              : (isDark ? AppColors.surfaceDark : Colors.white),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? OrderManagerPalette.primaryDark
                : (isDark ? AppColors.borderDark : AppColors.borderLight),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected
                    ? Colors.white
                    : (isDark
                          ? AppColors.textPrimaryDark
                          : OrderManagerPalette.onSurfaceLight),
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.22)
                      : (isDark
                            ? OrderManagerPalette.primary.withValues(
                                alpha: 0.18,
                              )
                            : OrderManagerPalette.primaryLight),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badgeCount',
                  style: AppTypography.metric(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? Colors.white
                        : (isDark
                              ? const Color(0xFF60A5FA)
                              : OrderManagerPalette.primaryDark),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
