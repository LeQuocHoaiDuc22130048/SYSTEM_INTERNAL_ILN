import 'package:flutter/material.dart';

import '../navigation/main_tabs.dart';
import '../screens/customer_portal_mobile_page.dart';
import '../screens/login_page.dart';
import '../screens/main_screen.dart';

class AppRoutes {
  const AppRoutes._();

  static const login = '/login';
  static const explore = '/explore';
  static const dashboard = '/dashboard';
  static const home = '/home';
  static const profile = '/profile';

  static Widget get initialPage => const LoginPage();

  static Map<String, WidgetBuilder> get routes => {
    login: (context) => const LoginPage(),
    explore: (context) => CustomerPortalMobilePage(
      isGuest: true,
      onLogout: () async {},
    ),
    dashboard: (context) => const MainScreen(),
    home: (context) => const MainScreen(initialIndex: MainTabs.home),
    profile: (context) => const MainScreen(initialIndex: MainTabs.profile),
  };
}
