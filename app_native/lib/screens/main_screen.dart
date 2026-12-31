import '../widgets/smooth_tab_stack.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/app_routes.dart';
import '../app/theme_provider.dart';
import '../models/app_notification.dart';
import '../models/app_permission.dart';
import '../navigation/main_tabs.dart';
import '../navigation/navigation_config.dart';
import '../navigation/notification_navigation_resolver.dart';
import '../utils/auth_provider.dart';
import '../utils/backend_data_provider.dart';
import '../utils/chat_provider.dart';
import '../utils/notification_provider.dart';
import '../utils/update_provider.dart';
import '../widgets/navigation/mobile_dashboard_app_bar.dart';
import '../widgets/navigation/mobile_navigation_bar.dart';
import '../widgets/navigation/side_navigation.dart';
import '../widgets/app_quick_actions.dart';
import 'admin_monthly_attendance_page.dart';
import 'attendance_only_page.dart';
import 'attendance_screen.dart';
import 'customer_portal_mobile_page.dart';
import 'customers_page.dart';
import 'dashboard_page.dart';
import 'home_page.dart';
import 'employee_management_page.dart';
import 'messages_page.dart';
import 'notifications_page.dart';
import 'profile_page.dart';
import 'quotation_management_page.dart';
import 'repair_orders_page.dart';
import 'service_requests_admin_page.dart';
import 'warehouse_page.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key, this.initialIndex});
  final int? initialIndex;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _currentIndex = MainTabs.dashboard;
  int _previousIndex = MainTabs.dashboard;
  bool _isSidebarExpanded = true;
  bool _contentForward = true;
  String? _targetRepairOrderId;
  String? _targetQuotationId;
  int _targetEmployeeManagementTabIndex = 0;

  late final List<Widget?> _pages;
  StreamSubscription<AppNotification>? _notificationSub;
  Timer? _permissionRefresh;
  bool _navigatingToLogin = false;
  final ValueNotifier<bool> _isHeaderScrolled = ValueNotifier<bool>(false);

  bool _initializedArgs = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedArgs) {
      _initializedArgs = true;
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is int && canAccessMainTab(context.read<AuthProvider>(), args)) {
        _currentIndex = args;
        _pages[_currentIndex] ??= _buildPage(_currentIndex);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _permissionRefresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      final auth = context.read<AuthProvider>();
      if (auth.isAuthenticated && !auth.isLoadingProfile) {
        unawaited(auth.loadMe());
      }
    });
    final auth = context.read<AuthProvider>();
    _currentIndex =
        widget.initialIndex != null &&
            canAccessMainTab(auth, widget.initialIndex!)
        ? widget.initialIndex!
        : firstAllowedMainTab(auth);
    _previousIndex = _currentIndex;
    _pages = List<Widget?>.filled(MainTabs.count, null);
    _pages[_currentIndex] = _buildPage(_currentIndex);
    _bindNotificationClicks();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(context.read<AuthProvider>().loadMe());
        final args = ModalRoute.of(context)?.settings.arguments;
        if (args is int &&
            canAccessMainTab(context.read<AuthProvider>(), args)) {
          _setCurrentIndex(args);
        }
        context.read<UpdateProvider>().checkForUpdate(context, manual: false);
      }
    });
  }

  void _bindNotificationClicks() {
    final notificationProvider = context.read<NotificationProvider>();
    if (notificationProvider.pendingNotificationClick != null) {
      final pending = notificationProvider.pendingNotificationClick!;
      notificationProvider.pendingNotificationClick = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleNotificationClick(pending);
      });
    }

    _notificationSub = notificationProvider.notificationClickStream.listen(
      _handleNotificationClick,
    );
  }

  void _handleNotificationClick(AppNotification item) {
    if (item.type == 'APP_UPDATE') {
      context.read<UpdateProvider>().checkForUpdate(context, manual: true);
      return;
    }

    final auth = context.read<AuthProvider>();
    final target = resolveNotificationNavigation(item, auth: auth);
    if (target == null) return;

    _setCurrentIndex(
      target.tabIndex,
      refId: target.refId,
      subTabIndex: target.subTabIndex,
    );

    if (target.tabIndex == MainTabs.messages &&
        target.refId != null &&
        target.refId!.isNotEmpty) {
      context.read<ChatProvider>().selectConversationById(target.refId!);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _permissionRefresh?.cancel();
    _notificationSub?.cancel();
    _isHeaderScrolled.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final auth = context.read<AuthProvider>();
      unawaited(auth.loadMe());
      if (auth.isAuthenticated &&
          !auth.isCustomer &&
          auth.can(AppPermission.useMessages)) {
        unawaited(context.read<ChatProvider>().loadConversations());
      }
    }
  }

  Widget _buildPage(int index) {
    switch (index) {
      case MainTabs.home:
        return HomePage(embedded: true, onNavigateToTab: _setCurrentIndex);
      case MainTabs.dashboard:
        return DashboardPage(onNavigateToTab: _setCurrentIndex);
      case MainTabs.repairOrders:
        return RepairOrdersPage(targetOrderId: _targetRepairOrderId);
      case MainTabs.quotations:
        return QuotationManagementPage(targetQuotationId: _targetQuotationId);
      case MainTabs.warehouse:
        return const WarehousePage();
      case MainTabs.attendance:
        return (context.read<AuthProvider>().isAttendanceAccount &&
                !Platform.isIOS)
            ? _buildAttendanceOnlyScaffold()
            : DashboardPage(onNavigateToTab: _setCurrentIndex);
      case MainTabs.messages:
        return const MessagesPage();
      case MainTabs.notifications:
        return NotificationsPage(
          onNavigateToTab: (tabIndex, {String? refId, int? subTab}) {
            _setCurrentIndex(tabIndex, refId: refId, subTabIndex: subTab);
            if (tabIndex == MainTabs.messages && refId != null) {
              context.read<ChatProvider>().selectConversationById(refId);
            }
          },
        );
      case MainTabs.employeeManagement:
        return EmployeeManagementPage(
          initialTabIndex: _targetEmployeeManagementTabIndex,
        );
      case MainTabs.monthlyAttendance:
        return const AdminMonthlyAttendancePage();
      case MainTabs.serviceRequests:
        return const ServiceRequestsAdminPage();
      case MainTabs.customers:
        return const CustomersPage();
      case MainTabs.profile:
        return ProfilePage(
          hideTopBar: true,
          onNavigateToTab: _setCurrentIndex,
          onNavigateToHome: () => _setCurrentIndex(MainTabs.home),
        );
      default:
        return DashboardPage(onNavigateToTab: _setCurrentIndex);
    }
  }

  void _setCurrentIndex(
    int index, {
    String? refId,
    int? subTabIndex,
    bool isBack = false,
  }) {
    final auth = context.read<AuthProvider>();
    if (auth.isAttendanceAccount && index != MainTabs.attendance) {
      index = MainTabs.attendance;
      refId = null;
      subTabIndex = null;
    }
    if (!auth.isAttendanceAccount && index == MainTabs.attendance) {
      index = MainTabs.dashboard;
      refId = null;
      subTabIndex = null;
    }
    if (!canAccessMainTab(auth, index)) {
      index = firstAllowedMainTab(auth);
      refId = null;
      subTabIndex = null;
    }

    setState(() {
      _contentForward = !isBack && index != MainTabs.home;
      if (index == MainTabs.repairOrders) {
        _targetRepairOrderId = refId;
        _pages[MainTabs.repairOrders] = RepairOrdersPage(targetOrderId: refId);
      } else if (index == MainTabs.quotations) {
        _targetQuotationId = refId;
        _pages[MainTabs.quotations] = QuotationManagementPage(
          targetQuotationId: refId,
        );
      } else if (index == MainTabs.employeeManagement) {
        _targetEmployeeManagementTabIndex = subTabIndex ?? 0;
        _pages[MainTabs.employeeManagement] = EmployeeManagementPage(
          initialTabIndex: subTabIndex ?? 0,
        );
      }
      _pages[index] ??= _buildPage(index);
      _currentIndex = index;
    });
    if (_isHeaderScrolled.value) {
      _isHeaderScrolled.value = false;
    }
  }

  bool _handleMobileBodyScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical || notification.depth != 0) {
      return false;
    }
    final scrolled = notification.metrics.pixels > 8;
    if (_isHeaderScrolled.value != scrolled) {
      _isHeaderScrolled.value = scrolled;
    }
    return false;
  }

  List<Widget> _buildVisiblePages(AuthProvider auth) {
    return List<Widget>.generate(_pages.length, (index) {
      if (!canAccessMainTab(auth, index)) {
        _pages[index] = null;
        return const SizedBox.shrink();
      }
      return _pages[index] ?? const SizedBox.shrink();
    });
  }

  void _returnToLogin({String? warning}) {
    if (_navigatingToLogin || !mounted) return;
    _navigatingToLogin = true;
    if (warning != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(warning)));
    }
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    await context.read<NotificationProvider>().prepareForLogout();
    await auth.logout();
    if (mounted) {
      try {
        context.read<BackendDataProvider>().clear();
      } catch (_) {}
    }
    _returnToLogin(warning: auth.logoutWarning);
  }

  Widget _buildAttendanceOnlyScaffold() {
    return AttendanceOnlyPage(
      onLogout: _logout,
      onStartScan: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const AttendanceScreen(
              allowEnrollment: false,
              selfCheckOnly: false,
              refreshAttendanceAfterVerification: false,
              showMatchedEmployeeInfo: true,
              popOnVerificationSuccess: true,
            ),
          ),
        );
      },
    );
  }

  Widget _withProfileNotice(Widget child, AuthProvider auth) {
    if (auth.profileError == null) return child;
    return Column(
      children: [
        MaterialBanner(
          content: const Text(
            'Kh\u00F4ng th\u1EC3 \u0111\u1ED3ng b\u1ED9 h\u1ED3 s\u01A1 m\u1EDBi nh\u1EA5t. Th\u00F4ng tin \u0111ang hi\u1EC3n th\u1ECB c\u00F3 th\u1EC3 \u0111\u00E3 c\u0169.',
          ),
          actions: [
            TextButton(
              onPressed: auth.isLoadingProfile ? null : auth.loadMe,
              child: Text(
                auth.isLoadingProfile
                    ? '\u0110ANG T\u1EA2I...'
                    : 'TH\u1EEC L\u1EA0I',
              ),
            ),
          ],
        ),
        Expanded(child: child),
      ],
    );
  }

  void _toggleNotifications() {
    if (_currentIndex == MainTabs.notifications) {
      _setCurrentIndex(_previousIndex, isBack: true);
    } else {
      _previousIndex = _currentIndex;
      _setCurrentIndex(MainTabs.notifications);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isAuthenticated && !_navigatingToLogin) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _returnToLogin());
    }
    if (auth.isAuthenticated && !canAccessMainTab(auth, _currentIndex)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _setCurrentIndex(firstAllowedMainTab(auth));
        }
      });
    }

    final themeProvider = context.watch<ThemeProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final unreadNotifications = context
        .watch<NotificationProvider>()
        .unreadCount;
    final notificationBadge = unreadNotifications > 99
        ? '99+'
        : unreadNotifications.toString();

    if (auth.isAttendanceAccount) {
      return _buildAttendanceOnlyScaffold();
    }
    if (auth.isCustomer) {
      return CustomerPortalMobilePage(onLogout: _logout);
    }

    final isWide = MediaQuery.sizeOf(context).width > 900;
    final hasActiveChat =
        _currentIndex == MainTabs.messages &&
        context.watch<ChatProvider>().activeConversationId != null;
    final body = _withProfileNotice(
      SmoothTabStack(
        index: _currentIndex,
        isForward: _contentForward,
        children: _buildVisiblePages(auth),
      ),
      auth,
    );

    if (isWide) {
      return PopScope(
        canPop: !hasActiveChat,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && hasActiveChat) {
            context.read<ChatProvider>().clearActiveChat();
          }
        },
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Row(
            children: [
              SideNavigation(
                currentIndex: _currentIndex,
                isDark: isDark,
                isExpanded: _isSidebarExpanded,
                onIndexChanged: _setCurrentIndex,
                onToggleExpand: () =>
                    setState(() => _isSidebarExpanded = !_isSidebarExpanded),
                onToggleTheme: themeProvider.toggleTheme,
                notificationBadge: notificationBadge,
                onLogout: _logout,
              ),
              Expanded(child: body),
            ],
          ),
        ),
      );
    }

    return PopScope(
      canPop: _currentIndex == MainTabs.home,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (hasActiveChat) {
          context.read<ChatProvider>().clearActiveChat();
        } else {
          _setCurrentIndex(MainTabs.home);
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: hasActiveChat
            ? null
            : DashboardMobileAppBar(
                isDark: isDark,
                showBack:
                    _currentIndex != MainTabs.home &&
                    _currentIndex != MainTabs.repairOrders &&
                    _currentIndex != MainTabs.notifications &&
                    _currentIndex != MainTabs.profile,
                onBack: () => _setCurrentIndex(MainTabs.home),
                onToggleTheme: themeProvider.toggleTheme,
                isScrolledListenable: _isHeaderScrolled,
              ),
        body: NotificationListener<ScrollNotification>(
          onNotification: _handleMobileBodyScroll,
          child: body,
        ),
        bottomNavigationBar: hasActiveChat
            ? null
            : MobileNavigationBar(
                isDark: isDark,
                homeSelected: _currentIndex == MainTabs.home,
                ordersSelected: _currentIndex == MainTabs.repairOrders,
                notificationsSelected: _currentIndex == MainTabs.notifications,
                profileSelected: _currentIndex == MainTabs.profile,
                notificationBadge: unreadNotifications == 0
                    ? ''
                    : notificationBadge,
                onHome: () => _setCurrentIndex(MainTabs.home),
                onOrders: auth.can(AppPermission.viewRepairOrders)
                    ? () => _setCurrentIndex(MainTabs.repairOrders)
                    : null,
                onBooking: () => showAppQuickActions(
                  context,
                  onNavigateToTab: _setCurrentIndex,
                ),
                onNotifications: auth.can(AppPermission.viewNotifications)
                    ? _toggleNotifications
                    : null,
                onProfile: auth.can(AppPermission.viewProfile)
                    ? () => _setCurrentIndex(MainTabs.profile)
                    : null,
              ),
      ),
    );
  }
}
