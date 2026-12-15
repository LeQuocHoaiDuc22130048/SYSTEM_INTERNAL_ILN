import 'package:flutter/material.dart';

import '../navigation/main_tabs.dart';
import '../screens/customer_portal_mobile_page.dart';
import '../screens/login_page.dart';
import '../screens/main_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/splash_screen.dart';

class AppRoutes {
  const AppRoutes._();

  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const explore = '/explore';
  static const dashboard = '/dashboard';
  static const home = '/home';

  static Widget get initialPage => const SplashScreen();

  static Map<String, WidgetBuilder> get routes => {
    splash: (context) => const SplashScreen(),
    onboarding: (context) => const OnboardingScreen(),
    login: (context) => const LoginPage(),
    explore: (context) => CustomerPortalMobilePage(
      isGuest: true,
      onLogout: () async {},
    ),
    dashboard: (context) => const MainScreen(),
    home: (context) => const MainScreen(initialIndex: MainTabs.home),
  };
}
