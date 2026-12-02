import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ThemeProvider extends ChangeNotifier {
  ThemeProvider({
    ThemeMode initialMode = ThemeMode.system,
    FlutterSecureStorage? storage,
  })  : _themeMode = initialMode,
        _storage = storage ?? const FlutterSecureStorage();

  static const String _storageKey = 'app_theme_mode';

  final FlutterSecureStorage _storage;
  ThemeMode _themeMode;

  ThemeMode get themeMode => _themeMode;

  bool get isDark => _themeMode == ThemeMode.dark;

  bool get isLight => _themeMode == ThemeMode.light;

  bool get isSystem => _themeMode == ThemeMode.system;

  bool isEffectiveDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  Future<void> loadSavedThemeMode() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      final parsed = _parseMode(raw);
      if (parsed != null && parsed != _themeMode) {
        _themeMode = parsed;
        notifyListeners();
      }
    } catch (_) {
      // Ignore storage errors (e.g., unsupported platform or test sandbox)
    }
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    unawaited(_persistThemeMode(mode));
  }

  void toggleTheme() {
    if (_themeMode == ThemeMode.system) {
      final platformBrightness =
          WidgetsBinding.instance.platformDispatcher.platformBrightness;
      setThemeMode(
        platformBrightness == Brightness.dark
            ? ThemeMode.light
            : ThemeMode.dark,
      );
      return;
    }
    setThemeMode(
      _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  Future<void> _persistThemeMode(ThemeMode mode) async {
    try {
      await _storage.write(key: _storageKey, value: _encodeMode(mode));
    } catch (_) {
      // Ignore storage write failures quietly
    }
  }

  static String _encodeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  static ThemeMode? _parseMode(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
      default:
        return null;
    }
  }
}
