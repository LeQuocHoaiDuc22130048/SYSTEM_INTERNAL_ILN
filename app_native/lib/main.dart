import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/app_providers.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SplashAssets.precacheInMain();
  runApp(const AppProviders(child: MyApp()));
}
