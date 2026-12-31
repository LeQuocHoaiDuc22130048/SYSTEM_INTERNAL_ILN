import '../models/app_notification.dart';
import '../utils/auth_provider.dart';
import 'main_tabs.dart';
import 'navigation_config.dart';

class NotificationNavigationTarget {
  const NotificationNavigationTarget({
    required this.tabIndex,
    this.refId,
    this.subTabIndex,
  });

  final int tabIndex;
  final String? refId;
  final int? subTabIndex;
}

NotificationNavigationTarget? resolveNotificationNavigation(
  AppNotification item, {
  required AuthProvider auth,
}) {
  if (auth.isAttendanceAccount) return null;

  final type = item.type;
  final refType = item.refType;
  final refId = item.refId;

  if (refType == 'FIELD_WORK') {
    const target = NotificationNavigationTarget(tabIndex: MainTabs.dashboard);
    return canAccessMainTab(auth, target.tabIndex) ? target : null;
  }

  if (type == 'NEW_MESSAGE' || refType == 'CONVERSATION') {
    final target = NotificationNavigationTarget(
      tabIndex: MainTabs.messages,
      refId: refId,
    );
    return canAccessMainTab(auth, target.tabIndex) ? target : null;
  }

  if (type.startsWith('QUOTATION_') ||
      type.startsWith('PAYMENT_PROOF_') ||
      refType == 'REPAIR_QUOTATION') {
    if (canAccessMainTab(auth, MainTabs.quotations)) {
      return NotificationNavigationTarget(
        tabIndex: MainTabs.quotations,
        refId: refType == 'REPAIR_QUOTATION' ? refId : null,
      );
    }
    final fallback = NotificationNavigationTarget(
      tabIndex: MainTabs.repairOrders,
      refId: refType == 'REPAIR_ORDER' ? refId : null,
    );
    return canAccessMainTab(auth, fallback.tabIndex) ? fallback : null;
  }

  if (type.startsWith('ORDER_') ||
      type.startsWith('NEW_REPAIR_') ||
      refType == 'REPAIR_ORDER') {
    final target = NotificationNavigationTarget(
      tabIndex: MainTabs.repairOrders,
      refId: refType == 'REPAIR_ORDER' ? refId : null,
    );
    return canAccessMainTab(auth, target.tabIndex) ? target : null;
  }

  if (type.startsWith('ACCOUNT_') || refType == 'USER') {
    const target = NotificationNavigationTarget(
      tabIndex: MainTabs.employeeManagement,
      subTabIndex: 1,
    );
    return canAccessMainTab(auth, target.tabIndex) ? target : null;
  }

  if (type.startsWith('SERVICE_REQUEST_') || refType == 'SERVICE_REQUEST') {
    const target = NotificationNavigationTarget(
      tabIndex: MainTabs.serviceRequests,
    );
    return canAccessMainTab(auth, target.tabIndex) ? target : null;
  }

  if (type.startsWith('CUSTOMER_REPAIR_REQUEST_') ||
      type.startsWith('CUSTOMER_FEEDBACK_') ||
      refType == 'CUSTOMER_REPAIR_REQUEST' ||
      refType == 'CUSTOMER_FEEDBACK') {
    const target = NotificationNavigationTarget(tabIndex: MainTabs.customers);
    return canAccessMainTab(auth, target.tabIndex) ? target : null;
  }

  if (type.startsWith('PART_') ||
      type.startsWith('BOARD_') ||
      type.startsWith('INVERTER_TRANSFER_') ||
      refType == 'PART' ||
      refType == 'BOARD' ||
      refType == 'WAREHOUSE' ||
      refType == 'INVERTER_TRANSFER') {
    final target = NotificationNavigationTarget(
      tabIndex: MainTabs.warehouse,
      refId: refId,
    );
    return canAccessMainTab(auth, target.tabIndex) ? target : null;
  }

  return null;
}
