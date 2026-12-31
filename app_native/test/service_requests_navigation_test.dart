import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:system_inverter_likenew/models/app_notification.dart';
import 'package:system_inverter_likenew/models/app_permission.dart';
import 'package:system_inverter_likenew/navigation/main_tabs.dart';
import 'package:system_inverter_likenew/navigation/navigation_config.dart';
import 'package:system_inverter_likenew/navigation/notification_navigation_resolver.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';

class _TestAuth extends AuthProvider {
  _TestAuth(Set<AppPermission> allowed)
      : _allowed = allowed,
        super(
          apiClient: ApiClient(
            client: MockClient((_) async => http.Response('{}', 200)),
            baseUrl: 'https://test.api',
          ),
        );

  final Set<AppPermission> _allowed;

  @override
  bool get isAuthenticated => true;

  @override
  bool can(AppPermission permission) => _allowed.contains(permission);
}

void main() {
  test('SERVICE_REQUEST_CREATED routes to MainTabs.serviceRequests only with service/review permission', () {
    final notification = AppNotification(
      id: 'n-1',
      recipientId: 'u-1',
      type: 'SERVICE_REQUEST_CREATED',
      title: 'Khách đặt dịch vụ mới',
      body: 'DV-20261230-001',
      refType: 'SERVICE_REQUEST',
      refId: 'sr-1',
      isRead: false,
      createdAt: DateTime(2026, 12, 30),
    );

    final repairOnlyAuth = _TestAuth({AppPermission.viewRepairOrders});
    expect(canAccessMainTab(repairOnlyAuth, MainTabs.serviceRequests), isFalse);
    expect(
      resolveNotificationNavigation(notification, auth: repairOnlyAuth),
      isNull,
    );

    final serviceAuth = _TestAuth({AppPermission.viewServiceCatalog});
    expect(canAccessMainTab(serviceAuth, MainTabs.serviceRequests), isTrue);
    expect(
      resolveNotificationNavigation(notification, auth: serviceAuth)?.tabIndex,
      MainTabs.serviceRequests,
    );

    final reviewAuth = _TestAuth({AppPermission.reviewCustomerRequests});
    expect(canAccessMainTab(reviewAuth, MainTabs.serviceRequests), isTrue);
    expect(
      resolveNotificationNavigation(notification, auth: reviewAuth)?.tabIndex,
      MainTabs.serviceRequests,
    );

    repairOnlyAuth.dispose();
    serviceAuth.dispose();
    reviewAuth.dispose();
  });
}
