import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_permission.dart';
import '../models/customer.dart';
import '../models/customer_feedback.dart';
import '../models/repair_order.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/auth_provider.dart';
import '../utils/backend_data_provider.dart';
import '../widgets/customer/customer_crm_sheets.dart';
import '../widgets/customer_feedback_sheet.dart';
import '../widgets/navigation/app_back_button.dart';
import '../widgets/navigation/soft_navy_header_background.dart';
import '../widgets/permission_gate.dart';
import '../widgets/repair_orders/order_manager_widgets.dart';
import '../widgets/status_badge.dart';
import 'customer_form_sheet.dart';
import 'customer_order_link_dialog.dart';
import 'repair_orders_page.dart';

enum _CustomerDetailTab { info, devices, orders, warranty }

class CustomerDetailPage extends StatefulWidget {
  final Customer customer;

  const CustomerDetailPage({super.key, required this.customer});

  @override
  State<CustomerDetailPage> createState() => _CustomerDetailPageState();
}

class _CustomerDetailPageState extends State<CustomerDetailPage> {
  late Customer _customer;
  List<RepairOrder> _orders = [];
  List<CustomerFeedback> _feedbacks = [];
  bool _isLoadingOrders = false;
  bool _isLoadingFeedbacks = false;
  String? _ordersError;
  _CustomerDetailTab _activeTab = _CustomerDetailTab.info;
  bool _showAllActivities = false;

  @override
  void initState() {
    super.initState();
    _customer = widget.customer;
    _loadOrders();
    _loadFeedbacks();
  }

  List<CustomerDeviceRecord> get _deviceEntries {
    final items = <CustomerDeviceRecord>[];
    final location = _customer.address?.trim();
    for (final order in _orders) {
      if (order.devices.isNotEmpty) {
        for (final device in order.devices) {
          items.add(
            CustomerDeviceRecord(
              orderId: order.id,
              orderNumber: order.orderNumber,
              deviceName: device.deviceName.trim().isNotEmpty
                  ? device.deviceName
                  : order.deviceName,
              deviceType: device.deviceType,
              serialNumber: device.serialNumber ?? order.serialNumber,
              underWarranty: device.underWarranty || order.underWarranty,
              warrantyExpiry: device.warrantyExpiry,
              description: device.description ?? order.description,
              status: device.status,
              assignedToName: device.assignedToName ?? order.assignedToName,
              createdAt: order.createdAt,
              updatedAt: order.updatedAt,
              installLocation: location,
            ),
          );
        }
      } else {
        items.add(
          CustomerDeviceRecord(
            orderId: order.id,
            orderNumber: order.orderNumber,
            deviceName: order.deviceName,
            serialNumber: order.serialNumber,
            underWarranty: order.underWarranty,
            description: order.description,
            status: order.status,
            assignedToName: order.assignedToName,
            createdAt: order.createdAt,
            updatedAt: order.updatedAt,
            installLocation: location,
          ),
        );
      }
    }
    return items;
  }

  List<CustomerDeviceRecord> get _warrantyEntries =>
      _deviceEntries.where((entry) => entry.underWarranty).toList();

  List<CustomerFeedback> get _unresolvedFeedbacks => _feedbacks
      .where(
        (fb) => fb.status.toUpperCase() != 'RESOLVED' || fb.isUrgent,
      )
      .toList();

  String _formatCount(int count) => count.toString().padLeft(2, '0');

  List<RepairOrder> _relatedOrdersForDevice(CustomerDeviceRecord device) {
    final serial = device.serialNumber?.trim().toLowerCase() ?? '';
    final name = device.deviceName.trim().toLowerCase();
    final matched = _orders.where((order) {
      if (order.id == device.orderId) return true;
      if (serial.isNotEmpty) {
        if ((order.serialNumber ?? '').trim().toLowerCase() == serial) {
          return true;
        }
        if (order.devices.any(
          (d) => (d.serialNumber ?? '').trim().toLowerCase() == serial,
        )) {
          return true;
        }
      }
      if (name.isNotEmpty && order.deviceName.trim().toLowerCase() == name) {
        return true;
      }
      return false;
    }).toList();
    return matched.isNotEmpty
        ? matched
        : _orders.where((o) => o.id == device.orderId).toList();
  }

