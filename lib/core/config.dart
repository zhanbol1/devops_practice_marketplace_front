import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// Backend base URLs and app-wide constants.
///
/// Override at build/run time with:
///   flutter run --dart-define=API_BASE_URL=https://api.example.com
class AppConfig {
  AppConfig._();

  static const _apiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');

  /// FastAPI backend base URL (no trailing slash, no /api/v1 suffix).
  static String get apiBaseUrl {
    if (_apiBaseUrlOverride.isNotEmpty) return _apiBaseUrlOverride;
    // A production web build talks to the same origin that served it. This
    // keeps the image portable between an IP address and a future domain.
    if (kIsWeb) return Uri.base.origin;
    // 10.0.2.2 is the Android emulator's alias for the host machine's localhost.
    if (Platform.isAndroid) return 'http://10.0.2.2';
    return 'http://localhost';
  }

  static String get apiV1BaseUrl => '$apiBaseUrl/api/v1';
}
