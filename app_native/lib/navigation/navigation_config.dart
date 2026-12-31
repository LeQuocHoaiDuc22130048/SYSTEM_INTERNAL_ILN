import 'dart:io';
import 'package:flutter/material.dart';

import '../models/app_permission.dart';
import '../utils/auth_provider.dart';
import 'main_tabs.dart';
import 'navigation_item.dart';

List<NavigationItem> buildMainNavigationItems(AuthProvider auth) {
  if (auth.isAttendanceAccount && !Platform.isIOS) {
    return const [
      NavigationItem(
        icon: Icons.access_time_outlined,
        label: 'Chấm công',
        activeIcon: Icons.access_time,
        tabIndex: MainTabs.attendance,
      ),
    ];
  }

  return [
    if (auth.can(AppPermission.viewDashboard))
      const NavigationItem(
        icon: Icons.dashboard_outlined,
        label: 'Dashboard',
        activeIcon: Icons.dashboard,
        tabIndex: MainTabs.dashboard,
      ),
    if (auth.can(AppPermission.viewRepairOrders))
      const NavigationItem(
        icon: Icons.build_outlined,
        label: '\u0110\u01A1n',
        activeIcon: Icons.build,
        tabIndex: MainTabs.repairOrders,
      ),
    if (auth.can(AppPermission.viewRepairOrders) &&
        (auth.isAdminOrAbove ||
            auth.can(AppPermission.manageRepairQuotations) ||
            auth.can(AppPermission.approveRepairQuotations)))
      const NavigationItem(
        icon: Icons.request_quote_outlined,
        label: 'Báo giá',
        activeIcon: Icons.request_quote,
        tabIndex: MainTabs.quotations,
      ),
    if (auth.can(AppPermission.viewWarehouse))
      const NavigationItem(
        icon: Icons.inventory_2_outlined,
        label: 'Kho',
        activeIcon: Icons.inventory_2,
        tabIndex: MainTabs.warehouse,
      ),
    if (auth.can(AppPermission.useMessages))
      const NavigationItem(
        icon: Icons.chat_bubble_outline,
        label: 'Tin nh\u1EAFn',
        activeIcon: Icons.chat_bubble,
        tabIndex: MainTabs.messages,
      ),
    if (auth.can(AppPermission.viewEmployees))
      const NavigationItem(
        icon: Icons.people_outline,
        label: 'Qu\u1EA3n l\u00FD NV',
        activeIcon: Icons.people,
        tabIndex: MainTabs.employeeManagement,
      ),
    if (auth.can(AppPermission.viewAttendanceReports))
      const NavigationItem(
        icon: Icons.calendar_month_outlined,
        label: 'B\u1EA3ng c\u00F4ng',
        activeIcon: Icons.calendar_month,
        tabIndex: MainTabs.monthlyAttendance,
      ),
    if (auth.can(AppPermission.viewServiceCatalog) ||
        auth.can(AppPermission.reviewCustomerRequests))
      const NavigationItem(
        icon: Icons.layers_outlined,
        label: 'Dịch vụ',
        activeIcon: Icons.layers,
        tabIndex: MainTabs.serviceRequests,
      ),
    if (auth.can(AppPermission.viewCustomers))
      const NavigationItem(
        icon: Icons.people_alt_outlined,
        label: 'Khách hàng',
        activeIcon: Icons.people_alt,
        tabIndex: MainTabs.customers,
      ),
    if (auth.can(AppPermission.viewProfile))
      const NavigationItem(
        icon: Icons.person_outline,
        label: 'Cá nhân',
        activeIcon: Icons.person,
        tabIndex: MainTabs.profile,
      ),
  ];
}

bool canAccessMainTab(AuthProvider auth, int tabIndex) {
  if (auth.isAttendanceAccount) {
    return tabIndex == MainTabs.attendance;
  }

  switch (tabIndex) {
    case MainTabs.home:
      return auth.isAuthenticated;
    case MainTabs.dashboard:
      return auth.can(AppPermission.viewDashboard);
    case MainTabs.repairOrders:
      return auth.can(AppPermission.viewRepairOrders);
    case MainTabs.quotations:
      return auth.can(AppPermission.viewRepairOrders) &&
          (auth.isAdminOrAbove ||
              auth.can(AppPermission.manageRepairQuotations) ||
              auth.can(AppPermission.approveRepairQuotations));
    case MainTabs.warehouse:
      return auth.can(AppPermission.viewWarehouse);
    case MainTabs.serviceRequests:
      return auth.can(AppPermission.viewServiceCatalog) ||
          auth.can(AppPermission.reviewCustomerRequests);
    case MainTabs.customers:
      return auth.can(AppPermission.viewCustomers);
    case MainTabs.attendance:
      return !Platform.isIOS && auth.can(AppPermission.viewAttendance);
    case MainTabs.messages:
      return auth.can(AppPermission.useMessages);
    case MainTabs.notifications:
      return auth.can(AppPermission.viewNotifications);
    case MainTabs.employeeManagement:
      return auth.can(AppPermission.viewEmployees);
    case MainTabs.monthlyAttendance:
      return auth.can(AppPermission.viewAttendanceReports);
    case MainTabs.profile:
      return auth.can(AppPermission.viewProfile);
    default:
      return false;
  }
}

int firstAllowedMainTab(AuthProvider auth) {
  final items = buildMainNavigationItems(auth);
  return items.isEmpty ? MainTabs.profile : items.first.tabIndex;
}