  Future<void> _loadOrders() async {
    if (!context.read<AuthProvider>().can(AppPermission.viewCustomerOrders)) {
      return;
    }
    setState(() {
      _isLoadingOrders = true;
      _ordersError = null;
    });

    try {
      final backend = context.read<BackendDataProvider>();
      final orders = await backend.getRepairOrdersByCustomer(_customer.id);
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _isLoadingOrders = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ordersError = e.toString();
        _isLoadingOrders = false;
      });
    }
  }

  Future<void> _loadFeedbacks() async {
    if (!context.read<AuthProvider>().can(AppPermission.viewCustomers)) {
      return;
    }
    setState(() => _isLoadingFeedbacks = true);
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.get('/api/v1/customers/feedbacks?size=100');
      if (!mounted) return;
      if (res is Map<String, dynamic> && res['content'] is List) {
        final codeLower = _customer.customerCode.trim().toLowerCase();
        final nameLower = _customer.name.trim().toLowerCase();
        final list = (res['content'] as List)
            .whereType<Map<String, dynamic>>()
            .map(CustomerFeedback.fromJson)
            .where((fb) {
              final fbCode = (fb.customerCode ?? '').trim().toLowerCase();
              final fbName = fb.customerName.trim().toLowerCase();
              if (codeLower.isNotEmpty && fbCode.isNotEmpty) {
                return fbCode == codeLower;
              }
              return fbName == nameLower;
            })
            .toList();
        setState(() {
          _feedbacks = list;
          _isLoadingFeedbacks = false;
        });
      } else {
        setState(() {
          _feedbacks = [];
          _isLoadingFeedbacks = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _feedbacks = [];
        _isLoadingFeedbacks = false;
      });
    }
  }

  Future<void> _refreshCustomer() async {
    try {
      final backend = context.read<BackendDataProvider>();
      final updated = await backend.getCustomer(_customer.id);
      if (!mounted) return;
      setState(() => _customer = updated);
    } catch (_) {}
    await Future.wait([_loadOrders(), _loadFeedbacks()]);
  }

  Future<void> _callPhone(String phone) async {
    final clean = phone.replaceAll(RegExp(r'\s+'), '');
    final uri = Uri.parse('tel:$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      _copyToClipboard(clean, 'Đã sao chép số điện thoại');
    }
  }

  Future<void> _sendEmail(String email) async {
    final uri = Uri.parse('mailto:$email');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      _copyToClipboard(email, 'Đã sao chép địa chỉ email');
    }
  }

  Future<void> _openMap(String address) async {
    final encoded = Uri.encodeComponent(address.trim());
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$encoded',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      _copyToClipboard(address, 'Đã sao chép địa chỉ');
    }
  }

  Future<void> _toggleStatus() async {
    final auth = context.read<AuthProvider>();
    if (!auth.can(AppPermission.updateCustomerStatus)) return;

    final targetActive = !_customer.active;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        key: const ValueKey('customer-status-confirm-dialog'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          targetActive
              ? 'Kích hoạt lại khách hàng?'
              : 'Ngừng hoạt động khách hàng?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Text(
          targetActive
              ? 'Khách hàng sẽ được kích hoạt lại và có thể chọn khi tạo hoặc liên kết đơn hàng mới.'
              : 'Khách hàng sẽ chuyển sang trạng thái ngừng hoạt động. Lịch sử đơn hàng, thiết bị và bảo hành vẫn được giữ nguyên.',
          style: const TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: targetActive
                  ? CustomerCrmPalette.success
                  : CustomerCrmPalette.error,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      final backend = context.read<BackendDataProvider>();
      final updated = await backend.updateCustomerStatus(
        _customer.id,
        targetActive,
      );
      if (!mounted) return;
      setState(() => _customer = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            targetActive
                ? 'Đã kích hoạt lại khách hàng!'
                : 'Đã chuyển khách hàng sang trạng thái ngừng hoạt động.',
          ),
          backgroundColor: targetActive
              ? CustomerCrmPalette.success
              : CustomerCrmPalette.warning,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi: $e'),
          backgroundColor: CustomerCrmPalette.error,
        ),
      );
    }
  }

  Future<void> _editCustomer() async {
    final updated = await showCustomerFormSheet(context, customer: _customer);
    if (updated != null && mounted) {
      setState(() => _customer = updated);
    }
  }

  Future<void> _linkExistingOrder() async {
    if (!context.read<AuthProvider>().can(AppPermission.manageCustomers) ||
        !_customer.active) {
      return;
    }
    final backend = context.read<BackendDataProvider>();
    final linked = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          CustomerOrderLinkDialog(customer: _customer, backend: backend),
    );
    if (linked != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã gán đơn và cập nhật tên khách hàng trên đơn'),
      ),
    );
    await _loadOrders();
    await backend.loadRepairOrders();
  }

  void _openFeedbackSheet() {
    CustomerFeedbackSheet.show(
      context,
      filterCustomerCode: _customer.customerCode,
      filterCustomerName: _customer.customerName,
    ).then((_) {
      if (mounted) _loadFeedbacks();
    });
  }

  void _copyToClipboard(String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildCard({
    required bool isDark,
    required String title,
    required IconData icon,
    required List<Widget> children,
    Widget? trailing,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xFF172033,
            ).withValues(alpha: isDark ? 0.16 : 0.035),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    size: 17,
                    color: isDark
                        ? const Color(0xFF60A5FA)
                        : CustomerCrmPalette.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : OrderManagerPalette.onSurfaceLight,
                      ),
                    ),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 12),
              Divider(
                height: 1,
                color: isDark
                    ? AppColors.borderDark
                    : OrderManagerPalette.outlineSubtleLight,
              ),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  /// Stacked contact row: keeps email / address / code clean without awkward mid-word wraps.
  Widget _buildContactFieldRow({
    required IconData icon,
    required String label,
    required String? value,
    required bool isDark,
    bool copyable = false,
    bool isMetric = false,
    Widget? actionButton,
    bool isLast = false,
  }) {
    final hasVal = value != null && value.trim().isNotEmpty;
    final displayVal = hasVal ? value.trim() : 'Chưa có thông tin';
    final textPrimary = isDark
        ? AppColors.textPrimaryDark
        : OrderManagerPalette.onSurfaceLight;
    final textSecondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : CustomerCrmPalette.backgroundLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: CustomerCrmPalette.secondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  displayVal,
                  style: isMetric && hasVal
                      ? AppTypography.metric(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        )
                      : TextStyle(
                          fontSize: 13.5,
                          fontWeight: hasVal
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: hasVal ? textPrimary : textSecondary,
                          height: 1.35,
                        ),
                ),
              ],
            ),
          ),
          if (copyable && hasVal)
            IconButton(
              icon: Icon(
                LucideIcons.copy,
                size: 15,
                color: isDark
                    ? const Color(0xFF60A5FA)
                    : CustomerCrmPalette.accent,
              ),
              tooltip: 'Sao chép $label',
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              padding: EdgeInsets.zero,
              onPressed: () => _copyToClipboard(displayVal, 'Đã sao chép $label'),
            ),
          ?actionButton,
        ],
      ),
    );
  }

  Widget _buildSummaryHeaderCard(bool isDark) {
    final isCompany = _customer.isCompany;
    final devices = _deviceEntries;
    final warranties = _warrantyEntries;
    final primaryAccent = isDark
        ? const Color(0xFF60A5FA)
        : CustomerCrmPalette.accent;
    final avatarBg = isCompany
        ? (isDark
              ? const Color(0xFF8B5CF6).withValues(alpha: 0.18)
              : const Color(0xFFF3E8FF))
        : (isDark
              ? CustomerCrmPalette.accent.withValues(alpha: 0.18)
              : const Color(0xFFE8F2FF));
    final avatarFg = isCompany
        ? (isDark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED))
        : (isDark ? const Color(0xFF60A5FA) : CustomerCrmPalette.primary);

    return Container(
      key: const ValueKey('customer-detail-summary-card'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xFF172033,
            ).withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Identity row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: avatarBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isCompany ? LucideIcons.building2 : LucideIcons.user,
                  size: 24,
                  color: avatarFg,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _customer.name,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : OrderManagerPalette.onSurfaceLight,
                      ),
                    ),
                    const SizedBox(height: 3),
                    InkWell(
                      key: const ValueKey('customer-header-copy-code'),
                      onTap: () => _copyToClipboard(
                        _customer.customerCode,
                        'Đã sao chép mã khách hàng',
                      ),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                '${_customer.customerCode} · ${_customer.typeLabel}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.metric(
                                  fontSize: 12.5,
                                  color: isDark
                                      ? AppColors.textSecondaryDark
                                      : AppColors.textSecondaryLight,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Icon(
                              LucideIcons.copy,
                              size: 12.5,
                              color: primaryAccent,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: _customer.active
                            ? (isDark
                                  ? CustomerCrmPalette.success.withValues(
                                      alpha: 0.18,
                                    )
                                  : CustomerCrmPalette.successBg)
                            : (isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _customer.active
                            ? 'Đang hoạt động'
                            : 'Ngừng hoạt động',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _customer.active
                              ? (isDark
                                    ? const Color(0xFF4ADE80)
                                    : CustomerCrmPalette.successFg)
                              : (isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 3 Synchronized Stat KPI Tiles
          Row(
            children: [
              Expanded(
                child: _buildStatTile(
                  key: const ValueKey('customer-stat-orders'),
                  value: _formatCount(_orders.length),
                  label: 'Đơn hàng',
                  isDark: isDark,
                  active: _activeTab == _CustomerDetailTab.orders,
                  onTap: () =>
                      setState(() => _activeTab = _CustomerDetailTab.orders),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatTile(
                  key: const ValueKey('customer-stat-devices'),
                  value: _formatCount(devices.length),
                  label: 'Thiết bị',
                  isDark: isDark,
                  active: _activeTab == _CustomerDetailTab.devices,
                  onTap: () =>
                      setState(() => _activeTab = _CustomerDetailTab.devices),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatTile(
                  key: const ValueKey('customer-stat-warranty'),
                  value: _formatCount(warranties.length),
                  label: 'Bảo hành',
                  isDark: isDark,
                  active: _activeTab == _CustomerDetailTab.warranty,
                  onTap: () =>
                      setState(() => _activeTab = _CustomerDetailTab.warranty),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(
            height: 1,
            color: isDark
                ? AppColors.borderDark
                : OrderManagerPalette.outlineSubtleLight,
          ),
          const SizedBox(height: 8),

          // 4-Tab Navigation Bar
          Row(
            children: [
              Expanded(
                child: _buildTabButton(
                  key: const ValueKey('customer-tab-info'),
                  tab: _CustomerDetailTab.info,
                  icon: LucideIcons.user,
                  label: 'Thông tin',
                  isDark: isDark,
                ),
              ),
              Expanded(
                child: _buildTabButton(
                  key: const ValueKey('customer-tab-devices'),
                  tab: _CustomerDetailTab.devices,
                  icon: LucideIcons.box,
                  label: 'Thiết bị',
                  isDark: isDark,
                ),
              ),
              Expanded(
                child: _buildTabButton(
                  key: const ValueKey('customer-tab-orders'),
                  tab: _CustomerDetailTab.orders,
                  icon: LucideIcons.clipboardList,
                  label: 'Đơn hàng',
                  isDark: isDark,
                ),
              ),
              Expanded(
                child: _buildTabButton(
                  key: const ValueKey('customer-tab-warranty'),
                  tab: _CustomerDetailTab.warranty,
                  icon: LucideIcons.shieldCheck,
                  label: 'Bảo hành',
                  isDark: isDark,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatTile({
    required Key key,
    required String value,
    required String label,
    required bool isDark,
    required bool active,
    required VoidCallback onTap,
  }) {
    final accent = isDark
        ? const Color(0xFF60A5FA)
        : CustomerCrmPalette.accent;
    return Material(
      color: active
          ? (isDark
                ? CustomerCrmPalette.accent.withValues(alpha: 0.22)
                : const Color(0xFFE8F2FF))
          : (isDark
                ? const Color(0xFF162235)
                : CustomerCrmPalette.backgroundLight),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? accent : Colors.transparent,
              width: active ? 1.4 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: AppTypography.metric(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active
                      ? (isDark ? Colors.white : CustomerCrmPalette.primary)
                      : (isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required Key key,
    required _CustomerDetailTab tab,
    required IconData icon,
    required String label,
    required bool isDark,
  }) {
    final selected = _activeTab == tab;
    final activeColor = isDark
        ? const Color(0xFF60A5FA)
        : CustomerCrmPalette.accent;
    final inactiveColor = isDark
        ? AppColors.textSecondaryDark
        : CustomerCrmPalette.secondary;

    return InkWell(
      key: key,
      onTap: () => setState(() => _activeTab = tab),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: selected ? activeColor : inactiveColor),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? activeColor
                    : (isDark
                          ? AppColors.textPrimaryDark
                          : OrderManagerPalette.onSurfaceLight),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: selected ? 26 : 0,
              height: 2.5,
              decoration: BoxDecoration(
                color: activeColor,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── TAB 1: THÔNG TIN ──
  Widget _buildInfoTab(bool isDark, bool canManage) {
    final unresolvedCount = _unresolvedFeedbacks.length;
    final activities = buildCustomerActivityTimeline(
      customer: _customer,
      orders: _orders,
      feedbacks: _feedbacks,
    );
    final visibleActivities = _showAllActivities
        ? activities
        : activities.take(5).toList();
    final dateTimeFmt = DateFormat('dd/MM/yyyy HH:mm');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 2.1 Contact & Legal Info Card
        _buildCard(
          isDark: isDark,
          title: 'Thông tin liên hệ & Pháp lý',
          icon: LucideIcons.contact,
          children: [
            _buildContactFieldRow(
              icon: LucideIcons.hash,
              label: 'Mã khách hàng',
              value: _customer.customerCode,
              isDark: isDark,
              copyable: true,
              isMetric: true,
            ),
            _buildContactFieldRow(
              icon: LucideIcons.phone,
              label: 'Số điện thoại',
              value: _customer.phone,
              isDark: isDark,
              copyable: true,
              isMetric: true,
              actionButton:
                  (_customer.phone != null && _customer.phone!.trim().isNotEmpty)
                  ? IconButton(
                      key: const ValueKey('customer-info-call-btn'),
                      icon: const Icon(
                        LucideIcons.phoneCall,
                        size: 16,
                        color: CustomerCrmPalette.success,
                      ),
                      tooltip: 'Gọi điện',
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () => _callPhone(_customer.phone!),
                    )
                  : null,
            ),
            _buildContactFieldRow(
              icon: LucideIcons.mail,
              label: 'Email',
              value: _customer.email,
              isDark: isDark,
              copyable: true,
              actionButton:
                  (_customer.email != null && _customer.email!.trim().isNotEmpty)
                  ? IconButton(
                      key: const ValueKey('customer-info-email-btn'),
                      icon: const Icon(
                        LucideIcons.send,
                        size: 15,
                        color: CustomerCrmPalette.accent,
                      ),
                      tooltip: 'Gửi email',
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () => _sendEmail(_customer.email!),
                    )
                  : null,
            ),
            _buildContactFieldRow(
              icon: LucideIcons.mapPin,
              label: 'Địa chỉ',
              value: _customer.address,
              isDark: isDark,
              copyable: false,
              actionButton:
                  (_customer.address != null &&
                      _customer.address!.trim().isNotEmpty)
                  ? IconButton(
                      key: const ValueKey('customer-info-map-btn'),
                      icon: const Icon(
                        LucideIcons.map,
                        size: 16,
                        color: CustomerCrmPalette.accent,
                      ),
                      tooltip: 'Mở bản đồ',
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () => _openMap(_customer.address!),
                    )
                  : null,
            ),
            if (_customer.taxCode != null &&
                _customer.taxCode!.trim().isNotEmpty)
              _buildContactFieldRow(
                icon: LucideIcons.fileText,
                label: 'Mã số thuế',
                value: _customer.taxCode,
                isDark: isDark,
                copyable: true,
                isMetric: true,
              ),
            if (_customer.notes != null && _customer.notes!.trim().isNotEmpty)
              _buildContactFieldRow(
                icon: LucideIcons.stickyNote,
                label: 'Ghi chú',
                value: _customer.notes,
                isDark: isDark,
              ),
            if (_customer.createdAt != null)
              _buildContactFieldRow(
                icon: LucideIcons.calendarPlus,
                label: 'Ngày tạo',
                value: dateTimeFmt.format(_customer.createdAt!),
                isDark: isDark,
                isMetric: true,
                isLast: _customer.updatedAt == null,
              ),
            if (_customer.updatedAt != null)
              _buildContactFieldRow(
                icon: LucideIcons.clock,
                label: 'Cập nhật cuối',
                value: dateTimeFmt.format(_customer.updatedAt!),
                isDark: isDark,
                isMetric: true,
                isLast: true,
              ),
          ],
        ),

        // 2.2 Admin Actions Card
        if (canManage)
          _buildCard(
            isDark: isDark,
            title: 'Thao tác quản trị',
            icon: LucideIcons.settings,
            children: [
              Row(
                children: [
                  Expanded(
                    child: PermissionGate(
                      permission: AppPermission.updateCustomers,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isDark
                              ? const Color(0xFF60A5FA)
                              : CustomerCrmPalette.primary,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(
                            color: isDark
                                ? const Color(0xFF60A5FA)
                                : CustomerCrmPalette.primary,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        icon: const Icon(LucideIcons.pencil, size: 15),
                        label: const Text(
                          'Sửa thông tin',
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: _editCustomer,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PermissionGate(
                      permission: AppPermission.updateCustomerStatus,
                      child: ElevatedButton.icon(
                        key: const ValueKey('customer-toggle-status-btn'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _customer.active
                              ? CustomerCrmPalette.error.withValues(alpha: 0.1)
                              : CustomerCrmPalette.success.withValues(
                                  alpha: 0.1,
                                ),
                          foregroundColor: _customer.active
                              ? CustomerCrmPalette.error
                              : CustomerCrmPalette.success,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                            side: BorderSide(
                              color: _customer.active
                                  ? CustomerCrmPalette.error
                                  : CustomerCrmPalette.success,
                            ),
                          ),
                        ),
                        icon: Icon(
                          _customer.active
                              ? LucideIcons.userX
                              : LucideIcons.userCheck,
                          size: 15,
                        ),
                        label: Text(
                          _customer.active
                              ? 'Ngừng hoạt động'
                              : 'Kích hoạt lại',
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: _toggleStatus,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

        // 2.3 Feedback & Warranty Complaints CRM Card
        _buildCard(
          isDark: isDark,
          title: 'Phản hồi & Khiếu nại bảo hành',
          icon: LucideIcons.messageSquareQuote,
          trailing: unresolvedCount > 0
              ? Container(
                  key: const ValueKey('customer-unresolved-feedback-badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? CustomerCrmPalette.error.withValues(alpha: 0.2)
                        : CustomerCrmPalette.errorBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.triangleAlert,
                        size: 11,
                        color: CustomerCrmPalette.error,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$unresolvedCount chưa xử lý',
                        style: AppTypography.metric(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFF87171)
                              : CustomerCrmPalette.errorFg,
                        ),
                      ),
                    ],
                  ),
                )
              : null,
          children: [
            if (_isLoadingFeedbacks)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else if (_feedbacks.isEmpty)
              Text(
                'Chưa có phản hồi, đánh giá chất lượng hoặc khiếu nại bảo hành nào từ khách hàng này.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                  height: 1.4,
                ),
              )
            else ...[
              ..._feedbacks.take(2).map((fb) {
                final isUnresolved =
                    fb.status.toUpperCase() != 'RESOLVED' || fb.isUrgent;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isUnresolved
                        ? (isDark
                              ? CustomerCrmPalette.warning.withValues(
                                  alpha: 0.12,
                                )
                              : CustomerCrmPalette.warningBg.withValues(
                                  alpha: 0.55,
                                ))
                        : (isDark
                              ? Colors.white.withValues(alpha: 0.04)
                              : CustomerCrmPalette.backgroundLight),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isUnresolved
                          ? CustomerCrmPalette.warning.withValues(alpha: 0.45)
                          : (isDark
                                ? AppColors.borderDark
                                : AppColors.borderLight),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              fb.typeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : OrderManagerPalette.onSurfaceLight,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isUnresolved
                                  ? CustomerCrmPalette.warningBg
                                  : CustomerCrmPalette.successBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              fb.statusName,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: isUnresolved
                                    ? CustomerCrmPalette.warningFg
                                    : CustomerCrmPalette.successFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (fb.content.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          fb.content.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondaryLight,
                          ),
                        ),
                      ],
                      if (fb.reply != null && fb.reply!.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Phản hồi NV: ${fb.reply!.trim()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFF60A5FA)
                                : CustomerCrmPalette.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: isDark
                      ? const Color(0xFFFCD34D)
                      : CustomerCrmPalette.warningFg,
                  side: BorderSide(
                    color: CustomerCrmPalette.warning.withValues(alpha: 0.6),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                onPressed: _openFeedbackSheet,
                icon: const Icon(LucideIcons.messageSquareQuote, size: 15),
                label: Text(
                  _feedbacks.isEmpty
                      ? 'Mở khu vực phản hồi & CSKH'
                      : 'Quản lý tất cả phản hồi (${_feedbacks.length})',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),

        // 5. Activity Timeline inside Customer Profile (without adding a 5th tab)
        if (activities.isNotEmpty)
          _buildCard(
            isDark: isDark,
            title: 'Lịch sử hoạt động (${activities.length})',
            icon: LucideIcons.activity,
            children: [
              Column(
                key: const ValueKey('customer-activity-timeline'),
                children: List.generate(visibleActivities.length, (index) {
                  final event = visibleActivities[index];
                  final isLast = index == visibleActivities.length - 1;
                  final shortDate = DateFormat('dd/MM').format(event.timestamp);
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 44,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              shortDate,
                              style: AppTypography.metric(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.textSecondaryDark
                                    : CustomerCrmPalette.secondary,
                              ),
                            ),
                          ),
                        ),
                        Column(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.only(top: 4),
                              decoration: BoxDecoration(
                                color: event.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            if (!isLast)
                              Expanded(
                                child: Container(
                                  width: 1.5,
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                  color: isDark
                                      ? AppColors.borderDark
                                      : AppColors.borderLight,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  event.title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppColors.textPrimaryDark
                                        : OrderManagerPalette.onSurfaceLight,
                                  ),
                                ),
                                if (event.subtitle != null &&
                                    event.subtitle!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    event.subtitle!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? AppColors.textSecondaryDark
                                          : AppColors.textSecondaryLight,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
              if (activities.length > 5) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setState(
                      () => _showAllActivities = !_showAllActivities,
                    ),
                    child: Text(
                      _showAllActivities
                          ? 'Thu gọn'
                          : 'Xem thêm (${activities.length - 5})',
                    ),
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }

  // ── TAB 2: THIẾT BỊ (Rich Device Cards + Device Detail Sheet) ──
  Widget _buildDevicesTab(bool isDark) {
    final devices = _deviceEntries;
    final dateFmt = DateFormat('dd/MM/yyyy');

    return _buildCard(
      isDark: isDark,
      title: 'Danh sách thiết bị (${devices.length})',
      icon: LucideIcons.box,
      trailing: IconButton(
        icon: const Icon(LucideIcons.refreshCw, size: 16),
        tooltip: 'Tải lại thiết bị',
        onPressed: _loadOrders,
      ),
      children: [
        if (_isLoadingOrders)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          )
        else if (_ordersError != null)
          _buildTabErrorState(_ordersError!, _loadOrders)
        else if (devices.isEmpty)
          _buildTabEmptyState(
            icon: LucideIcons.box,
            message: 'Khách hàng chưa có thiết bị ghi nhận',
            isDark: isDark,
          )
        else
          Column(
            children: List.generate(devices.length, (index) {
              final item = devices[index];
              final warrantyStyle = warrantyBadgeStyle(
                item.warrantyHealth,
                isDark: isDark,
              );
              final isLast = index == devices.length - 1;

              return Container(
                key: ValueKey('customer-device-card-$index'),
                margin: EdgeInsets.only(bottom: isLast ? 0 : 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF162235)
                      : CustomerCrmPalette.backgroundLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark
                        ? AppColors.borderDark
                        : AppColors.borderLight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.deviceName,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.textPrimaryDark
                                      : OrderManagerPalette.onSurfaceLight,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.deviceType?.trim().isNotEmpty == true
                                    ? item.deviceType!
                                    : 'Thiết bị biến tần',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark
                                      ? AppColors.textSecondaryDark
                                      : AppColors.textSecondaryLight,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(status: item.status, size: 'sm'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _metaCell(
                            'Serial Number',
                            item.serialNumber?.trim().isNotEmpty == true
                                ? item.serialNumber!
                                : 'Chưa cập nhật',
                            isDark: isDark,
                            isMetric: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _metaCell(
                            'Ngày tiếp nhận',
                            dateFmt.format(item.createdAt),
                            isDark: isDark,
                            isMetric: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _metaCell(
                            'Đơn hàng',
                            item.orderNumber,
                            isDark: isDark,
                            isMetric: true,
                            valueColor: isDark
                                ? const Color(0xFF60A5FA)
                                : CustomerCrmPalette.accent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _metaCell(
                            'Bảo hành',
                            warrantyStyle.label,
                            isDark: isDark,
                            valueColor: warrantyStyle.fg,
                          ),
                        ),
                      ],
                    ),
                    if (item.installLocation != null &&
                        item.installLocation!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.mapPin,
                            size: 13,
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondaryLight,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              item.installLocation!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Divider(
                      height: 1,
                      color: isDark
                          ? AppColors.borderDark
                          : AppColors.borderLight,
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: ValueKey('customer-device-detail-btn-$index'),
                        style: TextButton.styleFrom(
                          foregroundColor: isDark
                              ? const Color(0xFF60A5FA)
                              : CustomerCrmPalette.accent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => showCustomerDeviceDetailSheet(
                          context,
                          device: item,
                          relatedOrders: _relatedOrdersForDevice(item),
                          onOpenOrder: (orderId) =>
                              showRepairOrderDetails(context, orderId),
                          onOpenWarrantyBook: item.underWarranty
                              ? () => showElectronicWarrantyBookSheet(
                                    context,
                                    customer: _customer,
                                    device: item,
                                    onOpenOrder: (orderId) =>
                                        showRepairOrderDetails(
                                          context,
                                          orderId,
                                        ),
                                    onOpenFeedback: _openFeedbackSheet,
                                  )
                              : null,
                        ),
                        icon: const Icon(LucideIcons.cpu, size: 14),
                        label: const Text(
                          'Chi tiết thiết bị',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
      ],
    );
  }

  // ── TAB 3: ĐƠN HÀNG ──
  Widget _buildOrdersTab(bool isDark, AuthProvider auth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (auth.canAny([
              AppPermission.assignOrderCustomer,
              AppPermission.transferOrderCustomer,
            ]) &&
            _customer.active)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: isDark
                    ? const Color(0xFF60A5FA)
                    : CustomerCrmPalette.primary,
                side: const BorderSide(color: CustomerCrmPalette.accent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              onPressed: _linkExistingOrder,
              icon: const Icon(LucideIcons.link, size: 15),
              label: const Text('Gán đơn đã có'),
            ),
          ),
        PermissionGate(
          permission: AppPermission.viewCustomerOrders,
          child: _buildCard(
            isDark: isDark,
            title: 'Lịch sử đơn sửa chữa (${_orders.length})',
            icon: LucideIcons.wrench,
            trailing: IconButton(
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              tooltip: 'Tải lại đơn',
              onPressed: _loadOrders,
            ),
            children: [
              if (_isLoadingOrders)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                )
              else if (_ordersError != null)
                _buildTabErrorState(_ordersError!, _loadOrders)
              else if (_orders.isEmpty)
                _buildTabEmptyState(
                  icon: LucideIcons.clipboardList,
                  message: 'Khách hàng này chưa có đơn sửa chữa nào',
                  isDark: isDark,
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _orders.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    color: isDark
                        ? AppColors.borderDark
                        : OrderManagerPalette.outlineSubtleLight,
                  ),
                  itemBuilder: (context, index) {
                    final order = _orders[index];
                    final dateStr = DateFormat(
                      'dd/MM/yyyy HH:mm',
                    ).format(order.createdAt);

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isDark
                              ? CustomerCrmPalette.accent.withValues(
                                  alpha: 0.16,
                                )
                              : const Color(0xFFE8F2FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          LucideIcons.wrench,
                          size: 18,
                          color: isDark
                              ? const Color(0xFF60A5FA)
                              : CustomerCrmPalette.primary,
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              order.orderNumber,
                              style: AppTypography.metric(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: isDark
                                    ? const Color(0xFF60A5FA)
                                    : CustomerCrmPalette.accent,
                              ),
                            ),
                          ),
                          StatusBadge(status: order.status, size: 'sm'),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.deviceName,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : OrderManagerPalette.onSurfaceLight,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    dateStr,
                                    style: AppTypography.metric(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? AppColors.textSecondaryDark
                                          : AppColors.textSecondaryLight,
                                    ),
                                  ),
                                ),
                                if (order.underWarranty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? CustomerCrmPalette.success
                                                .withValues(alpha: 0.18)
                                          : CustomerCrmPalette.successBg,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Bảo hành',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? const Color(0xFF4ADE80)
                                            : CustomerCrmPalette.successFg,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      onTap: () => showRepairOrderDetails(context, order.id),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ── TAB 4: BẢO HÀNH (Rich Warranty Cards + Electronic Warranty Book Sheet) ──
  Widget _buildWarrantyTab(bool isDark) {
    final warranties = _warrantyEntries;
    final dateFmt = DateFormat('dd/MM/yyyy');

    return _buildCard(
      isDark: isDark,
      title: 'Thiết bị bảo hành (${warranties.length})',
      icon: LucideIcons.shieldCheck,
      trailing: IconButton(
        icon: const Icon(LucideIcons.refreshCw, size: 16),
        tooltip: 'Tải lại bảo hành',
        onPressed: _loadOrders,
      ),
      children: [
        if (_isLoadingOrders)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          )
        else if (_ordersError != null)
          _buildTabErrorState(_ordersError!, _loadOrders)
        else if (warranties.isEmpty)
          _buildTabEmptyState(
            icon: LucideIcons.shieldCheck,
            message: 'Chưa có đơn hàng hoặc thiết bị nào thuộc diện bảo hành',
            isDark: isDark,
          )
        else
          Column(
            children: List.generate(warranties.length, (index) {
              final item = warranties[index];
              final style = warrantyBadgeStyle(
                item.warrantyHealth,
                isDark: isDark,
              );
              final days = item.remainingWarrantyDays;
              final isLast = index == warranties.length - 1;

              return Container(
                key: ValueKey('customer-warranty-card-$index'),
                margin: EdgeInsets.only(bottom: isLast ? 0 : 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF162235)
                      : CustomerCrmPalette.backgroundLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark
                        ? AppColors.borderDark
                        : AppColors.borderLight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.deviceName,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.textPrimaryDark
                                      : OrderManagerPalette.onSurfaceLight,
                                ),
                              ),
                              if (item.serialNumber != null &&
                                  item.serialNumber!.trim().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    'SN: ${item.serialNumber}',
                                    style: AppTypography.metric(
                                      fontSize: 12,
                                      color: isDark
                                          ? AppColors.textSecondaryDark
                                          : AppColors.textSecondaryLight,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: style.bg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(style.icon, size: 12, color: style.fg),
                              const SizedBox(width: 4),
                              Text(
                                style.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: style.fg,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _metaCell(
                            'Mã bảo hành',
                            item.warrantyCode,
                            isDark: isDark,
                            isMetric: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _metaCell(
                            'Thời hạn',
                            item.warrantyDurationLabel,
                            isDark: isDark,
                            isMetric: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _metaCell(
                            'Ngày bắt đầu',
                            dateFmt.format(item.createdAt),
                            isDark: isDark,
                            isMetric: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _metaCell(
                            'Ngày kết thúc',
                            item.warrantyExpiry != null
                                ? dateFmt.format(item.warrantyExpiry!)
                                : 'Theo phiếu BH',
                            isDark: isDark,
                            isMetric: item.warrantyExpiry != null,
                          ),
                        ),
                      ],
                    ),
                    if (days != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: style.bg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          days > 0
                              ? 'Còn $days ngày bảo hành'
                              : 'Đã hết hạn ${days.abs()} ngày',
                          style: AppTypography.metric(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: style.fg,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: InkWell(
                        key: ValueKey('customer-warranty-book-btn-$index'),
                        onTap: () => showElectronicWarrantyBookSheet(
                          context,
                          customer: _customer,
                          device: item,
                          onOpenOrder: (orderId) =>
                              showRepairOrderDetails(context, orderId),
                          onOpenFeedback: _openFeedbackSheet,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  'Xem sổ bảo hành điện tử',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? const Color(0xFF60A5FA)
                                        : CustomerCrmPalette.accent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                LucideIcons.arrowRight,
                                size: 14,
                                color: isDark
                                    ? const Color(0xFF60A5FA)
                                    : CustomerCrmPalette.accent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
      ],
    );
  }

  Widget _metaCell(
    String label,
    String value, {
    required bool isDark,
    bool isMetric = false,
    Color? valueColor,
  }) {
    final textPrimary = isDark
        ? AppColors.textPrimaryDark
        : OrderManagerPalette.onSurfaceLight;
    final textSecondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: textSecondary)),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: isMetric
              ? AppTypography.metric(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: valueColor ?? textPrimary,
                )
              : TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: valueColor ?? textPrimary,
                ),
        ),
      ],
    );
  }

  Widget _buildTabEmptyState({
    required IconData icon,
    required String message,
    required bool isDark,
  }) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          children: [
            Icon(
              icon,
              size: 36,
              color: isDark ? Colors.white30 : AppColors.textTertiaryLight,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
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
    );
  }

  Widget _buildTabErrorState(String error, VoidCallback onRetry) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            'Lỗi tải dữ liệu: $error',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: CustomerCrmPalette.error,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 14),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    if (!auth.can(AppPermission.viewCustomers)) {
      return Scaffold(
        backgroundColor: isDark
            ? AppColors.backgroundDark
            : CustomerCrmPalette.backgroundLight,
        appBar: buildSoftNavyAppBar(
          isDark: isDark,
          centerTitle: false,
          titleSpacing: 0,
          showBottomBorder: false,
          leading: const AppBackButton(),
          title: Text(
            'Hồ sơ khách hàng',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: SoftNavyHeaderBackground.foregroundColor(isDark),
            ),
          ),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Bạn chưa được cấp quyền xem hồ sơ khách hàng.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final canManage = auth.can(AppPermission.manageCustomers);

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.backgroundDark
          : CustomerCrmPalette.backgroundLight,
      appBar: buildSoftNavyAppBar(
        isDark: isDark,
        centerTitle: false,
        titleSpacing: 0,
        showBottomBorder: false,
        leading: const AppBackButton(),
        title: Text(
          'Hồ sơ khách hàng',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: SoftNavyHeaderBackground.foregroundColor(isDark),
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              LucideIcons.messageSquareQuote,
              size: 20,
              color: SoftNavyHeaderBackground.foregroundColor(isDark),
            ),
            tooltip: 'Phản hồi & CSKH của khách',
            onPressed: _openFeedbackSheet,
          ),
          if (canManage)
            PermissionGate(
              permission: AppPermission.updateCustomers,
              child: IconButton(
                icon: Icon(
                  LucideIcons.pencil,
                  size: 20,
                  color: SoftNavyHeaderBackground.foregroundColor(isDark),
                ),
                tooltip: 'Chỉnh sửa',
                onPressed: _editCustomer,
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SoftNavyHeaderAmbientTransition(isDark: isDark),
          ),
          RefreshIndicator(
            onRefresh: _refreshCustomer,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSummaryHeaderCard(isDark),
                  if (_activeTab == _CustomerDetailTab.info)
                    _buildInfoTab(isDark, canManage)
                  else if (_activeTab == _CustomerDetailTab.devices)
                    PermissionGate(
                      permission: AppPermission.viewCustomerOrders,
                      child: _buildDevicesTab(isDark),
                    )
                  else if (_activeTab == _CustomerDetailTab.warranty)
                    PermissionGate(
                      permission: AppPermission.viewCustomerOrders,
                      child: _buildWarrantyTab(isDark),
                    )
                  else
                    _buildOrdersTab(isDark, auth),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
