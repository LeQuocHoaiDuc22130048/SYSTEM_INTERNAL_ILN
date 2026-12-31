import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app/app_routes.dart';
import '../models/app_permission.dart';
import '../navigation/main_tabs.dart';
import '../screens/repair_orders_page.dart';
import '../utils/auth_provider.dart';
import '../utils/chat_provider.dart';
import 'field_work_bottom_sheet.dart';

enum QuickAction {
  createRepair,
  fieldWork,
  repairOrders,
  quotations,
  warehouse,
  customers,
  messages,
  employees,
  monthlyAttendance,
  notifications,
  profile,
}

bool canUseQuickAction(AuthProvider auth, QuickAction action) {
  if (!auth.isAuthenticated || auth.isAttendanceAccount) return false;
  return switch (action) {
    QuickAction.createRepair =>
      auth.can(AppPermission.viewRepairOrders) &&
          auth.can(AppPermission.createRepairOrders),
    QuickAction.fieldWork =>
      auth.isAdminOrAbove || auth.can(AppPermission.saveFieldWork),
    QuickAction.repairOrders => auth.can(AppPermission.viewRepairOrders),
    QuickAction.quotations =>
      auth.isAdminOrAbove ||
          auth.can(AppPermission.manageRepairQuotations) ||
          auth.can(AppPermission.approveRepairQuotations),
    QuickAction.warehouse => auth.can(AppPermission.viewWarehouse),
    QuickAction.customers => auth.can(AppPermission.viewCustomers),
    QuickAction.messages => auth.can(AppPermission.useMessages),
    QuickAction.employees => auth.can(AppPermission.viewEmployees),
    QuickAction.monthlyAttendance =>
      auth.can(AppPermission.viewAttendanceReports),
    QuickAction.notifications => auth.can(AppPermission.viewNotifications),
    QuickAction.profile => auth.can(AppPermission.viewProfile),
  };
}

Future<void> showAppQuickActions(
  BuildContext context, {
  ValueChanged<int>? onNavigateToTab,
}) async {
  final action = await showModalBottomSheet<QuickAction>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _QuickActionsSheet(),
  );
  if (!context.mounted ||
      action == null ||
      !canUseQuickAction(context.read<AuthProvider>(), action)) {
    return;
  }
  if (action == QuickAction.createRepair) {
    await showCreateRepairOrderSheet(context);
    return;
  }
  if (action == QuickAction.fieldWork) {
    await showFieldWorkBottomSheet(
      context,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    return;
  }
  final tab = switch (action) {
    QuickAction.repairOrders => MainTabs.repairOrders,
    QuickAction.quotations => MainTabs.quotations,
    QuickAction.warehouse => MainTabs.warehouse,
    QuickAction.customers => MainTabs.customers,
    QuickAction.messages => MainTabs.messages,
    QuickAction.employees => MainTabs.employeeManagement,
    QuickAction.monthlyAttendance => MainTabs.monthlyAttendance,
    QuickAction.notifications => MainTabs.notifications,
    QuickAction.profile => MainTabs.profile,
    _ => MainTabs.home,
  };
  if (onNavigateToTab != null) {
    onNavigateToTab(tab);
  } else {
    Navigator.of(context).pushNamed(AppRoutes.dashboard, arguments: tab);
  }
}

class _QuickActionsSheet extends StatelessWidget {
  const _QuickActionsSheet();
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    int unreadChats = 0;
    try {
      unreadChats = Provider.of<ChatProvider?>(context)?.totalUnreadCount ?? 0;
    } catch (_) {}
    const labels = {
      QuickAction.createRepair: 'Tạo đơn sửa chữa',
      QuickAction.fieldWork: 'Báo đi công trình',
      QuickAction.repairOrders: 'Đơn sửa chữa',
      QuickAction.quotations: 'Quản lý báo giá',
      QuickAction.warehouse: 'Kho linh kiện',
      QuickAction.customers: 'Khách hàng',
      QuickAction.messages: 'Nhắn tin',
      QuickAction.employees: 'Quản lý nhân viên',
      QuickAction.monthlyAttendance: 'Bảng công tháng',
      QuickAction.notifications: 'Thông báo',
      QuickAction.profile: 'Cá nhân',
    };
    const icons = {
      QuickAction.createRepair: Icons.add_circle_outline,
      QuickAction.fieldWork: Icons.business_center_outlined,
      QuickAction.repairOrders: Icons.build_outlined,
      QuickAction.quotations: Icons.request_quote_outlined,
      QuickAction.warehouse: Icons.inventory_2_outlined,
      QuickAction.customers: Icons.people_alt_outlined,
      QuickAction.messages: Icons.chat_bubble_outline,
      QuickAction.employees: Icons.people_outline,
      QuickAction.monthlyAttendance: Icons.calendar_month_outlined,
      QuickAction.notifications: Icons.notifications_outlined,
      QuickAction.profile: Icons.person_outline,
    };
    final actions = QuickAction.values
        .where((action) => canUseQuickAction(auth, action))
        .toList();
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Thao tác nhanh',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng thao tác nhanh',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (actions.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Tài khoản chưa có thao tác nhanh khả dụng.'),
                ),
              for (final action in actions)
                ListTile(
                  leading: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        icons[action],
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      if (action == QuickAction.messages && unreadChats > 0)
                        Positioned(
                          top: -5,
                          right: -7,
                          child: Container(
                            key: const ValueKey('quick-action-messages-badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 15,
                              minHeight: 15,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: Theme.of(context).colorScheme.surface,
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                unreadChats > 99 ? '99+' : '$unreadChats',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  title: Text(labels[action]!),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, action),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
